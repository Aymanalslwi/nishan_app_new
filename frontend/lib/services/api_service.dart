import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart' as fs;
import 'storage_service.dart';
import 'cache_service.dart';
import '../models/user.dart';
import '../models/game.dart';
import '../models/category.dart';
import '../models/transaction.dart';
import '../models/point_transaction.dart';
import '../utils/constants.dart';
import 'runtime_config.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';

class ApiService {
  static String get baseUrl => RuntimeConfig.baseUrl;

  static String _getErrorMessage(dynamic e) {
    final errorStr = e.toString().toLowerCase();
    if (errorStr.contains('socketexception') || errorStr.contains('clientexception') || errorStr.contains('connection refused') || errorStr.contains('connection reset')) {
      return 'حدث خطأ في الاتصال بالخادم، يرجى المحاولة مرة أخرى.';
    } else if (errorStr.contains('formatexception') || errorStr.contains('doctype html')) {
      return 'حدث خطأ غير متوقع من الخادم. يرجى المحاولة لاحقاً.';
    } else if (errorStr.contains('timeout')) {
      return 'انتهى وقت الاتصال. تأكد من جودة الإنترنت لديك.';
    }
    return 'حدث خطأ غير متوقع، يرجى المحاولة مرة أخرى.';
  }

  static Future<String?> getWhatsAppNumber() async {
    final prefs = await SharedPreferences.getInstance();
    const cacheKey = 'support_whatsapp_number';
    try {
      final response = await http.get(Uri.parse('$baseUrl/config')).timeout(const Duration(seconds: 3));
      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          final number = data['support_whatsapp']?.toString();
          if (number != null) {
            await prefs.setString(cacheKey, number);
            return number;
          }
        }
      }
    } catch (_) {}
    return prefs.getString(cacheKey);
  }

  static Future<Map<String, String>> getAuthHeaders({String? token, bool json = true}) async {
    return _authHeaders(token: token, json: json);
  }

  // Build headers for requests. If `token` is null, try to read it from StorageService.
  static Future<Map<String, String>> _authHeaders(
      {String? token, bool json = true}) async {
    final headers = <String, String>{};
    if (json) headers['Content-Type'] = 'application/json';
    try {
      final t = token ?? await StorageService.getToken();
      if (t != null && t.isNotEmpty) headers['Authorization'] = 'Bearer $t';
    } catch (_) {}
    return headers;
  }

  // Auth endpoints
  static Future<Map<String, dynamic>> sendOtp(String email) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/auth/send-otp'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email.trim()}),
          )
          .timeout(const Duration(seconds: 25));
      dynamic parsed;
      try {
        parsed = response.body.isNotEmpty ? jsonDecode(response.body) : {};
      } catch (e) {
        parsed = {'status': 'error', 'message': 'تعذر الاتصال بالسيرفر، يرجى المحاولة لاحقاً.'};
      }
      return parsed is Map<String, dynamic>
          ? parsed
          : {'status': 'error', 'message': 'تعذر الاتصال بالسيرفر، يرجى المحاولة لاحقاً.'};
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  static Future<Map<String, dynamic>> register(String username, String password,
      {String? email, String? otpCode}) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/auth/register'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'username': username.trim(),
              'password': password,
              if (email != null) 'email': email.trim(),
              if (otpCode != null) 'otp_code': otpCode.trim(),
            }),
          )
          .timeout(const Duration(seconds: 25));

      dynamic parsed;
      try {
        parsed = response.body.isNotEmpty ? jsonDecode(response.body) : {};
      } catch (e) {
        parsed = {'raw': response.body};
      }

      // Default message extraction
      String message = '';
      if (parsed is Map) {
        message = (parsed['message'] ??
                parsed['error'] ??
                parsed['detail'] ??
                parsed.toString())
            .toString();
      } else {
        message = parsed.toString();
      }

      // Map duplicate/account taken errors to friendly messages
      final lower = message.toLowerCase();
      if (lower.contains('email') &&
          (lower.contains('exist') ||
              lower.contains('taken') ||
              lower.contains('used') ||
              lower.contains('مسجل') ||
              lower.contains('موجود'))) {
        message = 'This email is already registered';
      } else if (lower.contains('username') &&
          (lower.contains('exist') ||
              lower.contains('taken') ||
              lower.contains('used') ||
              lower.contains('مسجل') ||
              lower.contains('موجود'))) {
        message = 'This username is already taken';
      } else if (lower.contains('verification') || lower.contains('otp')) {
        message = 'Invalid or expired verification code';
      }

      final success = response.statusCode >= 200 && response.statusCode < 300 ||
          (parsed is Map &&
              (parsed['status'] == 'success' || parsed['success'] == true));

      return {'success': success, 'message': message, 'data': parsed};
    } catch (e) {
      return {'success': false, 'message': _getErrorMessage(e)};
    }
  }

  static Future<Map<String, dynamic>> login(
      String username, String password) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/auth/login'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'username': username.trim(),
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 25));

      dynamic parsed;
      try {
        parsed = jsonDecode(response.body);
      } catch (e) {
        return {'status': 'error', 'message': 'Invalid server response'};
      }

      // If server returned a user object with an avatar, persist it immediately
      try {
        if (parsed is Map) {
          final userNode = parsed['user'] ?? parsed;
          if (userNode is Map) {
            final avatar = userNode['avatar'] ??
                userNode['image'] ??
                userNode['profile_pic'] ??
                userNode['avatar_url'];
            if (avatar != null) {
              try {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString(
                    AppConstants.keyUserImage, avatar.toString());
              } catch (_) {}
              try {
                await StorageService.saveUserImage(avatar.toString());
              } catch (_) {}

              // Update in-memory User.current when possible
              try {
                if (User.current != null) {
                  User.current =
                      User.current!.copyWith(avatarUrl: avatar.toString());
                  await User.current!.saveToPrefs();
                } else if (userNode is Map) {
                  // Try to reconstruct a full user from response
                  try {
                    final u = User.fromJson(userNode.cast<String, dynamic>());
                    User.current = u;
                    await u.saveToPrefs();
                  } catch (_) {}
                }
              } catch (_) {}
            }
          }
        }
      } catch (_) {}

      return parsed;
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  static Future<Map<String, dynamic>> googleAuth(String idToken) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/auth/google'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'idToken': idToken,
            }),
          )
          .timeout(const Duration(seconds: 25));
      try {
        final parsed = jsonDecode(response.body);
        if (parsed is Map<String, dynamic>) return parsed;
      } catch (_) {}
      return {'status': 'error', 'message': 'تعذر الاتصال بالسيرفر، حاول مرة أخرى.'};
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  static Future<Map<String, dynamic>> guestMode() async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/auth/guest'),
            headers: {'Content-Type': 'application/json'},
          )
          .timeout(const Duration(seconds: 15));

      return jsonDecode(response.body);
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  // User endpoints
  static Future<User?> getProfile(String token) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/user/profile'),
        headers: await _authHeaders(token: token),
      );

      if (response.statusCode == 200) {
        return User.fromJson(jsonDecode(response.body));
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  static Future<User?> updateUser(String token, {int? pointsDelta, String? description, String? source}) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/user/update'),
        headers: await _authHeaders(token: token),
        body: jsonEncode({
          if (pointsDelta != null) 'points_delta': pointsDelta,
          if (description != null) 'description': description,
          if (source != null) 'source': source,
        }),
      );

      if (response.statusCode == 200) {
        return User.fromJson(jsonDecode(response.body));
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  // Games endpoints
  static Future<List<Game>> getGames({dynamic categoryId, String? sort}) async {
    final prefs = await SharedPreferences.getInstance();
    final cacheKey =
        categoryId != null ? 'cached_games_${categoryId}_$sort' : 'cached_games_all_$sort';
    try {
      var uriStr = '$baseUrl/games';
      List<String> queryParams = [];
      if (categoryId != null) {
        queryParams.add('category_id=$categoryId');
      }
      if (sort != null) {
        queryParams.add('sort=$sort');
      }
      if (queryParams.isNotEmpty) {
        uriStr += '?${queryParams.join('&')}';
      }
      final uri = Uri.parse(uriStr);
      final response = await http.get(
        uri,
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        try {
          await prefs.setString(cacheKey, response.body);
        } catch (_) {}
        return data.map((json) => Game.fromJson(json)).toList();
      }

      // fallback to cache
      if (prefs.containsKey(cacheKey)) {
        try {
          final cached = prefs.getString(cacheKey)!;
          final List<dynamic> data = jsonDecode(cached);
          return data.map((json) => Game.fromJson(json)).toList();
        } catch (_) {
          return [];
        }
      }
      return [];
    } catch (e) {
      if (prefs.containsKey(cacheKey)) {
        try {
          final cached = prefs.getString(cacheKey)!;
          final List<dynamic> data = jsonDecode(cached);
          return data.map((json) => Game.fromJson(json)).toList();
        } catch (_) {
          return [];
        }
      }
      return [];
    }
  }

  static Future<List<Transaction>> getTransactions(String token) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/transactions'),
        headers: await _authHeaders(token: token),
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data.map((json) => Transaction.fromJson(json)).toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  static Future<Transaction?> getTransactionStatus(String token, int txId) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/transactions/$txId/status'),
        headers: await _authHeaders(token: token),
      ).timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        if (data['transaction'] is Map<String, dynamic>) {
          return Transaction.fromJson(data['transaction']);
        }
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  static Future<List<PointTransaction>> getPointTransactions(String token) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/rewards/point-transactions'),
        headers: await _authHeaders(token: token),
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data.map((json) => PointTransaction.fromJson(json)).toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  static Future<Map<String, dynamic>> createTransaction(
    String token, {
    required String gameId,
    required String playerIdentifier,
    required int amount, // amount in points
    int? packageId,
    String? packageName,
    String? imageUrl,
    BuildContext? context,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/transactions/create'),
        headers: await _authHeaders(token: token),
        body: jsonEncode({
          'game_id': gameId,
          'player_identifier': playerIdentifier,
          'amount': amount,
          if (packageId != null) 'package_id': packageId,
          if (packageName != null) 'package_name': packageName,
        }),
      );

      final respBody =
          response.body.isNotEmpty ? jsonDecode(response.body) : {};

      // Also write the request to Firestore for real-time tracking.
      try {
        final firestore = fs.FirebaseFirestore.instance;
        String gameName = gameId;
        String inputTypeVal = 'id';
        try {
          final games = await CacheService.loadGames();
          Game? found;
          final matches = games.where((gg) => gg.id == gameId).toList();
          if (matches.isNotEmpty) found = matches.first;
          if (found != null) {
            gameName = found.name;
            inputTypeVal = found.inputType ?? 'id';
          }
        } catch (_) {}

        String userIdStr = 'unknown';
        try {
          if (context != null) {
            final auth = Provider.of<AuthProvider>(context, listen: false);
            final uid = auth.user?.id;
            if (uid != null) {
              userIdStr = uid.toString();
            } else {
              final storedUserId = await StorageService.getUserId();
              userIdStr =
                  storedUserId != null ? storedUserId.toString() : 'unknown';
            }
          } else {
            final storedUserId = await StorageService.getUserId();
            userIdStr =
                storedUserId != null ? storedUserId.toString() : 'unknown';
          }
        } catch (_) {
          final storedUserId = await StorageService.getUserId();
          userIdStr =
              storedUserId != null ? storedUserId.toString() : 'unknown';
        }

        // Debug: print userId used for Firestore
        try {
          print('Firestore write userId: $userIdStr');
        } catch (_) {}

        Map<String, dynamic> requestData = {
          'gameName': gameName,
          'packageName': packageName ?? '',
          'playerId': playerIdentifier,
          'pricePoints': amount,
          'gameImage': imageUrl ?? '',
          'status': 'pending',
          'userId': userIdStr,
          'inputType': inputTypeVal,
          'timestamp': fs.FieldValue.serverTimestamp(),
        };

        if (respBody['transaction'] != null && respBody['transaction']['id'] != null) {
          requestData['transactionId'] = respBody['transaction']['id'].toString();
        } else if (respBody['id'] != null) {
          requestData['transactionId'] = respBody['id'].toString();
        }

        await firestore.collection('requests').add(requestData);
        print('✅ Request sent to database successfully!');
      } catch (e) {
        print('Firestore write failed: $e');
      }

      return respBody;
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  // Rewards & Session-Based Mini-Game endpoints
  static Future<Map<String, dynamic>> getAdConfig() async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/rewards/ad-config'),
            headers: {'Content-Type': 'application/json'},
          )
          .timeout(const Duration(seconds: 6));
      return jsonDecode(response.body);
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  static Future<Map<String, dynamic>> getRewardsHubStatus(String token) async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/rewards/status'),
            headers: await _authHeaders(token: token),
          )
          .timeout(const Duration(seconds: 12));
      return jsonDecode(response.body);
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  static Future<Map<String, dynamic>> startGameSession(
      String token, String gameKey) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/rewards/session/start'),
            headers: await _authHeaders(token: token),
            body: jsonEncode({'game_key': gameKey}),
          )
          .timeout(const Duration(seconds: 12));
      return jsonDecode(response.body);
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  static Future<Map<String, dynamic>> recordGameWin(
    String token, {
    required String sessionToken,
    required int score,
    required bool won,
    bool draw = false,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/rewards/session/win'),
            headers: await _authHeaders(token: token),
            body: jsonEncode({
              'session_token': sessionToken,
              'score': score,
              'won': won,
              'draw': draw,
            }),
          )
          .timeout(const Duration(seconds: 12));
      return jsonDecode(response.body);
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  static Future<Map<String, dynamic>> getWeeklyLeaderboard(
      {String? token}) async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/rewards/leaderboard'),
            headers: token != null
                ? await _authHeaders(token: token)
                : {'Content-Type': 'application/json'},
          )
          .timeout(const Duration(seconds: 12));
      return jsonDecode(response.body);
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  static Future<Map<String, dynamic>> claimGameSession(
    String token, {
    required String sessionToken,
    required int score,
    required bool won,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/rewards/session/claim'),
            headers: await _authHeaders(token: token),
            body: jsonEncode({
              'session_token': sessionToken,
              'score': score,
              'won': won,
            }),
          )
          .timeout(const Duration(seconds: 15));
      return jsonDecode(response.body);
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  static Future<Map<String, dynamic>> claimDaily20Bonus(String token) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/rewards/claim-daily-bonus'),
            headers: await _authHeaders(token: token),
          )
          .timeout(const Duration(seconds: 15));
      return jsonDecode(response.body);
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  static Future<void> trackInterstitialAd(String token) async {
    try {
      await http
          .post(
            Uri.parse('$baseUrl/rewards/track-interstitial'),
            headers: await _authHeaders(token: token),
          )
          .timeout(const Duration(seconds: 6));
    } catch (_) {}
  }

  static Future<Map<String, dynamic>> ticketsStatus(String token) async {
    return getRewardsHubStatus(token);
  }

  static Future<Map<String, dynamic>> claimTicket(String token) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/rewards/claim-ticket'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );
      return json.decode(response.body);
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  static Future<Map<String, dynamic>> claimBonusTickets(String token) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/rewards/claim-bonus-tickets'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );
      return json.decode(response.body);
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  static Future<Map<String, dynamic>> playGame(String token, String gameName, {int? points}) async {
    try {
      final body = <String, dynamic>{'game_name': gameName};
      if (points != null) {
        body['points'] = points;
      }
      final response = await http.post(
        Uri.parse('$baseUrl/rewards/play-game'),
        headers: await _authHeaders(token: token),
        body: jsonEncode(body),
      );
      return jsonDecode(response.body);
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  static Future<Map<String, dynamic>> claimStreak(String token, {bool isWeeklyBox = false}) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/rewards/claim-streak'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: json.encode({'is_weekly_box': isWeeklyBox}),
      );
      return json.decode(response.body);
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  static Future<Map<String, dynamic>> convertPoints(
      String token, int points) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/rewards/convert'),
        headers: await _authHeaders(token: token),
        body: jsonEncode({'points': points}),
      );

      return jsonDecode(response.body);
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  static Future<Map<String, dynamic>> applyPromoCode(String code, String token) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/marketing/apply-code'),
        headers: await _authHeaders(token: token),
        body: jsonEncode({'code': code}),
      ).timeout(const Duration(seconds: 15));

      final data = jsonDecode(response.body);
      return data;
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  // Health check
  static Future<bool> checkHealth() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/health'),
        headers: {'Content-Type': 'application/json'},
      );

      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  // Categories endpoint
  static Future<List<Category>> getCategories() async {
    final prefs = await SharedPreferences.getInstance();
    const cacheKey = 'cached_categories';
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/categories'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        // cache raw json string
        try {
          await prefs.setString(cacheKey, response.body);
        } catch (_) {}
        return data.map((json) => Category.fromJson(json)).toList();
      }

      // fallback to cache when non-200
      if (prefs.containsKey(cacheKey)) {
        final cached = prefs.getString(cacheKey)!;
        final List<dynamic> data = jsonDecode(cached);
        return data.map((json) => Category.fromJson(json)).toList();
      }
      return [];
    } catch (e) {
      // offline: return cached if available
      if (prefs.containsKey(cacheKey)) {
        try {
          final cached = prefs.getString(cacheKey)!;
          final List<dynamic> data = jsonDecode(cached);
          return data.map((json) => Category.fromJson(json)).toList();
        } catch (_) {
          return [];
        }
      }
      return [];
    }
  }

  // Fetch a single game's details (uses cached_game_{gameId} on failure)
  static Future<Game?> getGameDetails(String gameId) async {
    final prefs = await SharedPreferences.getInstance();
    final cacheKey = 'cached_game_$gameId';
    try {
      // Try fetching all games and find the requested one (backend does not expose single-game endpoint)
      final response = await http.get(Uri.parse('$baseUrl/games'),
          headers: {'Content-Type': 'application/json'});
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        final found = data.cast<Map<String, dynamic>>().firstWhere(
            (m) => m['id'].toString() == gameId.toString(),
            orElse: () => {});
        if (found.isNotEmpty) {
          try {
            await prefs.setString(cacheKey, jsonEncode(found));
          } catch (_) {}
          return Game.fromJson(found);
        }
      }

      // fallback to cache
      if (prefs.containsKey(cacheKey)) {
        try {
          final cached = prefs.getString(cacheKey)!;
          final Map<String, dynamic> data = jsonDecode(cached);
          return Game.fromJson(data);
        } catch (_) {
          return null;
        }
      }
      return null;
    } catch (e) {
      if (prefs.containsKey(cacheKey)) {
        try {
          final cached = prefs.getString(cacheKey)!;
          final Map<String, dynamic> data = jsonDecode(cached);
          return Game.fromJson(data);
        } catch (_) {
          return null;
        }
      }
      return null;
    }
  }

  // Update profile using multipart request. Retrieves token from StorageService.
  // Sends field 'name' and file under key 'image'. Returns map with statusCode and body.
  static Future<Map<String, dynamic>> updateProfile(String name, File? image,
      {String? email, int? userId, String? phoneNumber, String? country}) async {
    try {
      final token = await StorageService.getToken();
      if (token == null) {
        return {
          'status': 'error',
          'message': 'Not authenticated',
          'statusCode': 401
        };
      }

      final uri = Uri.parse('$baseUrl/user/profile');
      final request = http.MultipartRequest('PUT', uri);
      // Add authorization header for multipart request (no content-type)
      request.headers.addAll(await _authHeaders(token: token, json: false));
      request.fields['name'] = name;
      if (email != null) request.fields['email'] = email;
      if (userId != null) request.fields['user_id'] = userId.toString();
      if (phoneNumber != null) request.fields['phone_number'] = phoneNumber;
      if (country != null) request.fields['country'] = country;

      if (image != null) {
        if (await image.exists()) {
          // Use 'avatar' as the multipart field key (server commonly expects this)
          final mf = await http.MultipartFile.fromPath('avatar', image.path);
          request.files.add(mf);
        } else {
          print(
              'ApiService.updateProfile: image file does not exist: ${image.path}');
        }
      }

      final streamed = await request.send();
      final respStr = await streamed.stream.bytesToString();
      print(
          'ApiService.updateProfile response (${streamed.statusCode}): $respStr');

      dynamic body;
      try {
        body = respStr.isNotEmpty ? jsonDecode(respStr) : {};
      } catch (e) {
        body = {'raw': respStr};
      }

      // Debug: print parsed body
      try {
        print('ApiService.updateProfile parsed body: $body');
      } catch (_) {}

      // If server returned a user object with avatar, persist immediately
      try {
        if (body is Map) {
          final userNode = body['user'] ?? body;
          if (userNode is Map) {
            final avatar = userNode['avatar'] ??
                userNode['image'] ??
                userNode['profile_pic'] ??
                userNode['avatar_url'];
            if (avatar != null) {
              try {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString(
                    AppConstants.keyUserImage, avatar.toString());
              } catch (_) {}
              try {
                await StorageService.saveUserImage(avatar.toString());
              } catch (_) {}

              // Update in-memory User.current when possible
              try {
                if (User.current != null) {
                  User.current =
                      User.current!.copyWith(avatarUrl: avatar.toString());
                  await User.current!.saveToPrefs();
                } else if (userNode is Map) {
                  try {
                    final u = User.fromJson(userNode.cast<String, dynamic>());
                    User.current = u;
                    await u.saveToPrefs();
                  } catch (_) {}
                }
              } catch (_) {}
            }
          }
        }
      } catch (_) {}

      return {'statusCode': streamed.statusCode, 'body': body};
    } catch (e) {
      print('ApiService.updateProfile error: $e');
      return {
        'status': 'error',
        'message': _getErrorMessage(e),
        'statusCode': 0
      };
    }
  }

  // Change password. Retrieves token internally and POSTs JSON.
  static Future<Map<String, dynamic>> changePassword(
      String oldPassword, String newPassword) async {
    try {
      final token = await StorageService.getToken();
      if (token == null) {
        return {
          'status': 'error',
          'message': 'Not authenticated',
          'statusCode': 401
        };
      }

      final response = await http.put(
        Uri.parse('$baseUrl/user/change-password'),
        headers: await _authHeaders(token: token),
        body: jsonEncode(
            {'old_password': oldPassword, 'new_password': newPassword}),
      );

      print(
          'ApiService.changePassword response (${response.statusCode}): ${response.body}');
      dynamic body;
      try {
        body = response.body.isNotEmpty ? jsonDecode(response.body) : {};
      } catch (e) {
        body = {'raw': response.body};
      }

      return {'statusCode': response.statusCode, 'body': body};
    } catch (e) {
      print('ApiService.changePassword error: $e');
      return {
        'status': 'error',
        'message': _getErrorMessage(e),
        'statusCode': 0
      };
    }
  }

  // Delete account.
  static Future<Map<String, dynamic>> deleteAccount() async {
    try {
      final token = await StorageService.getToken();
      if (token == null) {
        return {
          'status': 'error',
          'message': 'Not authenticated',
          'statusCode': 401
        };
      }

      final response = await http
          .delete(
            Uri.parse('$baseUrl/user/delete'),
            headers: await _authHeaders(token: token),
          )
          .timeout(const Duration(seconds: 20));

      dynamic body;
      try {
        body = response.body.isNotEmpty ? jsonDecode(response.body) : {};
      } catch (e) {
        body = {'raw': response.body};
      }

      return {'statusCode': response.statusCode, 'body': body};
    } catch (e) {
      return {
        'status': 'error',
        'message': _getErrorMessage(e),
        'statusCode': 0
      };
    }
  }

  // Support Endpoints
  static Future<Map<String, dynamic>> supportTicketsList({String? token}) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/support/tickets'),
        headers: await _authHeaders(token: token),
      );
      if (response.statusCode == 200) {
        return jsonDecode(utf8.decode(response.bodyBytes));
      } else {
        return {'status': 'error', 'message': 'Failed to load tickets'};
      }
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  static Future<Map<String, dynamic>> supportCreateTicket(String subject, String type, {String? token}) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/support/tickets/create'),
        headers: await _authHeaders(token: token, json: true),
        body: jsonEncode({
          'subject': subject,
          'ticket_type': type,
        }),
      );
      if (response.statusCode == 200) {
        return jsonDecode(utf8.decode(response.bodyBytes));
      } else {
        return {'status': 'error', 'message': 'Failed to create ticket'};
      }
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  static Future<Map<String, dynamic>> supportChat(int ticketId, {String? token}) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/support/chat/$ticketId'),
        headers: await _authHeaders(token: token),
      );
      if (response.statusCode == 200) {
        return jsonDecode(utf8.decode(response.bodyBytes));
      } else {
        return {'status': 'error', 'message': 'Failed to load chat'};
      }
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  static Future<Map<String, dynamic>> supportSend(int ticketId, String message, {String? token, File? image}) async {
    try {
      final uri = Uri.parse('$baseUrl/support/send/$ticketId');
      final request = http.MultipartRequest('POST', uri);
      
      final headers = await _authHeaders(token: token, json: false);
      request.headers.addAll(headers);
      
      request.fields['message'] = message;
      
      if (image != null) {
        request.files.add(await http.MultipartFile.fromPath('image', image.path));
      }
      
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      
      if (response.statusCode == 200 || response.statusCode == 201) {
        return jsonDecode(utf8.decode(response.bodyBytes));
      } else {
        return {'status': 'error', 'message': 'Failed to send message'};
      }
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  static Future<Map<String, dynamic>> supportCloseTicket(int ticketId, String token) async {
    try {
      final uri = Uri.parse('$baseUrl/support/close/$ticketId');
      final headers = await _authHeaders(token: token, json: true);
      
      final response = await http.post(
        uri,
        headers: headers,
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return jsonDecode(utf8.decode(response.bodyBytes));
      } else {
        return {'status': 'error'};
      }
    } catch (e) {
      return {'status': 'error'};
    }
  }

  static Future<Map<String, dynamic>> supportDeleteTicket(int ticketId, String token) async {
    try {
      final uri = Uri.parse('$baseUrl/support/delete/$ticketId');
      final headers = await _authHeaders(token: token, json: true);
      
      final response = await http.delete(
        uri,
        headers: headers,
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return jsonDecode(utf8.decode(response.bodyBytes));
      } else {
        return {'status': 'error'};
      }
    } catch (e) {
      return {'status': 'error'};
    }
  }

  // Notifications Endpoints
  static Future<Map<String, dynamic>> getNotifications(String token) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/notifications'),
        headers: await _authHeaders(token: token),
      );
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  static Future<Map<String, dynamic>> markNotificationRead(int notificationId, String token) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/notifications/$notificationId/read'),
        headers: await _authHeaders(token: token),
      );
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  static Future<Map<String, dynamic>> deleteNotification(int notificationId, String token) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/notifications/$notificationId/delete'),
        headers: await _authHeaders(token: token),
      );
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  static Future<Map<String, dynamic>> updateFcmToken(String fcmToken, String token) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/update_fcm_token/'),
        headers: await _authHeaders(token: token, json: true),
        body: jsonEncode({'fcm_token': fcmToken}),
      );
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  // Resolve relative media/static asset paths against server root URL
  static String resolveMediaUrl(String? rawPath) {
    final path = (rawPath ?? '').trim();
    if (path.isEmpty) return '';
    if (path.startsWith('http://') || path.startsWith('https://') || path.startsWith('assets/')) {
      return path;
    }
    var root = baseUrl;
    if (root.endsWith('/api')) root = root.substring(0, root.length - 4);
    if (root.endsWith('/')) root = root.substring(0, root.length - 1);
    return path.startsWith('/') ? '$root$path' : '$root/$path';
  }

  // Detect whether a catalog game supports pre-topup Free Fire or TikTok lookup
  static String? detectLookupGameKey(Game game) {
    if ((game.inputType ?? 'id') == 'none') return null;
    final haystack = '${game.id} ${game.name} ${game.nameAr ?? ''} ${game.nameEn ?? ''}'.toLowerCase();
    if (haystack.contains('free_fire') || haystack.contains('free fire') || haystack.contains('فري فاير')) {
      return 'free_fire';
    }
    if (haystack.contains('tiktok') || haystack.contains('تيك توك')) {
      return 'tiktok';
    }
    return null;
  }

  // Public account verification lookup for Free Fire and TikTok
  static Future<Map<String, dynamic>> lookupAccount({
    required String gameKey,
    required String query,
    String region = '',
  }) async {
    try {
      final params = <String, String>{
        'game': gameKey,
        'q': query.trim(),
        if (region.trim().isNotEmpty) 'region': region.trim(),
      };
      final uri = Uri.parse('$baseUrl/game-lookup/').replace(queryParameters: params);
      final response = await http.get(uri).timeout(const Duration(seconds: 26));
      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is Map<String, dynamic>) return decoded;
      }
      return {'status': 'error', 'message': 'تعذر التحقق من الحساب حالياً، يرجى المحاولة مجدداً.'};
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }

  // Free Fire 1v1 competitive comparison lookup
  static Future<Map<String, dynamic>> compareFreeFireAccounts({
    required String id1,
    required String id2,
    String region = '',
  }) async {
    try {
      final params = <String, String>{
        'id1': id1.trim(),
        'id2': id2.trim(),
        if (region.trim().isNotEmpty) 'region': region.trim(),
      };
      final uri = Uri.parse('$baseUrl/free-fire-compare/').replace(queryParameters: params);
      final response = await http.get(uri).timeout(const Duration(seconds: 28));
      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is Map<String, dynamic>) return decoded;
      }
      return {'status': 'error', 'message': 'تعذر إجراء المقارنة حالياً، يرجى المحاولة مجدداً.'};
    } catch (e) {
      return {'status': 'error', 'message': _getErrorMessage(e)};
    }
  }
}

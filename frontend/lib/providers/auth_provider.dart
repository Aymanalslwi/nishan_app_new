import 'package:flutter/foundation.dart';
import '../models/user.dart';
import '../services/storage_service.dart';
import '../services/api_service.dart';
import '../services/fcm_service.dart';
import '../services/cache_service.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthProvider with ChangeNotifier {
  static const String _googleServerClientId =
      '741433562163-ue51v8nskfn7e8p3ntragime0n2jlnsb.apps.googleusercontent.com';

  User? _user;
  String? _token;
  bool _isGuest = false;
  bool _isAdmin = false;
  bool _isLoading = false;
  bool _isGoogleLoading = false;
  bool _googleCancelled = false;
  String? _error;

  User? get user => _user;
  String? get token => _token;
  bool get isGuest => _isGuest;
  bool get isLoading => _isLoading;
  bool get isGoogleLoading => _isGoogleLoading;
  bool get googleCancelled => _googleCancelled;
  String? get error => _error;
  bool get isAuthenticated => _token != null && !_isGuest;
  bool get isAdmin => _isAdmin;

  Future<void> init() async {
    _token = await StorageService.getToken();
    _isGuest = await StorageService.getGuestMode();
    final storedAdmin = await StorageService.getIsAdmin();
    _isAdmin = storedAdmin ?? false;

    if (_token != null && !_isGuest) {
      // Try to refresh profile from server; if offline, try to populate minimal user from stored info + cached balance
      final fresh = await ApiService.getProfile(_token!);
      if (fresh != null) {
        _user = fresh;
        User.current = fresh;
        _isAdmin = fresh.isAdmin;
        // cache points for offline
        await CacheService.savePoints(_user!.points);
      } else {
        // offline fallback: restore minimal user from Storage and cached balance
        final uid = await StorageService.getUserId();
        final uname = await StorageService.getUsername();
        final uimage = await StorageService.getUserImage();
        final cachedPoints = await CacheService.loadPoints();
        if (uid != null && uname != null) {
          _user = User(
            id: uid,
            nishanId: (10000000 + uid).toString(),
            username: uname,
            avatarUrl: uimage,
            email: null,
            points: cachedPoints ?? 0,
          );
          User.current = _user;
        }
      }
    }

    if (_token != null && User.current != null) {
      try {
        await FCMService.sendCurrentToken();
      } catch (_) {}
    }

    // notify listeners of current auth/profile state
    notifyListeners();
  }

  Future<Map<String, dynamic>> sendOtp(String email) async {
    final result = await ApiService.sendOtp(email);
    return result;
  }

  Future<bool> register(String username, String password,
      {String? email, String? otpCode}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    final result = await ApiService.register(
      username,
      password,
      email: email,
      otpCode: otpCode,
    );

    // ApiService.register now returns {'success': bool, 'message': string, 'data': parsed}
    final success = result['success'] == true ||
        (result['data'] is Map &&
            (result['data']['status'] == 'success' ||
                result['data']['token'] != null));
    final message = (result['message'] ?? '').toString();
    final data = result['data'];

    if (success) {
      // extract token/user from returned data if present
      if (data is Map) {
        _token = data['token'] ?? data['access_token'] ?? result['token'];
        try {
          if (data['user'] != null && data['user'] is Map) {
            _user = User.fromJson(Map<String, dynamic>.from(data['user']));
            try {
              final isAdminVal = data['user']['is_admin'] ?? data['is_admin'];
              _isAdmin = (isAdminVal == true || isAdminVal == 'true');
            } catch (_) {}
          } else if (data['username'] != null) {
            _user = User.fromJson(Map<String, dynamic>.from(data));
            try {
              final isAdminVal = data['is_admin'];
              _isAdmin = (isAdminVal == true || isAdminVal == 'true');
            } catch (_) {}
          }
        } catch (_) {}
      }

      User.current = _user;
      _isGuest = false;

      if (_token != null) await StorageService.saveToken(_token!);
      if (_user != null) {
        await StorageService.saveUserId(_user!.id);
        await StorageService.saveUsername(_user!.username);
        await _user!.saveToPrefs();
      }
      await StorageService.saveGuestMode(false);

      _isLoading = false;
      notifyListeners();
      return true;
    } else {
      // Use friendly mapped message from ApiService when available
      _error = message.isNotEmpty ? message : 'An error occurred during registration';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> login(String username, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    final result = await ApiService.login(username, password);

    // result may be parsed JSON from server. Consider success if token or status indicates it
    bool success = false;
    dynamic data = result;
    String message = '';

    if (result is Map) {
      data = result;
      message = (result['message'] ?? result['error'] ?? '')?.toString() ?? '';
      success = (result['status'] == 'success') ||
          (result['success'] == true) ||
          (result['token'] != null) ||
          (result['access_token'] != null);
    }

    if (success) {
      // extract token and user
      if (data is Map) {
        _token = data['token'] ?? data['access_token'] ?? _token;
        try {
          if (data['user'] != null && data['user'] is Map) {
            _user = User.fromJson(Map<String, dynamic>.from(data['user']));
            // read is_admin flag from server response when present
            try {
              final isAdminVal = data['is_admin'] ?? data['user']['is_admin'];
              _isAdmin = (isAdminVal == true || isAdminVal == 'true');
            } catch (_) {}
          } else if (data['id'] != null && data['username'] != null) {
            _user = User.fromJson(Map<String, dynamic>.from(data));
            try {
              final isAdminVal = data['is_admin'];
              _isAdmin = (isAdminVal == true || isAdminVal == 'true');
            } catch (_) {}
          }
        } catch (_) {}
      }

      User.current = _user;
      _isGuest = false;

      if (_token != null) await StorageService.saveToken(_token!);
      if (_user != null) {
        await StorageService.saveUserId(_user!.id);
        await StorageService.saveUsername(_user!.username);
        await _user!.saveToPrefs();
      }
      await StorageService.saveIsAdmin(_isAdmin);
      await StorageService.saveGuestMode(false);
      
      try {
        await FCMService.sendCurrentToken();
      } catch (_) {}

      _isLoading = false;
      notifyListeners();
      return true;
    } else {
      _error = message.isNotEmpty
          ? message
          : 'Error: Incorrect username or password';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> googleSignIn() async {
    _isGoogleLoading = true;
    _googleCancelled = false;
    _error = null;
    notifyListeners();
    
    try {
      final GoogleSignIn googleSignInInstance = GoogleSignIn(
        scopes: const ['email', 'profile'],
        serverClientId: _googleServerClientId,
      );
      final GoogleSignInAccount? googleUser = await googleSignInInstance.signIn();
      
      if (googleUser == null) {
        // User canceled the sign-in flow
        _googleCancelled = true;
        _isGoogleLoading = false;
        notifyListeners();
        return false;
      }

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final String? idToken = googleAuth.idToken;

      if (idToken == null || idToken.isEmpty) {
        _error = 'تعذر التحقق من حساب Google، يرجى المحاولة مجدداً.';
        _isGoogleLoading = false;
        notifyListeners();
        return false;
      }

      final result = await ApiService.googleAuth(idToken);

      bool success = false;
      dynamic data = result;
      String message = '';

    if (result is Map) {
      data = result;
      message = (result['message'] ?? result['error'] ?? '')?.toString() ?? '';
      success = (result['status'] == 'success') ||
          (result['success'] == true) ||
          (result['token'] != null) ||
          (result['access_token'] != null);
    }

    if (success) {
      if (data is Map) {
        _token = data['token'] ?? data['access_token'] ?? _token;
        try {
          if (data['user'] != null && data['user'] is Map) {
            _user = User.fromJson(Map<String, dynamic>.from(data['user']));
            try {
              final isAdminVal = data['is_admin'] ?? data['user']['is_admin'];
              _isAdmin = (isAdminVal == true || isAdminVal == 'true');
            } catch (_) {}
          } else if (data['id'] != null && data['username'] != null) {
            _user = User.fromJson(Map<String, dynamic>.from(data));
            try {
              final isAdminVal = data['is_admin'];
              _isAdmin = (isAdminVal == true || isAdminVal == 'true');
            } catch (_) {}
          }
        } catch (_) {}
      }

      User.current = _user;
      _isGuest = false;

      if (_token != null) await StorageService.saveToken(_token!);
      if (_user != null) {
        await StorageService.saveUserId(_user!.id);
        await StorageService.saveUsername(_user!.username);
        await _user!.saveToPrefs();
      }
      await StorageService.saveIsAdmin(_isAdmin);
      await StorageService.saveGuestMode(false);

      try {
        await FCMService.sendCurrentToken();
      } catch (_) {}

      _isGoogleLoading = false;
      notifyListeners();
      return true;
    } else {
      _error = message.isNotEmpty ? message : 'تعذر تسجيل الدخول عبر Google، حاول مجدداً.';
      _isGoogleLoading = false;
      notifyListeners();
      return false;
    }
    } catch (e) {
      debugPrint('GoogleSignIn exception: $e');
      _error = 'تعذر الاتصال بخدمات Google، تأكد من تحديث خدمات Google Play والإنترنت.';
      _isGoogleLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> guestMode() async {
    _isGuest = true;
    _token = null;
    _user = null;
    User.current = null;

    await StorageService.saveGuestMode(true);
    notifyListeners();
  }

  Future<void> refreshProfile() async {
    if (_token == null) return;

    final user = await ApiService.getProfile(_token!);
    if (user != null) {
      _user = user;
      await _user!.saveToPrefs();
      // cache current points for offline display
      await CacheService.savePoints(_user!.points);
      notifyListeners();
    }
  }

  Future<void> logout() async {
    if (_token != null) {
      try {
        await ApiService.updateFcmToken('', _token!);
      } catch (_) {}
    }

    _user = null;
    _token = null;
    User.current = null;
    _isGuest = false;
    _error = null;

    try {
      final GoogleSignIn googleSignInInstance = GoogleSignIn(
        serverClientId: _googleServerClientId,
      );
      await googleSignInInstance.signOut();
    } catch (_) {}

    await StorageService.clearAll();
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}

import 'package:shared_preferences/shared_preferences.dart';
import '../services/storage_service.dart';
import '../services/runtime_config.dart';
import 'daily_progress.dart';

class User {
  static User? current;

  final int id;
  final String nishanId;
  final String username;
  final String? avatarUrl;
  final String? email;
  final String? phoneNumber;
  final String? country;
  final int points;
  final int tickets;
  final int dailyTicketsEarned;
  final bool isAdmin;
  final DateTime? createdAt;
  final DateTime? lastLogin;
  final DailyProgress? dailyProgress;
  final String? registrationSource;
  final bool hasUsedPromoCode;

  User({
    required this.id,
    required this.nishanId,
    required this.username,
    this.avatarUrl,
    this.email,
    this.phoneNumber,
    this.country,
    required this.points,
    this.tickets = 0,
    this.dailyTicketsEarned = 0,
    this.isAdmin = false,
    this.createdAt,
    this.lastLogin,
    this.dailyProgress,
    this.registrationSource,
    this.hasUsedPromoCode = false,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    String? parsedAvatar = (json['avatar'] ??
              json['image'] ??
              json['profile_pic'] ??
              json['avatar_url'])
          ?.toString();
          
    if (parsedAvatar != null && parsedAvatar.startsWith('/')) {
      parsedAvatar = '${RuntimeConfig.baseUrl}$parsedAvatar';
    }

    return User(
      id: json['id'],
      nishanId: json['nishan_id'] ?? (json['id'] != null ? (10000000 + (json['id'] as num).toInt()).toString() : ''),
      username: json['username'] ?? json['name'] ?? '',
      avatarUrl: parsedAvatar,
      email: json['email'] ?? json['email_address'],
      phoneNumber: json['phone_number'],
      country: json['country'],
      points: (json['points'] as num?)?.toInt() ?? 0,
      tickets: (json['tickets'] as num?)?.toInt() ?? 0,
      dailyTicketsEarned: (json['daily_tickets_earned'] as num?)?.toInt() ?? 0,
      isAdmin: json['is_admin'] ?? false,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : null,
      lastLogin: json['last_login'] != null
          ? DateTime.parse(json['last_login'])
          : null,
      dailyProgress: json['daily_progress'] != null
          ? DailyProgress.fromJson(json['daily_progress'])
          : null,
      registrationSource: json['registration_source'],
      hasUsedPromoCode: json['has_used_promo_code'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nishan_id': nishanId,
      'username': username,
      'avatar': avatarUrl,
      'email': email,
      'phone_number': phoneNumber,
      'country': country,
      'points': points,
      'tickets': tickets,
      'daily_tickets_earned': dailyTicketsEarned,
      'is_admin': isAdmin,
      'created_at': createdAt?.toIso8601String(),
      'last_login': lastLogin?.toIso8601String(),
      'daily_progress': dailyProgress?.toJson(),
      'registration_source': registrationSource,
      'has_used_promo_code': hasUsedPromoCode,
    };
  }

  User copyWith({
    int? id,
    String? nishanId,
    String? username,
    String? avatarUrl,
    String? email,
    String? phoneNumber,
    String? country,
    int? points,
    int? tickets,
    int? dailyTicketsEarned,
    bool? isAdmin,
    DateTime? createdAt,
    DateTime? lastLogin,
    String? registrationSource,
    bool? hasUsedPromoCode,
  }) {
    return User(
      id: id ?? this.id,
      nishanId: nishanId ?? this.nishanId,
      username: username ?? this.username,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      country: country ?? this.country,
      points: points ?? this.points,
      tickets: tickets ?? this.tickets,
      dailyTicketsEarned: dailyTicketsEarned ?? this.dailyTicketsEarned,
      isAdmin: isAdmin ?? this.isAdmin,
      createdAt: createdAt ?? this.createdAt,
      lastLogin: lastLogin ?? this.lastLogin,
      dailyProgress: dailyProgress ?? this.dailyProgress,
      registrationSource: registrationSource ?? this.registrationSource,
      hasUsedPromoCode: hasUsedPromoCode ?? this.hasUsedPromoCode,
    );
  }

  // Persist minimal user info to shared preferences
  Future<void> saveToPrefs() async {
    try {
      await StorageService.saveUserId(id);
      await StorageService.saveUsername(username);
      await StorageService.saveUserEmail(email);
      await StorageService.saveUserImage(avatarUrl);
      final prefs = await SharedPreferences.getInstance();
      if (phoneNumber != null) {
        await prefs.setString('user_phone', phoneNumber!);
      } else {
        await prefs.remove('user_phone');
      }
      if (country != null) {
        await prefs.setString('user_country', country!);
      } else {
        await prefs.remove('user_country');
      }
    } catch (_) {}
  }

  // Restore user from stored prefs (best-effort minimal user)
  static Future<User?> fromPrefs() async {
    final uid = await StorageService.getUserId();
    final uname = await StorageService.getUsername();
    final uemail = await StorageService.getUserEmail();
    final uavatar = await StorageService.getUserImage();
    String? uphone;
    String? ucountry;
    try {
      final prefs = await SharedPreferences.getInstance();
      uphone = prefs.getString('user_phone');
      ucountry = prefs.getString('user_country');
    } catch (_) {}

    if (uid != null && uname != null) {
      final u = User(
        id: uid,
        nishanId: (10000000 + uid).toString(),
        username: uname,
        avatarUrl: uavatar,
        email: uemail,
        phoneNumber: uphone,
        country: ucountry,
        points: 0,
      );
      current = u;
      return u;
    }
    return null;
  }
}

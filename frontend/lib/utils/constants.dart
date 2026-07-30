class AppConstants {
  // API Configuration
  // Change this to your laptop's IP address when running on a physical device
  // Use your PC LAN IP when testing on a physical device on the same Wi-Fi
  static const String apiBaseUrl = 'https://nishan-app-new.onrender.com/api';

  // For physical device on same network, use:
  // static const String apiBaseUrl = 'http://192.168.0.102:3000/api';

  // For Android emulator, use:
  // static const String apiBaseUrl = 'http://192.168.0.102:3000/api';

  // App Configuration
  static const String appName = 'Nishan';
  static const String appVersion = '1.0.0';
  static const bool isDemoMode = true;

  // Rewards Configuration (5-Tier System)
  static const int pointsToConvert = 1000;
  static const double conversionRate = 1000.0; // 1000 points = $1

  // Tier 1: Starter
  static const int tier1MaxPoints = 15;
  static const int tier1PointsPerAd = 3;
  static const int tier1MaxAds = 5;

  // Tier 2: Wheel
  static const int tier2MaxPoints = 20;

  // Tier 3: Scratch
  static const int tier3MaxPoints = 25;

  // Tier 4: Arena A
  static const int tier4MaxPoints = 30;

  // Tier 5: Arena B
  static const int tier5MaxPoints = 10;


  // Storage Keys
  static const String keyToken = 'auth_token';
  static const String keyUserId = 'user_id';
  static const String keyUsername = 'username';
  static const String keyThemeMode = 'theme_mode';
  static const String keyLocale = 'locale';
  static const String keyIsGuest = 'is_guest';
  static const String keyEmail = 'user_email';
  static const String keyUserImage = 'user_avatar';
  static const String keyIsAdmin = 'is_admin';
}




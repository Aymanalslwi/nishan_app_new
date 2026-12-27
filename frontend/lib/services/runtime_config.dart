import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/constants.dart';

class RuntimeConfig {
  static String baseUrl = AppConstants.apiBaseUrl;
  static const String _prefsKey = 'api_base_url';

  /// Initialize runtime config from persisted preferences.
  /// In release builds, always enforce the official HTTPS production API endpoint.
  static Future<void> init() async {
    if (kReleaseMode) {
      baseUrl = AppConstants.apiBaseUrl;
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefsKey);
      if (saved != null && saved.startsWith('https://')) {
        baseUrl = saved;
      }
    } catch (_) {}
  }

  /// Persist and set the base URL used by the app.
  static Future<void> setBaseUrl(String url) async {
    if (kReleaseMode) return;
    baseUrl = url;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, url);
    } catch (_) {}
  }
}

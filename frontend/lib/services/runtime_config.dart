import 'package:shared_preferences/shared_preferences.dart';
import '../utils/constants.dart';

class RuntimeConfig {
  static String baseUrl = AppConstants.apiBaseUrl;
  static const String _prefsKey = 'api_base_url';

  /// Initialize runtime config from persisted preferences.
  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefsKey);
      if (saved != null && saved.isNotEmpty) baseUrl = saved;
    } catch (_) {}
  }

  /// Persist and set the base URL used by the app.
  static Future<void> setBaseUrl(String url) async {
    baseUrl = url;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, url);
    } catch (_) {}
  }
}

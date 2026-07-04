import 'package:flutter/material.dart';
class AppColors {
  // Brand Main Colors
  static const Color primary = Color(0xFFD4AF37); // Teal
  static const Color primaryDark = Color(0xFFB8972E); // Dark Teal
  static const Color secondary = Color(0xFFF5A623); // Emerald / Green
  static const Color accent = Color(0xFFFFD700); // Cyan
  static const Color gold = Color(0xFFF59E0B); // Amber / Gold for rewards

  // Dark Theme Colors
  static const Color darkerBg = Color(0xFF010E24);
  static const Color darkBg = Color(0xFF021B4A);
  static const Color darkSurface = Color(0xFF032661);
  static const Color darkElevated = Color(0xFF0A3780);
  static const Color darkBorder = Color(0xFF0A3780);
  static const Color darkTextPrimary = Color(0xFFE5E7EB);
  static const Color darkTextMuted = Color(0xFF9CA3AF);
  static const Color darkTextFaint = Color(0xFF6B7280);

  static const Color royalBlue = Color(0xFF041E42);

  // Light Theme Colors
  static const Color lightBg = Color(0xFFFFFFFF); // Pure White
  static const Color lightSurface = Color(0xFFF8FAFC); // Clean off-white
  static const Color lightElevated = Color(0xFFF1F5F9); // Light slate
  static const Color lightBorder = Color(0xFFE2E8F0); // Subtle elegant border
  static const Color lightTextPrimary = royalBlue; // Royal Blue text!
  static const Color lightTextMuted = Color(0xFF334155); // Rich slate for readability
  static const Color lightTextFaint = Color(0xFF64748B); // Soft slate

  // Gradients
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [primary, secondary],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient accentGradient = LinearGradient(
    colors: [accent, Color(0xFFF5A623)], // Teal to Emerald
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

extension ThemeColorsExt on BuildContext {
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;

  /// Primary color: Royal Blue in Light Mode, Gold in Dark Mode.
  Color get dynamicPrimary => isDarkMode ? AppColors.primary : AppColors.royalBlue;

  /// Primary Dark color
  Color get dynamicPrimaryDark => isDarkMode ? AppColors.primary : AppColors.primaryDark;

  /// Highlight color: Gold in Light Mode, White in Dark Mode.
  Color get dynamicHighlight => isDarkMode ? Colors.white : AppColors.primary;

  /// Primary gradient: Royal Blue gradient in Light Mode, Gold gradient in Dark Mode.
  LinearGradient get dynamicPrimaryGradient => isDarkMode 
      ? AppColors.primaryGradient 
      : const LinearGradient(
          colors: [AppColors.royalBlue, Color(0xFF1E3A8A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
}

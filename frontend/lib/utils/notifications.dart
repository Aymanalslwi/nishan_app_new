import 'package:flutter/material.dart';
import '../widgets/animated_points_overlay.dart';
import '../l10n/app_translations.dart';

class AppNotifications {
  static void _show(
    BuildContext context,
    String message, {
    required Color bgColor,
    required IconData icon,
    Color textColor = Colors.white,
    Duration duration = const Duration(seconds: 3),
  }) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: textColor,
                  fontFamily: 'Cairo',
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: bgColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        elevation: 6,
        duration: duration,
      ),
    );
  }

  static void showSuccess(BuildContext context, String message) {
    _show(
      context,
      message,
      bgColor: const Color(0xFFD4AF37), // Green
      icon: Icons.check_circle_outline_rounded,
    );
  }

  static void showError(BuildContext context, String message) {
    _show(
      context,
      message,
      bgColor: const Color(0xFFD32F2F), // Red
      icon: Icons.error_outline_rounded,
    );
  }

  static void showInfo(BuildContext context, String message) {
    _show(
      context,
      message,
      bgColor: const Color(0xFF021B4A), // Blue
      icon: Icons.info_outline_rounded,
    );
  }

  static void showPointsEarned(BuildContext context, int points, {String? customMessage}) {
    // Trigger the animated points fountain overlay
    AnimatedPointsOverlay.show(context, points);

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    if (points >= 200) {
      // Tier 3: Huge Win -> Show an epic dialog instead of a snackbar
      _showBigWinDialog(context, points, customMessage);
      return;
    }

    // Determine Tier 1 vs Tier 2 styling
    final isTier2 = points >= 50;

    final primaryColor = isTier2 ? Colors.amberAccent : const Color(0xFFC0C0C0); // Silver for tier 1
    final bgColor = isTier2 ? const Color(0xFF2C3E50) : const Color(0xFF0A3780);
    final iconData = isTier2 ? Icons.stars_rounded : Icons.star_border_rounded;
    final title = customMessage ?? (isTier2 ? context.tr('notification_points_earned_tier2') : context.tr('notification_points_earned_tier1'));

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Container(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: primaryColor.withOpacity(0.2),
                  shape: BoxShape.circle,
                  border: Border.all(color: primaryColor.withOpacity(0.5)),
                ),
                child: Icon(iconData, color: primaryColor, size: isTier2 ? 32 : 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontFamily: 'Cairo',
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '+$points ${context.tr('point_suffix')}',
                      style: TextStyle(
                        color: primaryColor,
                        fontFamily: 'Outfit',
                        fontSize: isTier2 ? 18 : 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        backgroundColor: bgColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: primaryColor.withOpacity(isTier2 ? 0.4 : 0.2), width: 1.5),
        ),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        elevation: isTier2 ? 12 : 6,
        duration: Duration(seconds: isTier2 ? 5 : 3),
      ),
    );
  }

  // ── Tier 3: Epic Big Win Dialog ──────────────────────────────────────────
  static void _showBigWinDialog(BuildContext context, int points, String? customMessage) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: TweenAnimationBuilder(
            duration: const Duration(milliseconds: 800),
            tween: Tween<double>(begin: 0.5, end: 1.0),
            curve: Curves.elasticOut,
            builder: (context, double scale, child) {
              return Transform.scale(
                scale: scale,
                child: Container(
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFFD700), Color(0xFFFFA500)], // Gold to Orange
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(32),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.amber.withOpacity(0.6),
                        blurRadius: 30,
                        spreadRadius: 10,
                      )
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.emoji_events_rounded, color: Colors.white, size: 80),
                      const SizedBox(height: 16),
                      Text(
                        customMessage ?? context.tr('notification_epic_win'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.bold,
                          shadows: [Shadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2))],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '+$points',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 56,
                          fontFamily: 'Outfit',
                          fontWeight: FontWeight.w900,
                          height: 1.0,
                          shadows: [Shadow(color: Colors.black45, blurRadius: 10, offset: Offset(0, 4))],
                        ),
                      ),
                      Text(
                        context.tr('point_suffix'),
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 32),
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: Colors.orange.shade800,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            elevation: 4,
                          ),
                          onPressed: () => Navigator.pop(context),
                          child: Text(
                            context.tr('amazing_continue_btn'),
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, fontFamily: 'Cairo'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

import 'package:flutter/material.dart';
import '../utils/app_colors.dart';

class GlowingBackground extends StatelessWidget {
  const GlowingBackground({super.key});

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Positioned.fill(
      child: Container(
        color: isDark ? AppColors.darkBg : AppColors.lightBg,
        child: Stack(
          children: [
            // Top Right Huge Primary Glow
            Positioned(
              top: -100,
              right: -50,
              child: Container(
                width: 350,
                height: 350,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      context.dynamicPrimary.withValues(alpha: isDark ? 0.25 : 0.12),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            // Bottom Left Huge Accent Glow
            Positioned(
              bottom: -50,
              left: -100,
              child: Container(
                width: 400,
                height: 400,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.accent.withValues(alpha: isDark ? 0.2 : 0.08),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            // Center Right Secondary Glow
            Positioned(
              top: MediaQuery.of(context).size.height * 0.4,
              right: -150,
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.secondary.withValues(alpha: isDark ? 0.18 : 0.08),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            // Bottom Right small glow
            Positioned(
              bottom: 100,
              right: 20,
              child: Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      context.dynamicPrimary.withValues(alpha: isDark ? 0.15 : 0.05),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            // Top Left small glow
            Positioned(
              top: 150,
              left: -80,
              child: Container(
                width: 250,
                height: 250,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Colors.blueAccent.withValues(alpha: isDark ? 0.18 : 0.07),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            
            // Distinctive Floating Shapes (21 icons - smaller, more numerous, very clear)
            // 1. Top Left area
            Positioned(
              top: 80,
              left: 20,
              child: Transform.rotate(
                angle: -0.4,
                child: Icon(
                  Icons.sports_esports_outlined,
                  size: 36,
                  color: context.dynamicPrimary.withValues(alpha: isDark ? 0.24 : 0.14),
                ),
              ),
            ),
            // 2. Top Right area
            Positioned(
              top: 130,
              right: 30,
              child: Transform.rotate(
                angle: 0.3,
                child: Icon(
                  Icons.star_outline_rounded,
                  size: 32,
                  color: Colors.amber.withValues(alpha: isDark ? 0.28 : 0.16),
                ),
              ),
            ),
            // 3. Top Center area
            Positioned(
              top: 180,
              left: MediaQuery.of(context).size.width * 0.45,
              child: Transform.rotate(
                angle: -0.2,
                child: Icon(
                  Icons.diamond_outlined,
                  size: 28,
                  color: Colors.cyan.withValues(alpha: isDark ? 0.24 : 0.14),
                ),
              ),
            ),
            // 4. Upper Middle Left area
            Positioned(
              top: MediaQuery.of(context).size.height * 0.22,
              left: 40,
              child: Transform.rotate(
                angle: 0.5,
                child: Icon(
                  Icons.videogame_asset_outlined,
                  size: 42,
                  color: context.dynamicPrimary.withValues(alpha: isDark ? 0.24 : 0.14),
                ),
              ),
            ),
            // 5. Upper Middle Right area
            Positioned(
              top: MediaQuery.of(context).size.height * 0.25,
              right: 45,
              child: Transform.rotate(
                angle: -0.3,
                child: Icon(
                  Icons.flash_on_outlined,
                  size: 34,
                  color: Colors.orange.withValues(alpha: isDark ? 0.26 : 0.16),
                ),
              ),
            ),
            // 6. Middle Center-Left area
            Positioned(
              top: MediaQuery.of(context).size.height * 0.35,
              left: MediaQuery.of(context).size.width * 0.2,
              child: Transform.rotate(
                angle: 0.4,
                child: Icon(
                  Icons.emoji_events_outlined,
                  size: 38,
                  color: context.dynamicPrimary.withValues(alpha: isDark ? 0.24 : 0.14),
                ),
              ),
            ),
            // 7. Middle Center-Right area
            Positioned(
              top: MediaQuery.of(context).size.height * 0.38,
              right: MediaQuery.of(context).size.width * 0.25,
              child: Transform.rotate(
                angle: -0.5,
                child: Icon(
                  Icons.monetization_on_outlined,
                  size: 35,
                  color: Colors.amber.withValues(alpha: isDark ? 0.28 : 0.16),
                ),
              ),
            ),
            // 8. Middle Left area
            Positioned(
              top: MediaQuery.of(context).size.height * 0.45,
              left: 15,
              child: Transform.rotate(
                angle: -0.2,
                child: Icon(
                  Icons.rocket_launch_outlined,
                  size: 40,
                  color: AppColors.accent.withValues(alpha: isDark ? 0.24 : 0.14),
                ),
              ),
            ),
            // 9. Middle Right area
            Positioned(
              top: MediaQuery.of(context).size.height * 0.48,
              right: 20,
              child: Transform.rotate(
                angle: 0.6,
                child: Icon(
                  Icons.gamepad_outlined,
                  size: 44,
                  color: AppColors.secondary.withValues(alpha: isDark ? 0.24 : 0.14),
                ),
              ),
            ),
            // 10. Lower Middle Left area
            Positioned(
              top: MediaQuery.of(context).size.height * 0.58,
              left: 35,
              child: Transform.rotate(
                angle: 0.1,
                child: Icon(
                  Icons.shield_outlined,
                  size: 32,
                  color: Colors.blue.withValues(alpha: isDark ? 0.24 : 0.14),
                ),
              ),
            ),
            // 11. Lower Middle Center area
            Positioned(
              top: MediaQuery.of(context).size.height * 0.62,
              left: MediaQuery.of(context).size.width * 0.5 - 20,
              child: Transform.rotate(
                angle: -0.4,
                child: Icon(
                  Icons.auto_awesome_outlined,
                  size: 45,
                  color: context.dynamicPrimary.withValues(alpha: isDark ? 0.28 : 0.16),
                ),
              ),
            ),
            // 12. Lower Middle Right area
            Positioned(
              top: MediaQuery.of(context).size.height * 0.65,
              right: 30,
              child: Transform.rotate(
                angle: 0.3,
                child: Icon(
                  Icons.celebration_outlined,
                  size: 38,
                  color: Colors.purple.withValues(alpha: isDark ? 0.24 : 0.14),
                ),
              ),
            ),
            // 13. Lower Center-Left area
            Positioned(
              top: MediaQuery.of(context).size.height * 0.72,
              left: MediaQuery.of(context).size.width * 0.25,
              child: Transform.rotate(
                angle: 0.2,
                child: Icon(
                  Icons.military_tech_outlined,
                  size: 35,
                  color: Colors.orange.withValues(alpha: isDark ? 0.26 : 0.16),
                ),
              ),
            ),
            // 14. Lower Center-Right area
            Positioned(
              top: MediaQuery.of(context).size.height * 0.75,
              right: MediaQuery.of(context).size.width * 0.2,
              child: Transform.rotate(
                angle: -0.3,
                child: Icon(
                  Icons.card_giftcard_outlined,
                  size: 32,
                  color: Colors.pink.withValues(alpha: isDark ? 0.24 : 0.14),
                ),
              ),
            ),
            // 15. Bottom Left area
            Positioned(
              bottom: 180,
              left: 25,
              child: Transform.rotate(
                angle: -0.5,
                child: Icon(
                  Icons.sports_esports_outlined,
                  size: 42,
                  color: context.dynamicPrimary.withValues(alpha: isDark ? 0.24 : 0.14),
                ),
              ),
            ),
            // 16. Bottom Right area
            Positioned(
              bottom: 190,
              right: 40,
              child: Transform.rotate(
                angle: 0.4,
                child: Icon(
                  Icons.workspace_premium_outlined,
                  size: 36,
                  color: Colors.amber.withValues(alpha: isDark ? 0.28 : 0.16),
                ),
              ),
            ),
            // 17. Bottom Center area
            Positioned(
              bottom: 140,
              left: MediaQuery.of(context).size.width * 0.48,
              child: Transform.rotate(
                angle: 0.15,
                child: Icon(
                  Icons.local_fire_department_outlined,
                  size: 28,
                  color: Colors.redAccent.withValues(alpha: isDark ? 0.26 : 0.16),
                ),
              ),
            ),
            // 18. Lower Bottom Left area
            Positioned(
              bottom: 90,
              left: 50,
              child: Transform.rotate(
                angle: -0.2,
                child: Icon(
                  Icons.videogame_asset_outlined,
                  size: 34,
                  color: context.dynamicPrimary.withValues(alpha: isDark ? 0.24 : 0.14),
                ),
              ),
            ),
            // 19. Lower Bottom Right area
            Positioned(
              bottom: 100,
              right: 20,
              child: Transform.rotate(
                angle: 0.3,
                child: Icon(
                  Icons.star_rounded,
                  size: 40,
                  color: Colors.amber.withValues(alpha: isDark ? 0.28 : 0.16),
                ),
              ),
            ),
            // 20. Center Top-Left area
            Positioned(
              top: MediaQuery.of(context).size.height * 0.15,
              left: MediaQuery.of(context).size.width * 0.3,
              child: Transform.rotate(
                angle: -0.1,
                child: Icon(
                  Icons.gamepad_outlined,
                  size: 30,
                  color: AppColors.secondary.withValues(alpha: isDark ? 0.24 : 0.14),
                ),
              ),
            ),
            // 21. Center Bottom-Right area
            Positioned(
              bottom: MediaQuery.of(context).size.height * 0.15,
              right: MediaQuery.of(context).size.width * 0.35,
              child: Transform.rotate(
                angle: 0.2,
                child: Icon(
                  Icons.diamond_outlined,
                  size: 35,
                  color: Colors.cyan.withValues(alpha: isDark ? 0.24 : 0.14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

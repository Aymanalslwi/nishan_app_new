import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/streak_provider.dart';
import '../providers/theme_provider.dart';
import '../utils/app_theme.dart';
import '../screens/streak_details_screen.dart';

class StreakBadge extends StatefulWidget {
  const StreakBadge({super.key});

  @override
  State<StreakBadge> createState() => _StreakBadgeState();
}

class _StreakBadgeState extends State<StreakBadge> with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final streakProvider = Provider.of<StreakProvider>(context);
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    
    final int days = streakProvider.streakDays;
    final bool claimed = streakProvider.isClaimedToday;
    
    // Color logic
    Color flameColor;
    if (!claimed) {
      flameColor = Colors.grey; // Needs claiming!
    } else {
      if (days < 3) flameColor = Colors.blueAccent;
      else if (days < 7) flameColor = Colors.orangeAccent;
      else flameColor = AppColors.gold; // Very hot!
    }

    Widget content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: claimed ? flameColor.withOpacity(0.5) : (isDark ? Colors.white12 : Colors.black12),
          width: 1.5,
        ),
        boxShadow: claimed ? [
          BoxShadow(
            color: flameColor.withOpacity(0.3),
            blurRadius: 8,
            spreadRadius: 1,
          )
        ] : [],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.local_fire_department_rounded,
            color: flameColor,
            size: 20,
          ),
          const SizedBox(width: 4),
          Text(
            '$days',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
        ],
      ),
    );

    if (!claimed && days > 0) {
      // Pulse animation to draw attention
      content = ScaleTransition(
        scale: _scaleAnimation,
        child: content,
      );
    }

    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const StreakDetailsScreen()),
        );
      },
      child: content,
    );
  }
}

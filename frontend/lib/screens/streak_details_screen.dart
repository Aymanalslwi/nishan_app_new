import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/streak_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../utils/app_theme.dart';
import '../utils/notifications.dart';
import '../widgets/animated_points_overlay.dart';
import '../widgets/points_success_dialog.dart';
import '../l10n/app_translations.dart';
import '../utils/ad_helper.dart';

class StreakDetailsScreen extends StatefulWidget {
  const StreakDetailsScreen({super.key});

  @override
  State<StreakDetailsScreen> createState() => _StreakDetailsScreenState();
}

class _StreakDetailsScreenState extends State<StreakDetailsScreen>
    with TickerProviderStateMixin {
  bool _isClaiming = false;
  bool _isBuyingShield = false;
  late AnimationController _pulseController;
  late AnimationController _fireController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _fireController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _fireController.dispose();
    super.dispose();
  }

  Future<void> _watchAdAndClaim(BuildContext context) async {
    final streakProvider = Provider.of<StreakProvider>(context, listen: false);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    if (authProvider.isGuest) {
      AppNotifications.showInfo(context, context.tr('login_to_collect_streak'));
      return;
    }
    
    if (streakProvider.isClaimedToday) return;

    setState(() => _isClaiming = true);

    AdHelper.showRewardedAd(
      () async {
        // onRewardEarned
        await _claimStreak(context);
      },
      () {
        // onAdFailedOrClosed
        if (mounted) setState(() => _isClaiming = false);
      },
      onAdNotReady: () {
        if (mounted) {
          setState(() => _isClaiming = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.tr('ad_not_ready') ?? 'الإعلان غير جاهز حالياً، جرب مرة أخرى بعد قليل.')),
          );
        }
      },
      onVpnDetected: () {
        if (mounted) {
          setState(() => _isClaiming = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.tr('please_disable_vpn') ?? 'يرجى إيقاف الـ VPN لمشاهدة الإعلانات واستلام المكافآت.')),
          );
        }
      },
      onExcessiveFails: () {
        if (mounted) {
          setState(() => _isClaiming = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('يمكنك تجربة العروض والمهام للحصول على نقاط وتذاكر بدلاً من الإعلانات التي قد لا تتوفر دائماً.')),
          );
        }
      }
    );
  }

  Future<void> _claimStreak(BuildContext context) async {
    final streakProvider = Provider.of<StreakProvider>(context, listen: false);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    
    final token = authProvider.token;
    if (token == null) {
      setState(() => _isClaiming = false);
      return;
    }

    final days = streakProvider.streakDays;
    final claimed = streakProvider.isClaimedToday;
    final currentCycleDay = (days % 7) == 0 && claimed ? 7 : (days % 7);
    final isWeeklyBox = (currentCycleDay + 1 == 7) && !claimed; // If next claim is day 7

    final result = await ApiService.claimStreak(token, isWeeklyBox: isWeeklyBox);
    
    if (result['status'] == 'success') {
      int ticketsEarned = result['tickets_won'] ?? 1;
      
      // Update local streak days
      await streakProvider.incrementStreak();
      
      await authProvider.refreshProfile();

      setState(() => _isClaiming = false);

      if (mounted && ticketsEarned > 0) {
        // Animated points overlay not suitable for tickets, we can skip or show something else
        _showRewardDialog(context, ticketsEarned);
      }
    } else {
      setState(() => _isClaiming = false);
      if (mounted) {
        AppNotifications.showError(context, result['message'] ?? context.tr('error_occurred'));
      }
    }
  }

  void _showRewardDialog(BuildContext context, int tickets) {
    PointsSuccessDialog.show(
      context,
      title: context.tr('hero_cheer'),
      points: tickets,
      pointsLabel: tickets > 1 ? context.tr('tickets_plural') : context.tr('ticket_singular'),
      icon: Icons.confirmation_num_rounded,
      iconColor: Colors.redAccent,
    );
  }

  Future<void> _buyShield(BuildContext context) async {
    final streakProvider = Provider.of<StreakProvider>(context, listen: false);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final currentPoints = authProvider.user?.points ?? 0;
    final shieldCost = 100;

    setState(() => _isBuyingShield = true);

    final success = await streakProvider.buyShield(shieldCost, currentPoints);

    setState(() => _isBuyingShield = false);

    if (success) {
      final token = authProvider.token;
      if (token != null) {
        await ApiService.updateUser(token, pointsDelta: -shieldCost, description: context.tr('buy_shield_desc'), source: 'Purchase');
        await authProvider.refreshProfile();
      }
      AppNotifications.showSuccess(context, context.tr('shield_bought_success'));
    } else {
      AppNotifications.showError(context, context.tr('not_enough_points_or_has_shield'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final streakProvider = Provider.of<StreakProvider>(context);
    final isDark = Provider.of<ThemeProvider>(context).isDark;

    final days = streakProvider.streakDays;
    final claimed = streakProvider.isClaimedToday;
    final hasShield = streakProvider.hasShield;

    final currentCycleDay = (days % 7) == 0 && claimed ? 7 : (days % 7);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('daily_streak_title'),
            style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      extendBodyBehindAppBar: true,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDark
                ? [AppTheme.darkBackground, const Color(0xFF1A1A2E)]
                : [Colors.white, const Color(0xFFF0F4FF)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                // Top Flame Animation & Days
                AnimatedBuilder(
                  animation: _fireController,
                  builder: (context, child) {
                    return Transform.scale(
                      scale: 1.0 + (_fireController.value * 0.05),
                      child: Container(
                        padding: const EdgeInsets.all(32),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: context.dynamicPrimary.withOpacity(0.1),
                          boxShadow: [
                            BoxShadow(
                              color: context.dynamicPrimary.withOpacity(0.2 * _fireController.value),
                              blurRadius: 40,
                              spreadRadius: 10,
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.local_fire_department_rounded,
                              color: context.dynamicPrimary,
                              size: 80,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '$days',
                              style: TextStyle(
                                fontSize: 48,
                                fontWeight: FontWeight.w900,
                                color: isDark ? Colors.white : Colors.black87,
                                height: 1,
                              ),
                            ),
                            Text(
                              context.tr('days_label'),
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: context.dynamicPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 32),

                // Subtitle
                Text(
                  claimed
                      ? context.tr('streak_maintained_today')
                      : context.tr('keep_streak_alive'),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white70 : Colors.black87,
                  ),
                ),
                const SizedBox(height: 32),

                // Sleek Path Design
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                  decoration: BoxDecoration(
                    color: isDark ? AppTheme.darkSurface : Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: isDark ? Colors.black26 : Colors.black.withOpacity(0.05),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      )
                    ],
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            context.tr('treasure_path'),
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          Icon(Icons.military_tech_rounded, color: AppColors.gold),
                        ],
                      ),
                      const SizedBox(height: 24),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        child: Row(
                          children: List.generate(7, (index) {
                            final dayNum = index + 1;
                            final isCompleted = dayNum <= currentCycleDay;
                            final isToday = dayNum == currentCycleDay + (claimed ? 0 : 1);
                            
                            // Color mapping
                            final nodeColor = isCompleted
                                ? context.dynamicPrimary
                                : (isDark ? const Color(0xFF2A2A3E) : Colors.grey.shade200);

                            return Row(
                              children: [
                                // Line connecting nodes (skip for first)
                                if (index > 0)
                                  Container(
                                    width: 30,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: isCompleted
                                          ? context.dynamicPrimary
                                          : (isDark ? const Color(0xFF2A2A3E) : Colors.grey.shade200),
                                      boxShadow: isCompleted
                                          ? [
                                              BoxShadow(
                                                  color: context.dynamicPrimary.withOpacity(0.5),
                                                  blurRadius: 6)
                                            ]
                                          : null,
                                    ),
                                  ),
                                
                                // Node
                                Column(
                                  children: [
                                    AnimatedContainer(
                                      duration: const Duration(milliseconds: 400),
                                      width: isToday ? 56 : 48,
                                      height: isToday ? 56 : 48,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: nodeColor,
                                        border: isToday
                                            ? Border.all(
                                                color: AppColors.accent, width: 3)
                                            : null,
                                        boxShadow: isCompleted
                                            ? [
                                                BoxShadow(
                                                  color: context.dynamicPrimary.withOpacity(0.4),
                                                  blurRadius: 10,
                                                  spreadRadius: 2,
                                                )
                                              ]
                                            : null,
                                      ),
                                      child: Center(
                                        child: dayNum == 7
                                            ? Icon(Icons.card_giftcard_rounded,
                                                color: isCompleted
                                                    ? Colors.white
                                                    : Colors.grey,
                                                size: isToday ? 28 : 24)
                                            : Icon(
                                                isCompleted
                                                    ? Icons.check_rounded
                                                    : Icons.lock_outline_rounded,
                                                color: isCompleted
                                                    ? Colors.white
                                                    : Colors.grey,
                                                size: isToday ? 28 : 24,
                                              ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      context.tr('day_number').replaceAll('{day}', dayNum.toString()),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                                        color: isToday
                                            ? AppColors.accent
                                            : Colors.grey,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            );
                          }),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // Main Action Button (Watch Ad to Claim)
                AnimatedBuilder(
                  animation: _pulseController,
                  builder: (context, child) {
                    final scale = claimed ? 1.0 : 1.0 + (_pulseController.value * 0.03);
                    return Transform.scale(
                      scale: scale,
                      child: Container(
                        width: double.infinity,
                        height: 64,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: !claimed
                              ? [
                                  BoxShadow(
                                    color: context.dynamicPrimary.withOpacity(0.4),
                                    blurRadius: 20,
                                    offset: const Offset(0, 8),
                                  )
                                ]
                              : null,
                        ),
                        child: ElevatedButton(
                          onPressed: claimed || _isClaiming
                              ? null
                              : () => _watchAdAndClaim(context),
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                claimed ? Colors.grey.shade600 : context.dynamicPrimary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            elevation: 0,
                          ),
                          child: _isClaiming
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                      color: Colors.white, strokeWidth: 2),
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (!claimed) ...[
                                      const Icon(Icons.play_circle_outline_rounded,
                                          color: Colors.white, size: 28),
                                      const SizedBox(width: 8),
                                    ],
                                    Text(
                                      claimed
                                          ? context.tr('come_back_tomorrow')
                                          : context.tr('watch_ad_collect_energy'),
                                      style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 24),

                // Shield Section
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: hasShield
                        ? AppColors.secondary.withOpacity(0.15)
                        : (isDark ? AppTheme.darkSurface : Colors.white),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: hasShield
                          ? AppColors.secondary.withOpacity(0.5)
                          : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: hasShield
                              ? AppColors.secondary.withOpacity(0.2)
                              : Colors.grey.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.shield_rounded,
                          color: hasShield ? AppColors.secondary : Colors.grey,
                          size: 32,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr('streak_shield_title'),
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: hasShield
                                    ? AppColors.secondary
                                    : (isDark ? Colors.white : Colors.black87),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              hasShield
                                  ? context.tr('protected_from_forgetting')
                                  : context.tr('protects_if_forgotten'),
                              style: TextStyle(
                                fontSize: 14,
                                color:
                                    isDark ? Colors.white70 : Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!hasShield)
                        _isBuyingShield
                            ? const CircularProgressIndicator()
                            : ElevatedButton(
                                onPressed: () => _buyShield(context),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.secondary,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 8),
                                ),
                                child: Text(context.tr('buy_action'),
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white)),
                              ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

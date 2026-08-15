import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';
import '../utils/constants.dart';
import '../utils/app_theme.dart';
import '../utils/notifications.dart';
import '../widgets/rewards/lucky_wheel_dialog.dart';
import '../widgets/rewards/scratch_card_dialog.dart';
import '../widgets/rewards/head_soccer_dialog.dart';
import '../widgets/rewards/tic_tac_toe_dialog.dart';
import '../widgets/points_success_dialog.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../l10n/app_translations.dart';
import '../utils/ad_helper.dart';
import '../utils/offerwall_helper.dart';

class RewardsScreen extends StatefulWidget {
  const RewardsScreen({super.key});

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen>
    with TickerProviderStateMixin {
  bool _isLoading = true;
  bool _isWatchingAd = false;
  String _overlayText = '';
  int _tickets = 0;
  int _dailyTicketsEarned = 0;
  final int _maxDailyTickets = 20;

  @override
  void initState() {
    super.initState();
    _fetchTicketsStatus();
    OfferwallHelper.init();
  }

  Future<void> _fetchTicketsStatus() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    
    if (authProvider.isGuest) {
      if (mounted) setState(() {
        _tickets = 0;
        _dailyTicketsEarned = 0;
        _isLoading = false;
      });
      return;
    }

    final token = authProvider.token;
    if (token != null) {
      final res = await ApiService.ticketsStatus(token);
      if (res['status'] == 'success') {
        if (mounted) setState(() {
          _tickets = res['tickets'] ?? 0;
          _dailyTicketsEarned = res['daily_tickets_earned'] ?? 0;
        });
      }
    }
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _claimTicket() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (authProvider.isGuest) {
      _showSnack(context.tr('login_to_get_tickets'), color: Colors.orange);
      return;
    }

    if (_dailyTicketsEarned >= _maxDailyTickets) {
      _showSnack(context.tr('max_daily_ads_reached'), color: Colors.orange);
      return;
    }

    setState(() {
      _overlayText = context.tr('please_wait') ?? 'يرجى الانتظار...';
      _isWatchingAd = true;
    });
    
    AdHelper.showRewardedAd(
      () async { // onRewardEarned
        if (mounted) setState(() => _overlayText = context.tr('processing_reward') ?? 'جاري إضافة المكافأة...');
        final token = authProvider.token;
        if (token != null) {
          final res = await ApiService.claimTicket(token);
          if (mounted) {
            if (res['status'] == 'success') {
              setState(() {
                _tickets = res['tickets'] ?? _tickets;
                _dailyTicketsEarned = res['daily_tickets_earned'] ?? _dailyTicketsEarned;
              });
              await authProvider.refreshProfile();
              _showSnack(context.tr('ticket_added_successfully') ?? 'تم إضافة التذكرة والنقطة بنجاح!', color: Colors.green);
            } else {
              _showSnack(res['message'] ?? context.tr('general_error'), color: Colors.red);
            }
          }
        }
      },
      () { // onAdFailedOrClosed
        if (mounted) setState(() => _isWatchingAd = false);
      },
      onAdNotReady: () {
        if (mounted) {
          setState(() => _isWatchingAd = false);
          _showSnack(context.tr('ad_not_ready') ?? 'الإعلان غير جاهز حالياً، الرجاء المحاولة بعد قليل.', color: Colors.orange);
        }
      },
      onVpnDetected: () {
        if (mounted) {
          setState(() => _isWatchingAd = false);
          _showSnack(context.tr('please_disable_vpn') ?? 'يرجى إيقاف الـ VPN لمشاهدة الإعلانات.', color: Colors.red);
        }
      }
    );
  }

  void _showSnack(String msg, {Color? color}) {
    if (!mounted) return;
    if (color == Colors.red || color == Colors.redAccent) {
      AppNotifications.showError(context, msg);
    } else if (color == Colors.green || color == Colors.amberAccent) {
      AppNotifications.showSuccess(context, msg);
    } else {
      AppNotifications.showInfo(context, msg);
    }
  }

  void _openGame(Widget dialog) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (authProvider.isGuest) {
      _showSnack(context.tr('login_required_to_play'), color: Colors.orange);
      return;
    }

    if (_tickets < 1) {
      _showSnack(context.tr('not_enough_tickets_watch_ad'), color: Colors.orange);
      return;
    }

    showDialog(context: context, builder: (_) => dialog).then((_) {
      // Always refresh tickets and points when closing the dialog to ensure sync
      _fetchTicketsStatus();
      Provider.of<AuthProvider>(context, listen: false).refreshProfile();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    
    return Stack(
      children: [
        Scaffold(
          backgroundColor: Colors.transparent,
          body: _isLoading 
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _fetchTicketsStatus,
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  physics: const BouncingScrollPhysics(),
                  children: [
                    _buildTicketHeader(isDark),
                    const SizedBox(height: 24),
                    _buildCompetitionCard(isDark),
                    const SizedBox(height: 32),
                    Text(
                      context.tr('ticket_games'),
                      style: TextStyle(
                        color: isDark ? Colors.white : AppColors.darkSurface,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildGameCard(
                      title: context.tr('lucky_wheel_title'),
                      desc: context.tr('lucky_wheel_desc'),
                      svgAsset: 'assets/images/lucky_wheel.svg',
                      color: Colors.purple,
                      onTap: () => _openGame(const LuckyWheelDialog()),
                      isDark: isDark,
                    ),
                    const SizedBox(height: 16),
                    _buildGameCard(
                      title: context.tr('scratch_card_title'),
                      desc: context.tr('scratch_card_desc'),
                      svgAsset: 'assets/images/scratch_card.svg',
                      color: Colors.blue,
                      onTap: () => _openGame(const ScratchCardDialog()),
                      isDark: isDark,
                    ),
                    const SizedBox(height: 16),
                    _buildGameCard(
                      title: context.tr('tic_tac_toe_title'),
                      desc: context.tr('tic_tac_toe_desc_short'),
                      svgAsset: 'assets/images/tic_tac_toe.svg',
                      color: Colors.amber,
                      onTap: () => _openGame(const TicTacToeDialog()),
                      isDark: isDark,
                    ),
                    const SizedBox(height: 16),
                    _buildGameCard(
                      title: context.tr('head_soccer_title'),
                      desc: context.tr('head_soccer_desc_short'),
                      svgAsset: 'assets/images/head_soccer.svg',
                      color: Colors.green,
                      onTap: () => _openGame(const HeadSoccerDialog()),
                      isDark: isDark,
                    ),
                    const SizedBox(height: 40),
                    
                    // ── Offerwalls Section (Design Preview) ─────────────────────
                    Row(
                      children: [
                        Icon(Icons.local_fire_department_rounded, color: Colors.orange, size: 24),
                        const SizedBox(width: 8),
                        Text(
                          Localizations.localeOf(context).languageCode == 'ar' ? 'عروض واستبيانات (قريباً)' : 'Offers & Surveys (Soon)',
                          style: TextStyle(
                            color: isDark ? Colors.white : AppColors.darkSurface,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _buildOfferwallCard(
                      title: Localizations.localeOf(context).languageCode == 'ar' ? 'استبيانات سريعة (BitLabs)' : 'Quick Surveys (BitLabs)',
                      desc: Localizations.localeOf(context).languageCode == 'ar' ? 'أجب على أسئلة بسيطة واربح آلاف التذاكر' : 'Answer simple questions and earn thousands of tickets',
                      icon: Icons.assignment_rounded,
                      color: const Color(0xFFFF9800),
                      onTap: () => OfferwallHelper.showBitLabs(context),
                      isDark: isDark,
                    ),
                    const SizedBox(height: 12),
                    _buildOfferwallCard(
                      title: Localizations.localeOf(context).languageCode == 'ar' ? 'عروض وتطبيقات (TimeWall)' : 'Offers & Apps (TimeWall)',
                      desc: Localizations.localeOf(context).languageCode == 'ar' ? 'حمل الألعاب والعب واربح آلاف التذاكر' : 'Download games and earn thousands of tickets',
                      icon: Icons.videogame_asset_rounded,
                      color: const Color(0xFFE91E63),
                      onTap: () => OfferwallHelper.showOfferwall(context),
                      isDark: isDark,
                    ),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
        ),
        if (_isWatchingAd)
          Container(
            color: Colors.black87,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.local_activity_rounded, color: isDark ? AppColors.primary : AppColors.royalBlue, size: 14),
                      const SizedBox(width: 4),
                      Text(
                        _overlayText.isNotEmpty ? _overlayText : context.tr('showing_ad'),
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 16),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCompetitionCard(bool isDark) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    
    return GestureDetector(
      onTap: () {
        _showSnack(
          isAr ? 'ترقبوا الإعلان عن المسابقات قريباً بمكافآت وجوائز ضخمة!' : 'Stay tuned! Grand competitions are coming soon with huge rewards!',
          color: Colors.orange,
        );
      },
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [
              Color(0xFF3B1F50), // Deep purple
              Color(0xFF1A0B2E), // Very dark purple/black
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: const Color(0xFFFFD700).withValues(alpha: 0.3), // Gold border
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFFD700).withValues(alpha: 0.1), // Gold glow
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFFFD700).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.emoji_events_rounded, // Trophy icon
                color: Color(0xFFFFD700), // Gold color
                size: 32,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        isAr ? 'مسابقات نيشان' : 'Nishan Competitions',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFD700).withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0xFFFFD700).withValues(alpha: 0.4),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          isAr ? 'قريباً' : 'Soon',
                          style: const TextStyle(
                            color: Color(0xFFFFD700),
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isAr 
                      ? 'ترقبوا جوائز كبرى وفعاليات حماسية ضخمة للجميع!' 
                      : 'Stay tuned for grand prizes and exciting events for everyone!',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                      fontSize: 12,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              color: Color(0xFFFFD700),
              size: 16,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTicketHeader(bool isDark) {
    // High-contrast colors depending on theme background:
    // Gold background in dark mode -> Deep Navy text
    // Blue background in light mode -> White text
    final textColor = Colors.white;
    final secondaryTextColor = Colors.white.withValues(alpha: 0.8);
    final progressBgColor = Colors.white.withValues(alpha: 0.2);
    final progressValueColor = Colors.white;
    
    final buttonBgColor = isDark ? const Color(0xFF031633) : Colors.white;
    final buttonTextColor = isDark ? Colors.white : AppColors.royalBlue;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: context.dynamicPrimaryGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: (isDark ? AppColors.primary : AppColors.royalBlue).withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('tickets_balance'),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '$_tickets',
                        style: TextStyle(
                          color: textColor,
                          fontSize: 48,
                          fontWeight: FontWeight.bold,
                          height: 1,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        context.tr('ticket_emoji'),
                        style: TextStyle(
                          color: textColor,
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: textColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.local_activity_rounded,
                  color: textColor,
                  size: 40,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('ads_watched_today').replaceAll('{earned}', _dailyTicketsEarned.toString()).replaceAll('{max}', _maxDailyTickets.toString()),
                      style: TextStyle(
                        color: secondaryTextColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: _maxDailyTickets > 0 ? _dailyTicketsEarned / _maxDailyTickets : 0,
                        backgroundColor: progressBgColor,
                        valueColor: AlwaysStoppedAnimation<Color>(progressValueColor),
                        minHeight: 6,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton.icon(
              onPressed: _dailyTicketsEarned >= _maxDailyTickets ? null : _claimTicket,
              icon: Icon(Icons.play_circle_fill_rounded, color: buttonTextColor),
              label: Text(
                context.tr('get_ticket_watch_ad'),
                style: TextStyle(
                  color: buttonTextColor,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: buttonBgColor,
                foregroundColor: buttonTextColor,
                disabledBackgroundColor: buttonBgColor.withValues(alpha: 0.5),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGameCard({
    required String title,
    required String desc,
    IconData? icon,
    String? svgAsset,
    required Color color,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkElevated : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
          ),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.1),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: svgAsset != null
                  ? SvgPicture.asset(svgAsset, width: 32, height: 32)
                  : Icon(icon, color: color, size: 32),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: isDark ? Colors.white : AppColors.darkSurface,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    desc,
                    style: TextStyle(
                      color: isDark ? Colors.white60 : Colors.black54,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: (isDark ? AppColors.primary : AppColors.royalBlue).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '1',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: isDark ? AppColors.primary : AppColors.royalBlue,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.local_activity_rounded, color: isDark ? AppColors.primary : AppColors.royalBlue, size: 14),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Offerwall Card Design ────────────────────────────────────────────────
  Widget _buildOfferwallCard({
    required String title,
    required String desc,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    final bgColor = isDark ? AppColors.darkSurface : Colors.white;
    final borderColor = isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.05);
    final titleColor = isDark ? Colors.white : AppColors.darkSurface;
    final descColor = isDark ? Colors.white70 : AppColors.lightTextMuted;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.1),
              blurRadius: 15,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: titleColor,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    desc,
                    style: TextStyle(
                      color: descColor,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right_rounded, color: color, size: 24),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';
import '../utils/ad_helper.dart';
import '../utils/app_theme.dart';
import '../utils/constants.dart';
import '../utils/notifications.dart';
import 'purchase_balance_screen.dart';
import 'streak_details_screen.dart';
import 'web_game_screen.dart';

class RewardsScreen extends StatefulWidget {
  const RewardsScreen({super.key});

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> {
  bool _isLoading = true;
  int _dailyClaims = 0;
  int _maxDailyClaims = 18;
  int _comboProgress = 0;
  bool _isNextCombo = false;
  int _pointsPerUsd = AppConstants.pointsToConvert;
  bool _adsSupportedCountry = true;
  List<Map<String, dynamic>> _games = _defaultGames;

  static const List<Map<String, dynamic>> _defaultGames = [
    {
      'key': '2048_rush',
      'title_ar': 'تحدي 2048',
      'title_en': '2048 Rush',
      'desc_ar': 'ادمج الأرقام المتشابهة بذكاء وافتح صندوق نقاطك',
      'desc_en': 'Merge matching tiles and unlock your mystery box',
      'asset': 'assets/games/game_2048.html',
      'min_seconds': 15,
      'min_score': 48,
      'accent': '#F59E0B',
    },
    {
      'key': 'brick_breaker',
      'title_ar': 'كاسر الطوب',
      'title_en': 'Brick Breaker',
      'desc_ar': 'حطّم الكتل بالكرة لإكمال المرحلة وفتح الصندوق',
      'desc_en': 'Smash colorful blocks and unlock your reward box',
      'asset': 'assets/games/game_brick_breaker.html',
      'min_seconds': 15,
      'min_score': 20,
      'accent': '#3B82F6',
    },
    {
      'key': 'turbo_dodge',
      'title_ar': 'سباق التفادي',
      'title_en': 'Turbo Dodge',
      'desc_ar': 'تجاوز الحواجز بسرعة واجمع النجوم حتى خط النهاية',
      'desc_en': 'Switch lanes fast, grab stars, and dodge barriers',
      'asset': 'assets/games/game_turbo_dodge.html',
      'min_seconds': 15,
      'min_score': 15,
      'accent': '#10B981',
    },
    {
      'key': 'memory_flip',
      'title_ar': 'تطابق الذاكرة',
      'title_en': 'Memory Flip',
      'desc_ar': 'طابق البطاقات المتشابهة بأسرع وقت قبل نفاد المهلة',
      'desc_en': 'Match all 8 pairs before the timer runs out',
      'asset': 'assets/games/game_memory_flip.html',
      'min_seconds': 12,
      'min_score': 1,
      'accent': '#8B5CF6',
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadRewardsStatus();
  }

  Future<void> _loadRewardsStatus() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final blockedLocally = await AdHelper.isCountryBlockedForAds();

    if (auth.isGuest || auth.token == null) {
      if (mounted) {
        setState(() {
          _adsSupportedCountry = !blockedLocally;
          _isLoading = false;
        });
      }
      return;
    }

    final res = await ApiService.getRewardsHubStatus(auth.token!);
    if (mounted) {
      if (res['status'] == 'success') {
        final rawGames = res['games'];
        setState(() {
          _dailyClaims = (res['daily_claims'] ?? 0) as int;
          _maxDailyClaims = (res['max_daily_claims'] ?? 18) as int;
          _comboProgress = (res['combo_progress'] ?? 0) as int;
          _isNextCombo = res['is_next_combo'] == true;
          _pointsPerUsd = (res['points_per_usd'] ?? AppConstants.pointsToConvert) as int;
          _adsSupportedCountry = (res['ads_supported_country'] ?? true) == true && !blockedLocally;
          if (rawGames is List && rawGames.isNotEmpty) {
            _games = rawGames.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          }
        });
      } else {
        setState(() => _adsSupportedCountry = !blockedLocally);
      }
      setState(() => _isLoading = false);
    }
  }

  IconData _iconForGame(String key) {
    switch (key) {
      case '2048_rush':
        return Icons.grid_4x4_rounded;
      case 'brick_breaker':
        return Icons.view_module_rounded;
      case 'turbo_dodge':
        return Icons.directions_car_filled_rounded;
      case 'memory_flip':
        return Icons.psychology_rounded;
      default:
        return Icons.sports_esports_rounded;
    }
  }

  Color _parseColor(String? hex) {
    if (hex == null || !hex.startsWith('#') || hex.length != 7) {
      return AppColors.royalBlue;
    }
    return Color(int.parse('FF${hex.substring(1)}', radix: 16));
  }

  Future<void> _openGame(Map<String, dynamic> game) async {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final title = (isAr ? game['title_ar'] : game['title_en'])?.toString() ?? 'Nishan Game';
    final key = game['key']?.toString() ?? '2048_rush';
    final asset = game['asset']?.toString() ?? 'assets/games/game_2048.html';
    final minSeconds = (game['min_seconds'] is num) ? (game['min_seconds'] as num).toInt() : 15;
    final minScore = (game['min_score'] is num) ? (game['min_score'] as num).toInt() : 10;
    final accent = _parseColor(game['accent']?.toString());
    final remaining = (_maxDailyClaims - _dailyClaims).clamp(0, _maxDailyClaims);

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => WebGameScreen(
          gameKey: key,
          title: title,
          assetPath: asset,
          minSeconds: minSeconds,
          minScore: minScore,
          accentColor: accent,
          adsSupportedCountry: _adsSupportedCountry,
          initialRemainingClaims: remaining,
          initialComboProgress: _comboProgress,
          initialIsNextCombo: _isNextCombo,
        ),
      ),
    );

    if (mounted) {
      await Provider.of<AuthProvider>(context, listen: false).refreshProfile();
      await _loadRewardsStatus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final auth = Provider.of<AuthProvider>(context);
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final remaining = (_maxDailyClaims - _dailyClaims).clamp(0, _maxDailyClaims);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () async {
                await auth.refreshProfile();
                await _loadRewardsStatus();
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                physics: const BouncingScrollPhysics(),
                children: [
                  _buildVaultHeader(isDark, isAr, auth.user?.points ?? 0, remaining),
                  const SizedBox(height: 16),
                  if (!_adsSupportedCountry) ...[
                    _buildFunModeBanner(isDark, isAr),
                    const SizedBox(height: 16),
                  ],
                  _buildQuickActionsRow(isDark, isAr),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isAr ? 'ألعاب نيشان المباشرة' : 'Nishan Instant Games',
                        style: TextStyle(
                          color: isDark ? Colors.white : AppColors.darkSurface,
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.green.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          isAr ? 'لعب مجاني • بلا تذاكر' : 'Free Play • No Tickets',
                          style: const TextStyle(
                            color: Colors.green,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ..._games.map((g) => Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: _buildGameCard(g, isDark, isAr),
                      )),
                ],
              ),
            ),
    );
  }

  Widget _buildVaultHeader(bool isDark, bool isAr, int totalPoints, int remaining) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: context.dynamicPrimaryGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: (isDark ? AppColors.primary : AppColors.royalBlue).withValues(alpha: 0.28),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isAr ? 'خزنة المكافآت' : 'Rewards Vault',
                    style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$totalPoints ${isAr ? 'نقطة' : 'pts'}',
                    style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    Text(
                      '$remaining / $_maxDailyClaims',
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900),
                    ),
                    Text(
                      isAr ? 'صندوق متبقٍ اليوم' : 'Boxes left today',
                      style: const TextStyle(color: Colors.white70, fontSize: 10),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _isNextCombo
                    ? (isAr ? '🌟 الصندوق القادم: صندوق الكومبو الذهبي!' : '🌟 Next: Golden Combo Box!')
                    : (isAr
                        ? 'تقدم صندوق الكومبو الذهبي ($_comboProgress / 5)'
                        : 'Golden Combo Progress ($_comboProgress / 5)'),
                style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.bold),
              ),
              Text(
                isAr ? '$_pointsPerUsd نقطة = 1\$' : '$_pointsPerUsd pts = \$1',
                style: const TextStyle(color: Color(0xFFFFD700), fontSize: 11.5, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (_isNextCombo ? 4 : _comboProgress) / 5.0,
              minHeight: 7,
              backgroundColor: Colors.white.withValues(alpha: 0.2),
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFFFD700)),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            isAr
                ? 'العب أي لعبة مجاناً، وعند الفوز افتح الصندوق الغامض (1–5 نقاط) بمشاهدة إعلان قصير.'
                : 'Play any game free — win a round and watch a short ad to open your 1–5 pt mystery box.',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 11.5, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _buildFunModeBanner(bool isDark, bool isAr) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkElevated : Colors.orange.shade50,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.orange.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, color: Colors.orange, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAr ? 'وضع اللعب الترفيهي مفعّل بمنطقتك' : 'Fun Play Mode Active in Your Region',
                  style: TextStyle(
                    color: isDark ? Colors.white : Colors.black87,
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  isAr
                      ? 'بسبب قيود شبكة الإعلانات في بلدك، يمكنك اللعب للترفيه مجاناً وكسب النقاط عبر المتجر والباقات.'
                      : 'Ad rewards are unavailable in your region. Enjoy free games and earn points via store packs.',
                  style: TextStyle(color: isDark ? Colors.white70 : Colors.black54, fontSize: 11.5),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PurchaseBalanceScreen()));
            },
            child: Text(isAr ? 'النقاط' : 'Points'),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionsRow(bool isDark, bool isAr) {
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: () {
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StreakDetailsScreen())).then((_) {
                _loadRewardsStatus();
              });
            },
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkElevated : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.local_fire_department_rounded, color: Colors.orange, size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr ? 'الاستريك اليومي' : 'Daily Streak',
                          style: TextStyle(
                            color: isDark ? Colors.white : Colors.black87,
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                          ),
                        ),
                        Text(
                          isAr ? 'نقاط يومية متصاعدة' : 'Daily bonus points',
                          style: TextStyle(color: isDark ? Colors.white60 : Colors.black54, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: InkWell(
            onTap: () {
              AppNotifications.showInfo(
                context,
                isAr ? 'ترقبوا بطولات نيشان بجوائز كبرى قريباً!' : 'Nishan tournaments with grand prizes are coming soon!',
              );
            },
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkElevated : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFFFD700).withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.emoji_events_rounded, color: Color(0xFFFFD700), size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr ? 'مسابقات نيشان' : 'Tournaments',
                          style: TextStyle(
                            color: isDark ? Colors.white : Colors.black87,
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                          ),
                        ),
                        Text(
                          isAr ? 'قريباً جوائز كبرى' : 'Grand prizes soon',
                          style: TextStyle(color: isDark ? Colors.white60 : Colors.black54, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGameCard(Map<String, dynamic> game, bool isDark, bool isAr) {
    final key = game['key']?.toString() ?? '2048_rush';
    final color = _parseColor(game['accent']?.toString());
    final title = (isAr ? game['title_ar'] : game['title_en'])?.toString() ?? key;
    final desc = (isAr ? game['desc_ar'] : game['desc_en'])?.toString() ?? '';

    return InkWell(
      onTap: () => _openGame(game),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkElevated : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.25)),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.08),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(_iconForGame(key), color: color, size: 30),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: isDark ? Colors.white : AppColors.darkSurface,
                      fontSize: 16.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    desc,
                    style: TextStyle(
                      color: isDark ? Colors.white60 : Colors.black54,
                      fontSize: 12.5,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                isAr ? 'العب الآن' : 'Play',
                style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

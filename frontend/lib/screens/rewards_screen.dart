import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';
import '../utils/ad_helper.dart';
import '../utils/app_theme.dart';
import '../widgets/rewards/game_emblems.dart';
import 'leaderboard_screen.dart';
import 'web_game_screen.dart';

class RewardsScreen extends StatefulWidget {
  const RewardsScreen({super.key});

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _isLoading = true;
  int _dailyClaims = 0;
  int _maxDailyClaims = 20;
  int _myWeekScore = 0;
  int? _myWeekRank;
  int _weekSecondsLeft = 0;
  List<int> _weekPrizes = const [2000, 1000, 500];
  bool _adsSupportedCountry = true;
  String _selectedCategory = 'all';
  String _searchQuery = '';
  List<Map<String, dynamic>> _games = _defaultGames;

  static const List<Map<String, dynamic>> _defaultGames = [
    {
      'key': 'chess_blitz', 'category': 'classic',
      'title_ar': 'الشطرنج السريع', 'title_en': 'Blitz Chess',
      'goal_ar': 'تفوّق بالقطع (60-90ث)', 'goal_en': 'Rapid chess (60-90s)',
      'asset': 'assets/games/game_chess_blitz.html', 'min_seconds': 15, 'min_score': 5, 'lb_points': 25, 'accent': '#10B981',
    },
    {
      'key': '2048_rush', 'category': 'puzzle',
      'title_ar': 'تحدي 2048', 'title_en': '2048 Rush',
      'goal_ar': 'صل لـ 64/128 بالحركات', 'goal_en': 'Reach 64/128 inside moves',
      'asset': 'assets/games/game_2048.html', 'min_seconds': 15, 'min_score': 40, 'lb_points': 24, 'accent': '#F59E0B',
    },
    {
      'key': 'block_tetris', 'category': 'puzzle',
      'title_ar': 'مكعبات نيشان', 'title_en': 'Block Drop',
      'goal_ar': 'أكمل 3 / 4 / 5 صفوف', 'goal_en': 'Clear 3 / 4 / 5 rows',
      'asset': 'assets/games/game_block_tetris.html', 'min_seconds': 15, 'min_score': 3, 'lb_points': 22, 'accent': '#6366F1',
    },
    {
      'key': 'mines_safe', 'category': 'puzzle',
      'title_ar': 'كاسح الألغام', 'title_en': 'Safe Mines',
      'goal_ar': 'اكشف 16-24 مربعاً آمناً', 'goal_en': 'Reveal 16-24 safe tiles',
      'asset': 'assets/games/game_mines_safe.html', 'min_seconds': 15, 'min_score': 30, 'lb_points': 22, 'accent': '#64748B',
    },
    {
      'key': 'billiards_pro', 'category': 'classic',
      'title_ar': 'بلياردو نيشان', 'title_en': 'Pro Billiards',
      'goal_ar': 'أدخل 4-6 كرات بالضربات', 'goal_en': 'Pocket 4-6 balls',
      'asset': 'assets/games/game_billiards_pro.html', 'min_seconds': 12, 'min_score': 4, 'lb_points': 20, 'accent': '#059669',
    },
    {
      'key': 'carrom_king', 'category': 'classic',
      'title_ar': 'كيرم نيشان', 'title_en': 'Royal Carrom',
      'goal_ar': 'حقق النقاط المستهدفة', 'goal_en': 'Hit carrom target score',
      'asset': 'assets/games/game_carrom_king.html', 'min_seconds': 12, 'min_score': 15, 'lb_points': 20, 'accent': '#EA580C',
    },
    {
      'key': 'simon_echo', 'category': 'puzzle',
      'title_ar': 'صدى الأضواء', 'title_en': 'Signal Echo',
      'goal_ar': 'أكمل 4 / 5 / 6 تسلسلات', 'goal_en': 'Clear 4 / 5 / 6 patterns',
      'asset': 'assets/games/game_simon_echo.html', 'min_seconds': 15, 'min_score': 30, 'lb_points': 19, 'accent': '#A855F7',
    },
    {
      'key': 'air_pong', 'category': 'classic',
      'title_ar': 'تنس النيون', 'title_en': 'Neon Pong',
      'goal_ar': 'سجّل 4 / 5 / 6 أهداف', 'goal_en': 'Score 4 / 5 / 6 goals',
      'asset': 'assets/games/game_air_pong.html', 'min_seconds': 15, 'min_score': 20, 'lb_points': 18, 'accent': '#2563EB',
    },
    {
      'key': 'archery_pro', 'category': 'reflex',
      'title_ar': 'رماية السهام', 'title_en': 'Bullseye Archery',
      'goal_ar': 'احصد 45-75 نقطة بالأسهم', 'goal_en': 'Score 45-75 with arrows',
      'asset': 'assets/games/game_archery_pro.html', 'min_seconds': 12, 'min_score': 35, 'lb_points': 18, 'accent': '#E11D48',
    },
    {
      'key': 'brick_breaker', 'category': 'arcade',
      'title_ar': 'كاسر الطوب', 'title_en': 'Brick Breaker',
      'goal_ar': 'حطّم 16-24 طوبة بقلبين', 'goal_en': 'Break 16-24 bricks',
      'asset': 'assets/games/game_brick_breaker.html', 'min_seconds': 15, 'min_score': 20, 'lb_points': 18, 'accent': '#3B82F6',
    },
    {
      'key': 'space_blaster', 'category': 'arcade',
      'title_ar': 'مدافع الفضاء', 'title_en': 'Space Blaster',
      'goal_ar': 'دمّر 14-22 نيزكاً', 'goal_en': 'Destroy 14-22 meteors',
      'asset': 'assets/games/game_space_blaster.html', 'min_seconds': 15, 'min_score': 40, 'lb_points': 18, 'accent': '#38BDF8',
    },
    {
      'key': 'turbo_dodge', 'category': 'arcade',
      'title_ar': 'سباق التفادي', 'title_en': 'Turbo Dodge',
      'goal_ar': 'صمود + جمع النجوم', 'goal_en': 'Survive + collect stars',
      'asset': 'assets/games/game_turbo_dodge.html', 'min_seconds': 18, 'min_score': 12, 'lb_points': 17, 'accent': '#10B981',
    },
    {
      'key': 'tap_jump_runner', 'category': 'arcade',
      'title_ar': 'العدّاء القافز', 'title_en': 'Dash Runner',
      'goal_ar': 'صمود + جمع عملات', 'goal_en': 'Survive + collect coins',
      'asset': 'assets/games/game_dash_runner.html', 'min_seconds': 18, 'min_score': 30, 'lb_points': 17, 'accent': '#D946EF',
    },
    {
      'key': 'flappy_hop', 'category': 'reflex',
      'title_ar': 'القفز الطائر', 'title_en': 'Flappy Hop',
      'goal_ar': 'اعبر 4 / 8 / 12 عموداً', 'goal_en': 'Pass 4 / 8 / 12 gates',
      'asset': 'assets/games/game_flappy_hop.html', 'min_seconds': 10, 'min_score': 4, 'lb_points': 16, 'accent': '#0EA5E9',
    },
    {
      'key': 'bubble_pop', 'category': 'puzzle',
      'title_ar': 'فقاعات الألوان', 'title_en': 'Bubble Pop',
      'goal_ar': 'حقق الهدف ضمن النقرات', 'goal_en': 'Score inside tap limit',
      'asset': 'assets/games/game_bubble_pop.html', 'min_seconds': 12, 'min_score': 40, 'lb_points': 16, 'accent': '#06B6D4',
    },
    {
      'key': 'neon_snake', 'category': 'classic',
      'title_ar': 'ثعبان النيون', 'title_en': 'Neon Snake',
      'goal_ar': 'التهم 9-15 كرة مضيئة', 'goal_en': 'Eat 9-15 glowing orbs',
      'asset': 'assets/games/game_neon_snake.html', 'min_seconds': 12, 'min_score': 30, 'lb_points': 16, 'accent': '#22C55E',
    },
    {
      'key': 'math_blitz', 'category': 'puzzle',
      'title_ar': 'سباق الحساب', 'title_en': 'Math Blitz',
      'goal_ar': 'حل 9-13 مسألة ذكية', 'goal_en': 'Solve 9-13 equations',
      'asset': 'assets/games/game_math_blitz.html', 'min_seconds': 12, 'min_score': 40, 'lb_points': 15, 'accent': '#14B8A6',
    },
    {
      'key': 'memory_flip', 'category': 'puzzle',
      'title_ar': 'تطابق الذاكرة', 'title_en': 'Memory Flip',
      'goal_ar': 'طابق 8 أزواج بالمهلة', 'goal_en': 'Match 8 pairs under cap',
      'asset': 'assets/games/game_memory_flip.html', 'min_seconds': 12, 'min_score': 1, 'lb_points': 15, 'accent': '#8B5CF6',
    },
    {
      'key': 'fruit_slice', 'category': 'reflex',
      'title_ar': 'تقطيع الفواكه', 'title_en': 'Fruit Slash',
      'goal_ar': 'قطّع 13-20 فاكهة بالوقت', 'goal_en': 'Slice 13-20 fruits on timer',
      'asset': 'assets/games/game_fruit_slice.html', 'min_seconds': 15, 'min_score': 40, 'lb_points': 14, 'accent': '#FB7185',
    },
    {
      'key': 'penalty_kick', 'category': 'classic',
      'title_ar': 'ركلات الترجيح', 'title_en': 'Penalty Pro',
      'goal_ar': 'سجّل 4-6 أهداف من الركلات', 'goal_en': 'Score 4-6 penalty goals',
      'asset': 'assets/games/game_penalty_kick.html', 'min_seconds': 12, 'min_score': 30, 'lb_points': 14, 'accent': '#16A34A',
    },
    {
      'key': 'stack_tower', 'category': 'reflex',
      'title_ar': 'برج التوازن', 'title_en': 'Stack Tower',
      'goal_ar': 'ابنِ 8 / 10 / 12 طابقاً', 'goal_en': 'Build 8 / 10 / 12 floors',
      'asset': 'assets/games/game_stack_tower.html', 'min_seconds': 12, 'min_score': 40, 'lb_points': 14, 'accent': '#F97316',
    },
    {
      'key': 'color_switch_tap', 'category': 'reflex',
      'title_ar': 'تطابق الألوان', 'title_en': 'Color Catch',
      'goal_ar': 'التقط 12-20 كرة مطابقة', 'goal_en': 'Catch 12-20 orbs',
      'asset': 'assets/games/game_color_catch.html', 'min_seconds': 15, 'min_score': 40, 'lb_points': 13, 'accent': '#EC4899',
    },
    {
      'key': 'whack_spark', 'category': 'reflex',
      'title_ar': 'صائد الشرار', 'title_en': 'Whack Spark',
      'goal_ar': 'اجمع النقاط قبل المؤقت', 'goal_en': 'Beat score before timeout',
      'asset': 'assets/games/game_whack_spark.html', 'min_seconds': 15, 'min_score': 40, 'lb_points': 12, 'accent': '#EAB308',
    },
    {
      'key': 'tic_tac_pro', 'category': 'classic',
      'title_ar': 'تحدي X-O الذكي', 'title_en': 'Smart X vs O',
      'goal_ar': 'انتصر 2-3 مرات على AI', 'goal_en': 'Win 2-3 rounds vs AI',
      'asset': 'assets/games/game_tic_tac_pro.html', 'min_seconds': 12, 'min_score': 20, 'lb_points': 12, 'accent': '#F43F5E',
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadRewardsStatus();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _mergeGamesCatalog(List rawGames) {
    final defaultsByKey = {for (final g in _defaultGames) g['key'].toString(): g};
    final seen = <String>{};
    final merged = <Map<String, dynamic>>[];

    for (final localItem in _defaultGames) {
      final k = localItem['key'].toString();
      seen.add(k);
      final serverMatch = rawGames.cast<Map>().firstWhere(
        (m) => m['key']?.toString() == k,
        orElse: () => <String, dynamic>{},
      );
      if (serverMatch.isNotEmpty) {
        final sMap = Map<String, dynamic>.from(serverMatch);
        merged.add({
          ...localItem,
          ...sMap,
          'goal_ar': (sMap['goal_ar'] ?? localItem['goal_ar']).toString(),
          'goal_en': (sMap['goal_en'] ?? localItem['goal_en']).toString(),
        });
      } else {
        merged.add(localItem);
      }
    }
    for (final e in rawGames) {
      final sMap = Map<String, dynamic>.from(e as Map);
      final k = sMap['key']?.toString() ?? '';
      if (k.isNotEmpty && !seen.contains(k) && defaultsByKey[k] == null) {
        merged.add(sMap);
      }
    }
    return merged;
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
    if (res['status'] == 'success' && res['unity_config'] is Map) {
      await AdHelper.applyServerConfig(
        Map<String, dynamic>.from(res['unity_config'] as Map),
      );
    }
    if (mounted) {
      if (res['status'] == 'success') {
        final rawGames = res['games'];
        final rawPrizes = res['week_prizes'];
        setState(() {
          _dailyClaims = (res['daily_claims'] ?? 0) as int;
          _maxDailyClaims = (res['max_daily_claims'] ?? 20) as int;
          _myWeekScore = (res['my_week_score'] ?? 0) as int;
          _myWeekRank = (res['my_week_rank'] is num) ? (res['my_week_rank'] as num).toInt() : null;
          _weekSecondsLeft = (res['week_seconds_remaining'] ?? 0) as int;
          if (rawPrizes is List && rawPrizes.length >= 3) {
            _weekPrizes = rawPrizes.take(3).map((e) => (e is num) ? e.toInt() : 0).toList();
          }
          _adsSupportedCountry = (res['ads_supported_country'] ?? true) == true && !blockedLocally;
          if (rawGames is List && rawGames.isNotEmpty) {
            _games = _mergeGamesCatalog(rawGames);
          }
        });
      } else {
        setState(() => _adsSupportedCountry = !blockedLocally);
      }
      setState(() => _isLoading = false);
    }
  }

  Color _parseColor(String? hex) {
    if (hex == null || !hex.startsWith('#') || hex.length != 7) {
      return AppColors.royalBlue;
    }
    return Color(int.parse('FF${hex.substring(1)}', radix: 16));
  }

  List<Map<String, dynamic>> get _filteredGames {
    final q = _searchQuery.trim().toLowerCase();
    return _games.where((g) {
      final catOk = _selectedCategory == 'all' || (g['category']?.toString() ?? 'arcade') == _selectedCategory;
      if (!catOk) return false;
      if (q.isEmpty) return true;
      final ar = (g['title_ar'] ?? '').toString().toLowerCase();
      final en = (g['title_en'] ?? '').toString().toLowerCase();
      final goalAr = (g['goal_ar'] ?? '').toString().toLowerCase();
      return ar.contains(q) || en.contains(q) || goalAr.contains(q);
    }).toList();
  }

  Future<void> _openGame(Map<String, dynamic> game) async {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final title = (isAr ? game['title_ar'] : game['title_en'])?.toString() ?? 'Nishan Game';
    final key = game['key']?.toString() ?? '2048_rush';
    final asset = game['asset']?.toString() ?? 'assets/games/game_2048.html';
    final minSeconds = (game['min_seconds'] is num) ? (game['min_seconds'] as num).toInt() : 15;
    final minScore = (game['min_score'] is num) ? (game['min_score'] as num).toInt() : 10;
    final lbPoints = (game['lb_points'] is num) ? (game['lb_points'] as num).toInt() : 15;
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
          lbPoints: lbPoints,
          accentColor: accent,
          adsSupportedCountry: _adsSupportedCountry,
          initialRemainingClaims: remaining,
        ),
      ),
    );

    if (mounted) {
      await Provider.of<AuthProvider>(context, listen: false).refreshProfile();
      await _loadRewardsStatus();
    }
  }

  void _openLeaderboard() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LeaderboardScreen(gamesCatalog: _games),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final auth = Provider.of<AuthProvider>(context);
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final remaining = (_maxDailyClaims - _dailyClaims).clamp(0, _maxDailyClaims);
    final filtered = _filteredGames;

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
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
                physics: const BouncingScrollPhysics(),
                children: [
                  _buildCompactHeader(isDark, isAr, auth.user?.points ?? 0, remaining),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: AppColors.gold.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: const Icon(Icons.videogame_asset_rounded, color: AppColors.gold, size: 18),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isAr ? 'ميدان التحديات (${_games.length})' : 'Nishan Arcade (${_games.length})',
                            style: TextStyle(
                              color: isDark ? Colors.white : AppColors.royalBlue,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      InkWell(
                        onTap: _openLeaderboard,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
                          decoration: BoxDecoration(
                            color: AppColors.gold.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.gold.withValues(alpha: 0.35)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.emoji_events_rounded, size: 15, color: AppColors.gold),
                              const SizedBox(width: 5),
                              Text(
                                isAr ? 'الصدارة' : 'Leaderboard',
                                style: const TextStyle(color: AppColors.gold, fontSize: 11.5, fontWeight: FontWeight.w900),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _buildSearchBar(isDark, isAr),
                  const SizedBox(height: 9),
                  _buildCategoryChips(isDark, isAr),
                  const SizedBox(height: 12),
                  if (filtered.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 34),
                      child: Center(
                        child: Text(
                          isAr ? 'لا توجد لعبة مطابقة للبحث حالياً' : 'No matching games found',
                          style: TextStyle(color: isDark ? Colors.white60 : AppColors.lightTextFaint),
                        ),
                      ),
                    )
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: filtered.length,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 11,
                        crossAxisSpacing: 11,
                        childAspectRatio: 0.96,
                      ),
                      itemBuilder: (_, idx) => _buildGameTile(filtered[idx], isDark, isAr),
                    ),
                ],
              ),
            ),
    );
  }

  String _compactTimeLeft(bool isAr) {
    final days = _weekSecondsLeft ~/ 86400;
    final hours = (_weekSecondsLeft % 86400) ~/ 3600;
    if (days > 0) return isAr ? '$daysي $hoursس' : '${days}d ${hours}h';
    final mins = (_weekSecondsLeft % 3600) ~/ 60;
    return isAr ? '$hoursس $minsد' : '${hours}h ${mins}m';
  }

  Widget _buildCompactHeader(bool isDark, bool isAr, int totalPoints, int remaining) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF021B4A), Color(0xFF0A347A)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.35), width: 1.1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF021B4A).withValues(alpha: isDark ? 0.50 : 0.22),
            blurRadius: 16,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr ? 'رصيد نقاطك' : 'Points Balance',
                      style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '$totalPoints',
                          style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isAr ? 'نقطة' : 'pts',
                          style: const TextStyle(color: Color(0xFFFDE047), fontSize: 12, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  isAr ? '$remaining/$_maxDailyClaims متبقي' : '$remaining/$_maxDailyClaims left',
                  style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: _openLeaderboard,
            borderRadius: BorderRadius.circular(13),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: AppColors.gold.withValues(alpha: 0.30)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.emoji_events_rounded, color: Color(0xFFFDE047), size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr
                              ? 'صدارة الجمعة 10م: ${_weekPrizes[0]} / ${_weekPrizes[1]} / ${_weekPrizes[2]}'
                              : 'Friday 10PM: ${_weekPrizes[0]} / ${_weekPrizes[1]} / ${_weekPrizes[2]}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Color(0xFFFDE047), fontSize: 11.5, fontWeight: FontWeight.w900),
                        ),
                        Text(
                          isAr
                              ? 'نقاطك: $_myWeekScore${_myWeekRank != null ? ' • مركزك #$_myWeekRank' : ''} • متبقي ${_compactTimeLeft(isAr)}'
                              : 'Score: $_myWeekScore${_myWeekRank != null ? ' • #$_myWeekRank' : ''} • ${_compactTimeLeft(isAr)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Colors.white70, size: 18),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(bool isDark, bool isAr) {
    return TextField(
      controller: _searchController,
      onChanged: (v) => setState(() => _searchQuery = v),
      style: TextStyle(color: isDark ? Colors.white : AppColors.royalBlue, fontSize: 13),
      decoration: InputDecoration(
        hintText: isAr ? 'ابحث عن لعبة...' : 'Search games...',
        hintStyle: TextStyle(color: isDark ? Colors.white54 : AppColors.lightTextFaint, fontSize: 12.5),
        prefixIcon: const Icon(Icons.search_rounded, size: 19),
        suffixIcon: _searchQuery.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () {
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                },
              )
            : null,
        filled: true,
        fillColor: isDark ? AppColors.darkSurface : Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        isDense: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
      ),
    );
  }

  Widget _buildCategoryChips(bool isDark, bool isAr) {
    final cats = [
      {'id': 'all', 'ar': 'الكل (${_games.length})', 'en': 'All (${_games.length})', 'icon': Icons.apps_rounded},
      {'id': 'classic', 'ar': 'لوحية ورياضة', 'en': 'Classic', 'icon': Icons.emoji_events_rounded},
      {'id': 'arcade', 'ar': 'أركيد', 'en': 'Arcade', 'icon': Icons.sports_esports_rounded},
      {'id': 'puzzle', 'ar': 'ذكاء وألغاز', 'en': 'Puzzle', 'icon': Icons.extension_rounded},
      {'id': 'reflex', 'ar': 'سرعة', 'en': 'Reflex', 'icon': Icons.bolt_rounded},
    ];
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: cats.length,
        separatorBuilder: (_, __) => const SizedBox(width: 7),
        itemBuilder: (_, idx) {
          final c = cats[idx];
          final id = c['id'] as String;
          final active = _selectedCategory == id;
          final activeBg = isDark ? AppColors.primary : AppColors.royalBlue;
          return ChoiceChip(
            avatar: Icon(
              c['icon'] as IconData,
              size: 14,
              color: active
                  ? (isDark ? const Color(0xFF0F172A) : Colors.white)
                  : (isDark ? Colors.white70 : AppColors.royalBlue),
            ),
            label: Text(
              isAr ? c['ar'] as String : c['en'] as String,
              style: TextStyle(
                color: active
                    ? (isDark ? const Color(0xFF0F172A) : Colors.white)
                    : (isDark ? Colors.white70 : AppColors.royalBlue),
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            selected: active,
            showCheckmark: false,
            selectedColor: activeBg,
            backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
            side: BorderSide(
              color: active ? Colors.transparent : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
            ),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            onSelected: (_) => setState(() => _selectedCategory = id),
          );
        },
      ),
    );
  }

  Widget _buildGameTile(Map<String, dynamic> game, bool isDark, bool isAr) {
    final key = game['key']?.toString() ?? '2048_rush';
    final color = _parseColor(game['accent']?.toString());
    final title = (isAr ? game['title_ar'] : game['title_en'])?.toString() ?? key;
    final goal = (isAr ? game['goal_ar'] : game['goal_en'])?.toString() ?? '';
    final lbPts = (game['lb_points'] ?? 15) as num;

    return InkWell(
      onTap: () => _openGame(game),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: isDark ? 0.36 : 0.28), width: 1.15),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: isDark ? 0.12 : 0.08),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(19),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GameEmblemBadge(gameKey: key, accentColor: color, size: 42),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.32)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.emoji_events_rounded, color: Color(0xFFF59E0B), size: 11),
                          const SizedBox(width: 2.5),
                          Text(
                            '+$lbPts',
                            style: const TextStyle(color: Color(0xFFF59E0B), fontSize: 10, fontWeight: FontWeight.w900),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isDark ? Colors.white : AppColors.royalBlue,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: isDark ? 0.12 : 0.08),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: color.withValues(alpha: 0.22)),
                  ),
                  child: Text(
                    '🎯 $goal',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isDark ? Colors.white70 : AppColors.royalBlue.withValues(alpha: 0.85),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [color, color.withValues(alpha: 0.82)]),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 15),
                      const SizedBox(width: 3),
                      Text(
                        isAr ? 'ابدأ التحدي' : 'Play',
                        style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w900),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

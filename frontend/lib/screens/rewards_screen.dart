import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';
import '../services/cache_service.dart';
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
  bool _isLoading = false;
  int _dailyStarRounds = 0;
  int _maxDailyStarRounds = 20;
  int _dailyClaims = 0;
  int _maxDailyClaims = 20;
  int _adCooldownSeconds = 0;
  int _myWeekScore = 0;
  int _weekSecondsRemaining = 0;
  int _totalStagePoints = 200;
  int _claimedStagePoints = 0;
  bool _adsSupportedCountry = true;
  List<Map<String, dynamic>> _stages = _defaultStages;
  List<Map<String, dynamic>> _games = _defaultGames;
  Timer? _tickTimer;

  static const List<Map<String, dynamic>> _defaultStages = [
    {'stage': 1, 'target_stars': 300, 'reward_points': 10, 'title_ar': 'البداية المضيئة', 'title_en': 'Bright Start', 'unlocked': false},
    {'stage': 2, 'target_stars': 750, 'reward_points': 15, 'title_ar': 'تقدّم واثق', 'title_en': 'Steady Climb', 'unlocked': false},
    {'stage': 3, 'target_stars': 1350, 'reward_points': 20, 'title_ar': 'نجم الصعود', 'title_en': 'Rising Star', 'unlocked': false},
    {'stage': 4, 'target_stars': 2100, 'reward_points': 25, 'title_ar': 'متحدي النخبة', 'title_en': 'Elite Challenger', 'unlocked': false},
    {'stage': 5, 'target_stars': 3000, 'reward_points': 35, 'title_ar': 'بطل الميدان', 'title_en': 'Arena Champion', 'unlocked': false},
    {'stage': 6, 'target_stars': 3900, 'reward_points': 45, 'title_ar': 'سيد المهارة', 'title_en': 'Skill Master', 'unlocked': false},
    {'stage': 7, 'target_stars': 4800, 'reward_points': 50, 'title_ar': 'القمة الذهبية', 'title_en': 'Golden Summit', 'unlocked': false},
  ];

  static const List<Map<String, dynamic>> _defaultGames = [
    {
      'key': 'chess_blitz', 'category': 'classic',
      'title_ar': 'الشطرنج السريع', 'title_en': 'Blitz Chess',
      'goal_ar': 'تفوّق بالقطع (60-90ث)', 'goal_en': 'Rapid chess (60-90s)',
      'asset': 'assets/games/game_chess_blitz.html', 'min_seconds': 15, 'min_score': 5, 'lb_points': 25, 'lb_min': 16, 'lb_max': 31, 'accent': '#10B981',
    },
    {
      'key': '2048_rush', 'category': 'puzzle',
      'title_ar': 'تحدي 2048', 'title_en': '2048 Rush',
      'goal_ar': 'صل لـ 64/128 بالحركات', 'goal_en': 'Reach 64/128 inside moves',
      'asset': 'assets/games/game_2048.html', 'min_seconds': 15, 'min_score': 40, 'lb_points': 24, 'lb_min': 16, 'lb_max': 31, 'accent': '#F59E0B',
    },
    {
      'key': 'block_tetris', 'category': 'puzzle',
      'title_ar': 'مكعبات نيشان', 'title_en': 'Block Drop',
      'goal_ar': 'أكمل 3 / 4 / 5 صفوف', 'goal_en': 'Clear 3 / 4 / 5 rows',
      'asset': 'assets/games/game_block_tetris.html', 'min_seconds': 15, 'min_score': 3, 'lb_points': 22, 'lb_min': 14, 'lb_max': 29, 'accent': '#6366F1',
    },
    {
      'key': 'mines_safe', 'category': 'puzzle',
      'title_ar': 'كاسح الألغام', 'title_en': 'Safe Mines',
      'goal_ar': 'اكشف 16-24 مربعاً آمناً', 'goal_en': 'Reveal 16-24 safe tiles',
      'asset': 'assets/games/game_mines_safe.html', 'min_seconds': 15, 'min_score': 30, 'lb_points': 22, 'lb_min': 14, 'lb_max': 29, 'accent': '#64748B',
    },
    {
      'key': 'billiards_pro', 'category': 'classic',
      'title_ar': 'بلياردو نيشان', 'title_en': 'Pro Billiards',
      'goal_ar': 'أدخل 4-6 كرات بالضربات', 'goal_en': 'Pocket 4-6 balls',
      'asset': 'assets/games/game_billiards_pro.html', 'min_seconds': 12, 'min_score': 4, 'lb_points': 20, 'lb_min': 13, 'lb_max': 28, 'accent': '#059669',
    },
    {
      'key': 'carrom_king', 'category': 'classic',
      'title_ar': 'كيرم نيشان', 'title_en': 'Royal Carrom',
      'goal_ar': 'حقق النقاط المستهدفة', 'goal_en': 'Hit carrom target score',
      'asset': 'assets/games/game_carrom_king.html', 'min_seconds': 12, 'min_score': 15, 'lb_points': 20, 'lb_min': 13, 'lb_max': 28, 'accent': '#EA580C',
    },
    {
      'key': 'simon_echo', 'category': 'puzzle',
      'title_ar': 'صدى الأضواء', 'title_en': 'Signal Echo',
      'goal_ar': 'أكمل 4 / 5 / 6 تسلسلات', 'goal_en': 'Clear 4 / 5 / 6 patterns',
      'asset': 'assets/games/game_simon_echo.html', 'min_seconds': 15, 'min_score': 30, 'lb_points': 19, 'lb_min': 12, 'lb_max': 24, 'accent': '#A855F7',
    },
    {
      'key': 'air_pong', 'category': 'classic',
      'title_ar': 'تنس النيون', 'title_en': 'Neon Pong',
      'goal_ar': 'سجّل 4 / 5 / 6 أهداف', 'goal_en': 'Score 4 / 5 / 6 goals',
      'asset': 'assets/games/game_air_pong.html', 'min_seconds': 15, 'min_score': 20, 'lb_points': 18, 'lb_min': 12, 'lb_max': 24, 'accent': '#2563EB',
    },
    {
      'key': 'archery_pro', 'category': 'reflex',
      'title_ar': 'رماية السهام', 'title_en': 'Bullseye Archery',
      'goal_ar': 'احصد 45-75 نقطة بالأسهم', 'goal_en': 'Score 45-75 with arrows',
      'asset': 'assets/games/game_archery_pro.html', 'min_seconds': 12, 'min_score': 35, 'lb_points': 18, 'lb_min': 12, 'lb_max': 24, 'accent': '#E11D48',
    },
    {
      'key': 'brick_breaker', 'category': 'arcade',
      'title_ar': 'كاسر الطوب', 'title_en': 'Brick Breaker',
      'goal_ar': 'حطّم 16-24 طوبة بقلبين', 'goal_en': 'Break 16-24 bricks',
      'asset': 'assets/games/game_brick_breaker.html', 'min_seconds': 15, 'min_score': 20, 'lb_points': 18, 'lb_min': 12, 'lb_max': 24, 'accent': '#3B82F6',
    },
    {
      'key': 'space_blaster', 'category': 'arcade',
      'title_ar': 'مدافع الفضاء', 'title_en': 'Space Blaster',
      'goal_ar': 'دمّر 14-22 نيزكاً', 'goal_en': 'Destroy 14-22 meteors',
      'asset': 'assets/games/game_space_blaster.html', 'min_seconds': 15, 'min_score': 40, 'lb_points': 18, 'lb_min': 12, 'lb_max': 24, 'accent': '#38BDF8',
    },
    {
      'key': 'turbo_dodge', 'category': 'arcade',
      'title_ar': 'سباق التفادي', 'title_en': 'Turbo Dodge',
      'goal_ar': 'صمود + جمع النجوم', 'goal_en': 'Survive + collect stars',
      'asset': 'assets/games/game_turbo_dodge.html', 'min_seconds': 18, 'min_score': 12, 'lb_points': 17, 'lb_min': 11, 'lb_max': 23, 'accent': '#10B981',
    },
    {
      'key': 'tap_jump_runner', 'category': 'arcade',
      'title_ar': 'العدّاء القافز', 'title_en': 'Dash Runner',
      'goal_ar': 'صمود + جمع عملات', 'goal_en': 'Survive + collect coins',
      'asset': 'assets/games/game_dash_runner.html', 'min_seconds': 18, 'min_score': 30, 'lb_points': 17, 'lb_min': 11, 'lb_max': 23, 'accent': '#D946EF',
    },
    {
      'key': 'flappy_hop', 'category': 'reflex',
      'title_ar': 'القفز الطائر', 'title_en': 'Flappy Hop',
      'goal_ar': 'اعبر 4 / 8 / 12 عموداً', 'goal_en': 'Pass 4 / 8 / 12 gates',
      'asset': 'assets/games/game_flappy_hop.html', 'min_seconds': 10, 'min_score': 4, 'lb_points': 16, 'lb_min': 10, 'lb_max': 22, 'accent': '#0EA5E9',
    },
    {
      'key': 'bubble_pop', 'category': 'puzzle',
      'title_ar': 'فقاعات الألوان', 'title_en': 'Bubble Pop',
      'goal_ar': 'حقق الهدف ضمن النقرات', 'goal_en': 'Score inside tap limit',
      'asset': 'assets/games/game_bubble_pop.html', 'min_seconds': 12, 'min_score': 40, 'lb_points': 16, 'lb_min': 10, 'lb_max': 22, 'accent': '#06B6D4',
    },
    {
      'key': 'neon_snake', 'category': 'classic',
      'title_ar': 'ثعبان النيون', 'title_en': 'Neon Snake',
      'goal_ar': 'التهم 9-15 كرة مضيئة', 'goal_en': 'Eat 9-15 glowing orbs',
      'asset': 'assets/games/game_neon_snake.html', 'min_seconds': 12, 'min_score': 30, 'lb_points': 16, 'lb_min': 10, 'lb_max': 22, 'accent': '#22C55E',
    },
    {
      'key': 'math_blitz', 'category': 'puzzle',
      'title_ar': 'سباق الحساب', 'title_en': 'Math Blitz',
      'goal_ar': 'حل 9-13 مسألة ذكية', 'goal_en': 'Solve 9-13 equations',
      'asset': 'assets/games/game_math_blitz.html', 'min_seconds': 12, 'min_score': 40, 'lb_points': 15, 'lb_min': 10, 'lb_max': 22, 'accent': '#14B8A6',
    },
    {
      'key': 'memory_flip', 'category': 'puzzle',
      'title_ar': 'تطابق الذاكرة', 'title_en': 'Memory Flip',
      'goal_ar': 'طابق 8 أزواج بالمهلة', 'goal_en': 'Match 8 pairs under cap',
      'asset': 'assets/games/game_memory_flip.html', 'min_seconds': 12, 'min_score': 1, 'lb_points': 15, 'lb_min': 10, 'lb_max': 22, 'accent': '#8B5CF6',
    },
    {
      'key': 'fruit_slice', 'category': 'reflex',
      'title_ar': 'تقطيع الفواكه', 'title_en': 'Fruit Slash',
      'goal_ar': 'قطّع 13-20 فاكهة بالوقت', 'goal_en': 'Slice 13-20 fruits on timer',
      'asset': 'assets/games/game_fruit_slice.html', 'min_seconds': 15, 'min_score': 40, 'lb_points': 14, 'lb_min': 9, 'lb_max': 21, 'accent': '#FB7185',
    },
    {
      'key': 'penalty_kick', 'category': 'classic',
      'title_ar': 'ركلات الترجيح', 'title_en': 'Penalty Pro',
      'goal_ar': 'سجّل 4-6 أهداف من الركلات', 'goal_en': 'Score 4-6 penalty goals',
      'asset': 'assets/games/game_penalty_kick.html', 'min_seconds': 12, 'min_score': 30, 'lb_points': 14, 'lb_min': 9, 'lb_max': 21, 'accent': '#16A34A',
    },
    {
      'key': 'stack_tower', 'category': 'reflex',
      'title_ar': 'برج التوازن', 'title_en': 'Stack Tower',
      'goal_ar': 'ابنِ 8 / 10 / 12 طابقاً', 'goal_en': 'Build 8 / 10 / 12 floors',
      'asset': 'assets/games/game_stack_tower.html', 'min_seconds': 12, 'min_score': 40, 'lb_points': 14, 'lb_min': 9, 'lb_max': 21, 'accent': '#F97316',
    },
    {
      'key': 'color_switch_tap', 'category': 'reflex',
      'title_ar': 'تطابق الألوان', 'title_en': 'Color Catch',
      'goal_ar': 'التقط 12-20 كرة مطابقة', 'goal_en': 'Catch 12-20 orbs',
      'asset': 'assets/games/game_color_catch.html', 'min_seconds': 15, 'min_score': 40, 'lb_points': 13, 'lb_min': 8, 'lb_max': 20, 'accent': '#EC4899',
    },
    {
      'key': 'whack_spark', 'category': 'reflex',
      'title_ar': 'صائد الشرار', 'title_en': 'Whack Spark',
      'goal_ar': 'اجمع النقاط قبل المؤقت', 'goal_en': 'Beat score before timeout',
      'asset': 'assets/games/game_whack_spark.html', 'min_seconds': 15, 'min_score': 40, 'lb_points': 12, 'lb_min': 8, 'lb_max': 20, 'accent': '#EAB308',
    },
    {
      'key': 'tic_tac_pro', 'category': 'classic',
      'title_ar': 'تحدي X-O الذكي', 'title_en': 'Smart X vs O',
      'goal_ar': 'انتصر 2-3 مرات على AI', 'goal_en': 'Win 2-3 rounds vs AI',
      'asset': 'assets/games/game_tic_tac_pro.html', 'min_seconds': 12, 'min_score': 20, 'lb_points': 12, 'lb_min': 8, 'lb_max': 20, 'accent': '#F43F5E',
    },
  ];

  @override
  void initState() {
    super.initState();
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_adCooldownSeconds > 0 || _weekSecondsRemaining > 0) {
        setState(() {
          if (_adCooldownSeconds > 0) _adCooldownSeconds--;
          if (_weekSecondsRemaining > 0) _weekSecondsRemaining--;
        });
      }
    });
    _hydrateAndRefreshRewards();
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    super.dispose();
  }

  Future<void> _hydrateAndRefreshRewards() async {
    final cached = await CacheService.loadRewardsSummary();
    if (cached != null && mounted) {
      final rawStages = cached['stages'];
      final rawGames = cached['games'];
      setState(() {
        _dailyStarRounds = (cached['daily_star_rounds'] ?? _dailyStarRounds) as int;
        _maxDailyStarRounds = (cached['max_daily_star_rounds'] ?? _maxDailyStarRounds) as int;
        _dailyClaims = (cached['daily_claims'] ?? _dailyClaims) as int;
        _maxDailyClaims = (cached['max_daily_claims'] ?? _maxDailyClaims) as int;
        _myWeekScore = (cached['my_week_score'] ?? _myWeekScore) as int;
        _weekSecondsRemaining = (cached['week_seconds_remaining'] ?? _weekSecondsRemaining) as int;
        _totalStagePoints = (cached['total_stage_points'] ?? _totalStagePoints) as int;
        _claimedStagePoints = (cached['claimed_stage_points'] ?? _claimedStagePoints) as int;
        _adsSupportedCountry = (cached['ads_supported_country'] ?? true) == true;
        if (rawStages is List && rawStages.isNotEmpty) {
          _stages = rawStages.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
        if (rawGames is List && rawGames.isNotEmpty) {
          _games = _mergeGamesCatalog(rawGames);
        }
        _isLoading = false;
      });
    }
    await _loadRewardsStatus();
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
    if (_games.isEmpty) {
      setState(() => _isLoading = true);
    }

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
        final rawStages = res['stages'];
        setState(() {
          _dailyStarRounds = (res['daily_star_rounds'] ?? 0) as int;
          _maxDailyStarRounds = (res['max_daily_star_rounds'] ?? 20) as int;
          _dailyClaims = (res['daily_claims'] ?? 0) as int;
          _maxDailyClaims = (res['max_daily_claims'] ?? 20) as int;
          _adCooldownSeconds = (res['ad_cooldown_seconds'] ?? 0) as int;
          _myWeekScore = (res['my_week_score'] ?? 0) as int;
          _weekSecondsRemaining = (res['week_seconds_remaining'] ?? 0) as int;
          _totalStagePoints = (res['total_stage_points'] ?? 200) as int;
          _claimedStagePoints = (res['claimed_stage_points'] ?? 0) as int;
          _adsSupportedCountry = (res['ads_supported_country'] ?? true) == true && !blockedLocally;
          if (rawStages is List && rawStages.isNotEmpty) {
            _stages = rawStages.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          }
          if (rawGames is List && rawGames.isNotEmpty) {
            _games = _mergeGamesCatalog(rawGames);
          }
        });
        CacheService.saveRewardsSummary({
          'daily_star_rounds': res['daily_star_rounds'] ?? 0,
          'max_daily_star_rounds': res['max_daily_star_rounds'] ?? 20,
          'daily_claims': res['daily_claims'] ?? 0,
          'max_daily_claims': res['max_daily_claims'] ?? 20,
          'my_week_score': res['my_week_score'] ?? 0,
          'week_seconds_remaining': res['week_seconds_remaining'] ?? 0,
          'total_stage_points': res['total_stage_points'] ?? 200,
          'claimed_stage_points': res['claimed_stage_points'] ?? 0,
          'stages': rawStages,
          'ads_supported_country': _adsSupportedCountry,
          'games': rawGames,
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

  Future<void> _openGame(Map<String, dynamic> game) async {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final title = (isAr ? game['title_ar'] : game['title_en'])?.toString() ?? 'Nishan Game';
    final key = game['key']?.toString() ?? '2048_rush';
    final asset = game['asset']?.toString() ?? 'assets/games/game_2048.html';
    final minSeconds = (game['min_seconds'] is num) ? (game['min_seconds'] as num).toInt() : 15;
    final minScore = (game['min_score'] is num) ? (game['min_score'] as num).toInt() : 10;
    final lbMax = (game['lb_max'] is num)
        ? (game['lb_max'] as num).toInt()
        : ((game['lb_points'] is num) ? (game['lb_points'] as num).toInt() : 15);
    final accent = _parseColor(game['accent']?.toString());
    final starRemaining = (_maxDailyStarRounds - _dailyStarRounds).clamp(0, _maxDailyStarRounds);
    final boostRemaining = (_maxDailyClaims - _dailyClaims).clamp(0, _maxDailyClaims);

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => WebGameScreen(
          gameKey: key,
          title: title,
          assetPath: asset,
          minSeconds: minSeconds,
          minScore: minScore,
          lbPoints: lbMax,
          accentColor: accent,
          adsSupportedCountry: _adsSupportedCountry,
          initialRemainingClaims: boostRemaining,
          initialRemainingStarRounds: starRemaining,
          initialAdCooldownSeconds: _adCooldownSeconds,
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

  void _showRewardsInfoSheet(bool isDark, bool isAr) {
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final textCol = isDark ? Colors.white : AppColors.royalBlue;
    final mutedCol = isDark ? Colors.white70 : Colors.black54;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.info_rounded, color: AppColors.gold, size: 22),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isAr ? 'كيف يعمل نظام المراحل والنجوم؟' : 'How Weekly Stages & Stars Work',
                    style: TextStyle(color: textCol, fontSize: 16.5, fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _infoRuleRow(
              Icons.flag_rounded,
              const Color(0xFFF59E0B),
              isAr ? 'مسار المراحل الأسبوعي ($_totalStagePoints نقطة)' : 'Weekly Stages Road ($_totalStagePoints pts)',
              isAr
                  ? 'كل مرحلة تتجاوز نجومها تمنحك نقاط شحن مباشرة لمحفظتك فوراً بدون أي شروط إعلانات، ويتجدد السلم تلقائياً كل جمعة 10:00 م.'
                  : 'Cross each stage star goal to unlock wallet points automatically with zero ad requirements. Resets Friday 10:00 PM.',
              isDark,
              textCol,
              mutedCol,
            ),
            const SizedBox(height: 10),
            _infoRuleRow(
              Icons.star_rounded,
              const Color(0xFF38BDF8),
              isAr ? 'خزان فرص النجوم ($_maxDailyStarRounds جولة/يوم)' : 'Daily Star Tank ($_maxDailyStarRounds rounds/day)',
              isAr
                  ? 'في أول $_maxDailyStarRounds جولة يومياً تربح نجوم الأداء، وبعد نفاد العداد يستمر اللعب مفتوحاً للمتعة دون نجوم.'
                  : 'Earn stars on your first $_maxDailyStarRounds rounds daily; once empty you can keep playing freely for fun.',
              isDark,
              textCol,
              mutedCol,
            ),
            const SizedBox(height: 10),
            _infoRuleRow(
              Icons.bolt_rounded,
              const Color(0xFF10B981),
              isAr ? 'خزان المضاعفة والتعويض ($_maxDailyClaims فرصة/يوم)' : 'Optional Ad Boost Tank ($_maxDailyClaims/day)',
              isAr
                  ? 'عند الفوز يمكنك مشاهدة إعلان لمضاعفة نجومك ×2، وعند الخسارة يمكنك تعويض حد أدنى من النجوم — اختياري بالكامل مع تهدئة ذكية.'
                  : 'Optionally double win stars (2x) or claim minimum stars after a loss via a rewarded ad, with smart cooldown pacing.',
              isDark,
              textCol,
              mutedCol,
            ),
            const SizedBox(height: 10),
            _infoRuleRow(
              Icons.emoji_events_rounded,
              const Color(0xFFA855F7),
              isAr ? 'قائمة أفضل 10 بالصدارة' : 'Top 10 Leaderboard',
              isAr
                  ? 'نافس اللاعبين لدخول قائمة الشرف لأفضل 10 نجوم في الأسبوع، وإذا تجاوزت المركز العاشر تصعد مكانه مباشرة!'
                  : 'Compete to break into the Top 10 weekly stars board and climb ranks in real time.',
              isDark,
              textCol,
              mutedCol,
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 46,
              child: ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.gold,
                  foregroundColor: const Color(0xFF0F172A),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(
                  isAr ? 'فهمت، لنبدأ اللعب!' : 'Got It!',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRuleRow(
    IconData icon,
    Color color,
    String title,
    String desc,
    bool isDark,
    Color textCol,
    Color mutedCol,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkElevated : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 19),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(color: textCol, fontSize: 13.5, fontWeight: FontWeight.w900)),
                const SizedBox(height: 3),
                Text(desc, style: TextStyle(color: mutedCol, fontSize: 11.8, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatShortTimer(int secs, bool isAr) {
    if (secs <= 0) return '0s';
    final d = secs ~/ 86400;
    final h = (secs % 86400) ~/ 3600;
    final m = (secs % 3600) ~/ 60;
    final s = secs % 60;
    if (d > 0) return isAr ? '$dي $hس' : '${d}d ${h}h';
    if (h > 0) return isAr ? '$hس $mد' : '${h}h ${m}m';
    if (m > 0) return isAr ? '$mد $sث' : '${m}m ${s}s';
    return isAr ? '$sث' : '${s}s';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final auth = Provider.of<AuthProvider>(context);
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final starRemaining = (_maxDailyStarRounds - _dailyStarRounds).clamp(0, _maxDailyStarRounds);
    final boostRemaining = (_maxDailyClaims - _dailyClaims).clamp(0, _maxDailyClaims);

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
                  _buildVaultAndBoxHeader(
                    isDark,
                    isAr,
                    auth.user?.points ?? 0,
                    starRemaining,
                    boostRemaining,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: AppColors.gold.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.videogame_asset_rounded, color: AppColors.gold, size: 19),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isAr ? 'ميدان التحديات (${_games.length})' : 'Nishan Arcade (${_games.length})',
                            style: TextStyle(
                              color: isDark ? Colors.white : AppColors.royalBlue,
                              fontSize: 16.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      InkWell(
                        onTap: _openLeaderboard,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.gold.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.emoji_events_rounded, size: 15.5, color: AppColors.gold),
                              const SizedBox(width: 5),
                              Text(
                                isAr ? 'الصدارة' : 'Leaderboard',
                                style: const TextStyle(color: AppColors.gold, fontSize: 12, fontWeight: FontWeight.w900),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _games.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 0.90,
                    ),
                    itemBuilder: (_, idx) => _buildGameTile(_games[idx], isDark, isAr),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildVaultAndBoxHeader(
    bool isDark,
    bool isAr,
    int totalPoints,
    int starRemaining,
    int boostRemaining,
  ) {
    final starProgress = (_maxDailyStarRounds > 0 ? (starRemaining / _maxDailyStarRounds) : 0.0).clamp(0.0, 1.0);
    final boostProgress = (_maxDailyClaims > 0 ? (boostRemaining / _maxDailyClaims) : 0.0).clamp(0.0, 1.0);

    Map<String, dynamic>? nextStage;
    int prevTarget = 0;
    for (final st in _stages) {
      if (st['unlocked'] == true) {
        prevTarget = (st['target_stars'] as num?)?.toInt() ?? prevTarget;
      } else {
        nextStage = st;
        break;
      }
    }
    final nextTarget = (nextStage?['target_stars'] as num?)?.toInt() ?? 0;
    final nextReward = (nextStage?['reward_points'] as num?)?.toInt() ?? 0;
    final stageProgress = nextStage == null
        ? 1.0
        : ((_myWeekScore - prevTarget) / (nextTarget - prevTarget).clamp(1, 999999)).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF021B4A), Color(0xFF0B357A)],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.4), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF021B4A).withValues(alpha: isDark ? 0.50 : 0.22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(color: AppColors.gold.withValues(alpha: 0.3), blurRadius: 10),
                  ],
                ),
                child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr ? 'رصيد نقاطك' : 'Your Points Balance',
                      style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w600),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '$totalPoints',
                          style: const TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          isAr ? 'نقطة' : 'pts',
                          style: const TextStyle(color: Color(0xFFFDE047), fontSize: 12.5, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: () => _showRewardsInfoSheet(isDark, isAr),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: AppColors.gold.withValues(alpha: 0.45)),
                  ),
                  child: const Center(
                    child: Text(
                      '!',
                      style: TextStyle(color: Color(0xFFFDE047), fontSize: 19, fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Weekly Stages Road
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.flag_rounded, color: Color(0xFFFDE047), size: 17),
                        const SizedBox(width: 5),
                        Text(
                          isAr ? 'مسار المراحل الأسبوعي' : 'Weekly Stages Road',
                          style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.gold.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        '$_myWeekScore ⭐  •  ${_formatShortTimer(_weekSecondsRemaining, isAr)}',
                        style: const TextStyle(color: Color(0xFFFDE047), fontSize: 10.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: stageProgress,
                    minHeight: 6,
                    backgroundColor: Colors.white.withValues(alpha: 0.12),
                    valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF34D399)),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  nextStage == null
                      ? (isAr
                          ? '🏆 أكملت جميع مراحل الأسبوع! ($_claimedStagePoints/$_totalStagePoints نقطة)'
                          : '🏆 All weekly stages cleared! ($_claimedStagePoints/$_totalStagePoints pts)')
                      : (isAr
                          ? 'المرحلة ${nextStage['stage']}: متبقي ${(nextTarget - _myWeekScore).clamp(0, nextTarget)} ⭐ لربح +$nextReward نقطة'
                          : 'Stage ${nextStage['stage']}: ${(nextTarget - _myWeekScore).clamp(0, nextTarget)} ⭐ left for +$nextReward pts'),
                  style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 9),
                SizedBox(
                  height: 54,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _stages.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 7),
                    itemBuilder: (_, idx) {
                      final st = _stages[idx];
                      final stNum = (st['stage'] ?? (idx + 1)) as int;
                      final target = (st['target_stars'] ?? 0) as int;
                      final reward = (st['reward_points'] ?? 0) as int;
                      final unlocked = st['unlocked'] == true;
                      final isNext = nextStage != null && nextStage['stage'] == stNum;

                      return Container(
                        width: 78,
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                        decoration: BoxDecoration(
                          color: unlocked
                              ? const Color(0xFF10B981).withValues(alpha: 0.22)
                              : (isNext ? AppColors.gold.withValues(alpha: 0.20) : Colors.white.withValues(alpha: 0.06)),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: unlocked
                                ? const Color(0xFF34D399)
                                : (isNext ? AppColors.gold : Colors.white24),
                            width: isNext ? 1.4 : 1.0,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (unlocked)
                                  const Icon(Icons.check_circle_rounded, color: Color(0xFF34D399), size: 12)
                                else
                                  Text(
                                    '#$stNum',
                                    style: TextStyle(
                                      color: isNext ? const Color(0xFFFDE047) : Colors.white60,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                const SizedBox(width: 3),
                                Text(
                                  '+$reward',
                                  style: TextStyle(
                                    color: unlocked ? const Color(0xFF6EE7B7) : Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$target ⭐',
                              style: const TextStyle(color: Colors.white70, fontSize: 9.5, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // Dual Daily Tanks: Stars Tank + Ad Boost Tank
          Row(
            children: [
              Expanded(
                child: _buildTankBox(
                  icon: Icons.star_rounded,
                  color: starRemaining > 0 ? const Color(0xFFFDE047) : Colors.white54,
                  title: isAr ? 'خزان النجوم' : 'Star Rounds',
                  value: '$starRemaining / $_maxDailyStarRounds',
                  progress: starProgress,
                  hint: starRemaining > 0
                      ? (isAr ? 'جولات بنجوم اليوم' : 'Rounds left today')
                      : (isAr ? 'اكتمل — العب بحرية' : 'Full — Free Play'),
                ),
              ),
              if (_adsSupportedCountry) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: _buildTankBox(
                    icon: Icons.bolt_rounded,
                    color: _adCooldownSeconds > 0
                        ? Colors.orangeAccent
                        : (boostRemaining > 0 ? const Color(0xFF34D399) : Colors.white54),
                    title: isAr ? 'خزان المضاعفة' : 'Ad Boosts',
                    value: '$boostRemaining / $_maxDailyClaims',
                    progress: boostProgress,
                    hint: _adCooldownSeconds > 0
                        ? (isAr ? 'تهدئة: ${_formatShortTimer(_adCooldownSeconds, isAr)}' : 'Cooldown: ${_formatShortTimer(_adCooldownSeconds, isAr)}')
                        : (boostRemaining > 0
                            ? (isAr ? 'جاهز للمضاعفة' : 'Ready to boost')
                            : (isAr ? 'انتهت فرص اليوم' : 'Used for today')),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTankBox({
    required IconData icon,
    required Color color,
    required String title,
    required String value,
    required double progress,
    required String hint,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.13)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(icon, color: color, size: 15),
                  const SizedBox(width: 4),
                  Text(title, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                ],
              ),
              Text(value, style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w900)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              backgroundColor: Colors.white.withValues(alpha: 0.12),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            hint,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white60, fontSize: 9.8, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _buildGameTile(Map<String, dynamic> game, bool isDark, bool isAr) {
    final key = game['key']?.toString() ?? '2048_rush';
    final color = _parseColor(game['accent']?.toString());
    final title = (isAr ? game['title_ar'] : game['title_en'])?.toString() ?? key;
    final goal = (isAr ? game['goal_ar'] : game['goal_en'])?.toString() ?? '';
    final baseLb = (game['lb_points'] ?? 15) as int;
    final minPts = (game['lb_min'] ?? (baseLb * 0.65).round().clamp(8, 25)) as int;
    final maxPts = (game['lb_max'] ?? (minPts + (baseLb >= 20 ? 15 : 12))) as int;

    final cardBg = isDark ? const Color(0xFF0A1B3D) : Colors.white;
    final titleColor = isDark ? Colors.white : AppColors.royalBlue;
    final goalTextCol = isDark ? Colors.white.withValues(alpha: 0.84) : AppColors.royalBlue.withValues(alpha: 0.85);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openGame(game),
        borderRadius: BorderRadius.circular(22),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.alphaBlend(color.withValues(alpha: isDark ? 0.22 : 0.11), cardBg),
                cardBg,
              ],
            ),
            border: Border.all(color: color.withValues(alpha: isDark ? 0.48 : 0.32), width: 1.3),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: isDark ? 0.18 : 0.12),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Stack(
            children: [
              // Subtle decorative accent glow behind emblem
              Positioned(
                top: -18,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          color.withValues(alpha: isDark ? 0.28 : 0.16),
                          color.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(11, 10, 11, 11),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF59E0B).withValues(alpha: isDark ? 0.18 : 0.14),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.35)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.star_rounded, color: Color(0xFFF59E0B), size: 12.5),
                              Text(
                                ' $minPts–$maxPts',
                                style: const TextStyle(
                                  color: Color(0xFFF59E0B),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: color,
                            boxShadow: [BoxShadow(color: color.withValues(alpha: 0.7), blurRadius: 6)],
                          ),
                        ),
                      ],
                    ),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: color.withValues(alpha: 0.38), width: 1.4),
                          boxShadow: [
                            BoxShadow(color: color.withValues(alpha: 0.25), blurRadius: 12, offset: const Offset(0, 4)),
                          ],
                        ),
                        child: GameEmblemBadge(gameKey: key, accentColor: color, size: 46),
                      ),
                    ),
                    Column(
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: titleColor,
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          goal,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: goalTextCol,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      height: 32,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [color, color.withValues(alpha: 0.80)],
                        ),
                        borderRadius: BorderRadius.circular(11),
                        boxShadow: [
                          BoxShadow(
                            color: color.withValues(alpha: 0.32),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 17),
                          const SizedBox(width: 3),
                          Text(
                            isAr ? 'العب الآن' : 'Play Now',
                            style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w900),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';
import '../utils/ad_helper.dart';
import '../utils/app_theme.dart';
import '../utils/constants.dart';
import '../widgets/rewards/game_emblems.dart';
import 'purchase_balance_screen.dart';
import 'streak_details_screen.dart';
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
  int _maxDailyClaims = 18;
  int _comboProgress = 0;
  bool _isNextCombo = false;
  int _pointsPerUsd = AppConstants.pointsToConvert;
  bool _adsSupportedCountry = true;
  String _selectedCategory = 'all';
  String _searchQuery = '';
  List<Map<String, dynamic>> _games = _defaultGames;

  static const List<Map<String, dynamic>> _defaultGames = [
    {
      'key': '2048_rush', 'category': 'puzzle',
      'title_ar': 'تحدي 2048', 'title_en': '2048 Rush',
      'desc_ar': 'ادمج الأرقام المتشابهة', 'desc_en': 'Merge number tiles',
      'goal_ar': 'صل للبلاطة 64 أو 120 نقطة', 'goal_en': 'Hit tile 64 or 120 pts',
      'asset': 'assets/games/game_2048.html', 'min_seconds': 15, 'min_score': 24, 'accent': '#F59E0B',
    },
    {
      'key': 'brick_breaker', 'category': 'arcade',
      'title_ar': 'كاسر الطوب', 'title_en': 'Brick Breaker',
      'desc_ar': 'حطّم الكتل بالكرة', 'desc_en': 'Smash blocks fast',
      'goal_ar': 'حطّم 15 طوبة (150 نقطة)', 'goal_en': 'Break 15 bricks',
      'asset': 'assets/games/game_brick_breaker.html', 'min_seconds': 15, 'min_score': 20, 'accent': '#3B82F6',
    },
    {
      'key': 'turbo_dodge', 'category': 'arcade',
      'title_ar': 'سباق التفادي', 'title_en': 'Turbo Dodge',
      'desc_ar': 'تجاوز الحواجز واجمع النجوم', 'desc_en': 'Dodge lane barriers',
      'goal_ar': 'اجمع 100 نقطة في الطريق', 'goal_en': 'Score 100 pts on track',
      'asset': 'assets/games/game_turbo_dodge.html', 'min_seconds': 15, 'min_score': 10, 'accent': '#10B981',
    },
    {
      'key': 'memory_flip', 'category': 'puzzle',
      'title_ar': 'تطابق الذاكرة', 'title_en': 'Memory Flip',
      'desc_ar': 'طابق البطاقات سريعاً', 'desc_en': 'Match 8 pairs fast',
      'goal_ar': 'طابق الـ 8 أزواج كلها', 'goal_en': 'Match all 8 pairs',
      'asset': 'assets/games/game_memory_flip.html', 'min_seconds': 12, 'min_score': 1, 'accent': '#8B5CF6',
    },
    {
      'key': 'neon_snake', 'category': 'classic',
      'title_ar': 'ثعبان النيون', 'title_en': 'Neon Snake',
      'desc_ar': 'التهم الكرات المضيئة', 'desc_en': 'Collect glowing orbs',
      'goal_ar': 'التهم 8 كرات (80 نقطة)', 'goal_en': 'Eat 8 orbs (80 pts)',
      'asset': 'assets/games/game_neon_snake.html', 'min_seconds': 15, 'min_score': 30, 'accent': '#22C55E',
    },
    {
      'key': 'flappy_hop', 'category': 'reflex',
      'title_ar': 'القفز الطائر', 'title_en': 'Flappy Hop',
      'desc_ar': 'اعبر بين الأعمدة', 'desc_en': 'Glide through gates',
      'goal_ar': 'اعبر 8 أعمدة بنجاح', 'goal_en': 'Pass 8 gates cleanly',
      'asset': 'assets/games/game_flappy_hop.html', 'min_seconds': 15, 'min_score': 5, 'accent': '#0EA5E9',
    },
    {
      'key': 'block_tetris', 'category': 'puzzle',
      'title_ar': 'مكعبات نيشان', 'title_en': 'Block Drop',
      'desc_ar': 'رتّب القطع وأكمل الصفوف', 'desc_en': 'Clear falling lines',
      'goal_ar': 'اجمع 80 نقطة أو أكمل الصفوف', 'goal_en': 'Score 80 pts or clear lines',
      'asset': 'assets/games/game_block_tetris.html', 'min_seconds': 15, 'min_score': 20, 'accent': '#6366F1',
    },
    {
      'key': 'whack_spark', 'category': 'reflex',
      'title_ar': 'صائد الشرار', 'title_en': 'Whack Spark',
      'desc_ar': 'التقط البرق وتجنب القنابل', 'desc_en': 'Tap bolts, dodge bombs',
      'goal_ar': 'اجمع 100 نقطة من الشرارات', 'goal_en': 'Collect 100 pts',
      'asset': 'assets/games/game_whack_spark.html', 'min_seconds': 15, 'min_score': 30, 'accent': '#EAB308',
    },
    {
      'key': 'color_switch_tap', 'category': 'reflex',
      'title_ar': 'تطابق الألوان', 'title_en': 'Color Catch',
      'desc_ar': 'طابق لون القاعدة الساقطة', 'desc_en': 'Match orb colors',
      'goal_ar': 'التقط 10 كرات مطابقة', 'goal_en': 'Catch 10 matching orbs',
      'asset': 'assets/games/game_color_catch.html', 'min_seconds': 15, 'min_score': 30, 'accent': '#EC4899',
    },
    {
      'key': 'bubble_pop', 'category': 'puzzle',
      'title_ar': 'فقاعات الألوان', 'title_en': 'Bubble Pop',
      'desc_ar': 'فجّر الفقاعات المتشابهة', 'desc_en': 'Pop color groups',
      'goal_ar': 'فجّر الفقاعات حتى 100 نقطة', 'goal_en': 'Reach 100 pts popping',
      'asset': 'assets/games/game_bubble_pop.html', 'min_seconds': 15, 'min_score': 40, 'accent': '#06B6D4',
    },
    {
      'key': 'math_blitz', 'category': 'puzzle',
      'title_ar': 'سباق الحساب', 'title_en': 'Math Blitz',
      'desc_ar': 'حل المسائل بسرعة عالية', 'desc_en': 'Rapid math duel',
      'goal_ar': 'حل 8 مسائل حسابية صحيحة', 'goal_en': 'Solve 8 equations',
      'asset': 'assets/games/game_math_blitz.html', 'min_seconds': 15, 'min_score': 40, 'accent': '#14B8A6',
    },
    {
      'key': 'stack_tower', 'category': 'reflex',
      'title_ar': 'برج التوازن', 'title_en': 'Stack Tower',
      'desc_ar': 'أسقط الكتل بدقة مثالية', 'desc_en': 'Stack blocks cleanly',
      'goal_ar': 'ابنِ البرج حتى 8 طوابق', 'goal_en': 'Stack up to 8 floors',
      'asset': 'assets/games/game_stack_tower.html', 'min_seconds': 15, 'min_score': 40, 'accent': '#F97316',
    },
    {
      'key': 'space_blaster', 'category': 'arcade',
      'title_ar': 'مدافع الفضاء', 'title_en': 'Space Blaster',
      'desc_ar': 'دمّر أسراب النيازك', 'desc_en': 'Blast meteor waves',
      'goal_ar': 'دمّر 10 نيازك في الفضاء', 'goal_en': 'Destroy 10 meteors',
      'asset': 'assets/games/game_space_blaster.html', 'min_seconds': 15, 'min_score': 40, 'accent': '#38BDF8',
    },
    {
      'key': 'simon_echo', 'category': 'puzzle',
      'title_ar': 'صدى الأضواء', 'title_en': 'Signal Echo',
      'desc_ar': 'أعد تسلسل الألوان المضيئة', 'desc_en': 'Repeat light pattern',
      'goal_ar': 'أكمل 4 تسلسلات مضيئة', 'goal_en': 'Complete 4 sequences',
      'asset': 'assets/games/game_simon_echo.html', 'min_seconds': 15, 'min_score': 30, 'accent': '#A855F7',
    },
    {
      'key': 'tic_tac_pro', 'category': 'classic',
      'title_ar': 'تحدي X-O الذكي', 'title_en': 'Smart X vs O',
      'desc_ar': 'جولات سريعة ضد AI', 'desc_en': 'Tactical AI rounds',
      'goal_ar': 'اهزم AI أو اجمع 30 نقطة', 'goal_en': 'Score 30 pts vs AI',
      'asset': 'assets/games/game_tic_tac_pro.html', 'min_seconds': 12, 'min_score': 10, 'accent': '#F43F5E',
    },
    {
      'key': 'penalty_kick', 'category': 'classic',
      'title_ar': 'ركلات الترجيح', 'title_en': 'Penalty Pro',
      'desc_ar': 'سدد الأهداف وتجاوز الحارس', 'desc_en': 'Beat the keeper',
      'goal_ar': 'سجّل 5 أهداف في المرمى', 'goal_en': 'Score 5 goals',
      'asset': 'assets/games/game_penalty_kick.html', 'min_seconds': 15, 'min_score': 20, 'accent': '#16A34A',
    },
    {
      'key': 'air_pong', 'category': 'classic',
      'title_ar': 'تنس النيون', 'title_en': 'Neon Pong',
      'desc_ar': 'تحدي المضرب والسرعة', 'desc_en': 'Arcade paddle duel',
      'goal_ar': 'اجمع 60 نقطة قبل الخصم', 'goal_en': 'Reach 60 pts before AI',
      'asset': 'assets/games/game_air_pong.html', 'min_seconds': 15, 'min_score': 20, 'accent': '#2563EB',
    },
    {
      'key': 'fruit_slice', 'category': 'reflex',
      'title_ar': 'تقطيع الفواكه', 'title_en': 'Fruit Slash',
      'desc_ar': 'اقطع الفواكه واحذر القنابل', 'desc_en': 'Slice flying fruits',
      'goal_ar': 'قطّع 10 فواكه دون أخطاء', 'goal_en': 'Slice 10 fruits safely',
      'asset': 'assets/games/game_fruit_slice.html', 'min_seconds': 15, 'min_score': 30, 'accent': '#FB7185',
    },
    {
      'key': 'mines_safe', 'category': 'puzzle',
      'title_ar': 'كاسح الألغام', 'title_en': 'Safe Mines',
      'desc_ar': 'اكشف الخلايا الآمنة بذكاء', 'desc_en': 'Reveal safe squares',
      'goal_ar': 'اكشف 14 مربعاً آمناً', 'goal_en': 'Reveal 14 safe tiles',
      'asset': 'assets/games/game_mines_safe.html', 'min_seconds': 15, 'min_score': 25, 'accent': '#64748B',
    },
    {
      'key': 'tap_jump_runner', 'category': 'arcade',
      'title_ar': 'العدّاء القافز', 'title_en': 'Dash Runner',
      'desc_ar': 'اقفز فوق الأشواك واجمع الذهب', 'desc_en': 'Jump spikes & grab coins',
      'goal_ar': 'اجمع 100 نقطة بالركض', 'goal_en': 'Reach 100 pts dashing',
      'asset': 'assets/games/game_dash_runner.html', 'min_seconds': 15, 'min_score': 30, 'accent': '#D946EF',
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
    final defaultsByKey = {
      for (final g in _defaultGames) g['key'].toString(): g,
    };
    return rawGames.map((e) {
      final serverItem = Map<String, dynamic>.from(e as Map);
      final k = serverItem['key']?.toString() ?? '';
      final localItem = defaultsByKey[k];
      if (localItem == null) return serverItem;
      return {
        ...localItem,
        ...serverItem,
        'goal_ar': (serverItem['goal_ar'] ?? localItem['goal_ar']).toString(),
        'goal_en': (serverItem['goal_en'] ?? localItem['goal_en']).toString(),
      };
    }).toList();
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
          if (rawGames is List && rawGames.length >= _defaultGames.length) {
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

  String _categoryLabel(String cat, bool isAr) {
    switch (cat) {
      case 'arcade':
        return isAr ? 'أركيد' : 'Arcade';
      case 'puzzle':
        return isAr ? 'ذكاء' : 'Puzzle';
      case 'reflex':
        return isAr ? 'سرعة' : 'Reflex';
      case 'classic':
        return isAr ? 'كلاسيك' : 'Classic';
      default:
        return isAr ? 'تحدي' : 'Game';
    }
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

  void _showPointsGuideSheet(bool isDark, bool isAr) {
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final textCol = isDark ? Colors.white : AppColors.royalBlue;
    final mutedCol = isDark ? Colors.white70 : AppColors.lightTextMuted;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: isDark ? Colors.white12 : AppColors.lightBorder),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.auto_awesome_rounded, color: AppColors.gold, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAr ? 'نظام النقاط وفائدة الألعاب' : 'How Game Points & Rewards Work',
                        style: TextStyle(color: textCol, fontSize: 17, fontWeight: FontWeight.w900),
                      ),
                      Text(
                        isAr ? 'كل $_pointsPerUsd نقطة محفظة تساوي 1\$ رصيد شحن' : 'Every $_pointsPerUsd Wallet pts = \$1.00 Topup Value',
                        style: const TextStyle(color: AppColors.gold, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _guideStepTile(
              isDark: isDark,
              numLabel: '1',
              color: const Color(0xFF3B82F6),
              title: isAr ? 'نقاط المرحلة داخل اللعبة (هدف الفوز)' : 'Stage Score Inside Games (Mission Goal)',
              desc: isAr
                  ? 'الأرقام التي تجمعها أثناء اللعب (مثل 100 نقطة أو 5 أهداف) هي مقياس لإتمام هدف المرحلة فقط، وليست رصيداً مباشراً في محفظتك.'
                  : 'Scores earned inside a round (e.g., 100 pts or 5 goals) unlock the Reward Box — they measure stage completion rather than wallet balance.',
            ),
            const SizedBox(height: 10),
            _guideStepTile(
              isDark: isDark,
              numLabel: '2',
              color: AppColors.gold,
              title: isAr ? 'صندوق نيشان المضمون (+1 إلى +5 نقاط محفظة)' : 'Guaranteed Nishan Box (+1 to +5 Wallet Pts)',
              desc: isAr
                  ? 'بمجرد إنهاء هدف اللعبة، تفتح الصندوق لتكسب نقاط نيشان الحقيقية! وكل 5 صناديق تفتح «صندوق الكومبو الذهبي» بمكافأة مضاعفة (بحد أقصى $_maxDailyClaims صندوقاً يومياً).'
                  : 'Completing the stage goal unlocks a guaranteed Nishan Box! Every 5th claim upgrades to a Golden Combo Box (up to $_maxDailyClaims boxes/day).',
            ),
            const SizedBox(height: 10),
            _guideStepTile(
              isDark: isDark,
              numLabel: '3',
              color: const Color(0xFF10B981),
              title: isAr ? 'ما الفائدة من نقاط نيشان؟' : 'What Can You Do With Nishan Points?',
              desc: isAr
                  ? 'تُستخدم نقاط محفظتك مباشرة في متجر نيشان لشحن الألعاب (فري فاير، ببجي، عملات تيك توك، والبطاقات الرقمية) مجاناً! كل $_pointsPerUsd نقطة = 1 دولار.'
                  : 'Redeem your Wallet Points directly in the Nishan Store for Free Fire diamonds, PUBG UC, TikTok coins, and digital cards ($_pointsPerUsd pts = \$1.00).',
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const PurchaseBalanceScreen()),
                  );
                },
                icon: const Icon(Icons.shopping_bag_rounded, color: Colors.white),
                label: Text(
                  isAr ? 'استبدال أو شحن النقاط' : 'Top Up / Manage Balance',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: isDark ? AppColors.primary : AppColors.royalBlue,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: Text(
                isAr ? 'النظام شفاف 100% ومجاني بلا تذاكر' : '100% Free-to-Play • No Tickets Required',
                style: TextStyle(color: mutedCol, fontSize: 11.5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _guideStepTile({
    required bool isDark,
    required String numLabel,
    required Color color,
    required String title,
    required String desc,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkElevated.withValues(alpha: 0.7) : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              numLabel,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: isDark ? Colors.white : AppColors.royalBlue,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  desc,
                  style: TextStyle(
                    color: isDark ? Colors.white70 : AppColors.lightTextMuted,
                    fontSize: 11.8,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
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
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                physics: const BouncingScrollPhysics(),
                children: [
                  _buildVaultHeader(isDark, isAr, auth.user?.points ?? 0, remaining),
                  const SizedBox(height: 12),
                  _buildSystemFlowCard(isDark, isAr),
                  const SizedBox(height: 12),
                  if (!_adsSupportedCountry) ...[
                    _buildFunModeBanner(isDark, isAr),
                    const SizedBox(height: 12),
                  ],
                  _buildQuickActionsRow(isDark, isAr),
                  const SizedBox(height: 18),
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
                            isAr ? 'ميدان التحديات (${_games.length} لعبة)' : 'Nishan Arcade (${_games.length} Games)',
                            style: TextStyle(
                              color: isDark ? Colors.white : AppColors.royalBlue,
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.3)),
                        ),
                        child: Text(
                          isAr ? 'أوفلاين • بدون تذاكر' : 'Offline • Free',
                          style: const TextStyle(color: Color(0xFF10B981), fontSize: 11, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildSearchBar(isDark, isAr),
                  const SizedBox(height: 10),
                  _buildCategoryChips(isDark, isAr),
                  const SizedBox(height: 14),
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
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 0.72,
                      ),
                      itemBuilder: (_, idx) => _buildGameTile(filtered[idx], isDark, isAr),
                    ),
                ],
              ),
            ),
    );
  }

  Widget _buildVaultHeader(bool isDark, bool isAr, int totalPoints, int remaining) {
    final dollarWorth = (totalPoints / (_pointsPerUsd > 0 ? _pointsPerUsd : 2000)).toStringAsFixed(2);
    final activeStep = _isNextCombo ? 4 : _comboProgress;

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF021B4A), Color(0xFF0A347A)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.38), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF021B4A).withValues(alpha: isDark ? 0.55 : 0.25),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            top: -28,
            right: -24,
            child: Container(
              width: 110,
              height: 110,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.gold.withValues(alpha: 0.12),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        gradient: AppColors.primaryGradient,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.gold.withValues(alpha: 0.35),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAr ? 'محفظة نقاط نيشان' : 'Nishan Wallet Vault',
                            style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                '$totalPoints',
                                style: const TextStyle(color: Colors.white, fontSize: 27, fontWeight: FontWeight.w900),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                isAr ? 'نقطة' : 'pts',
                                style: const TextStyle(color: Color(0xFFFDE047), fontSize: 13, fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                          Text(
                            isAr ? 'تعادل تقريباً \$$dollarWorth للشحن' : 'Worth ≈ \$$dollarWorth in Store',
                            style: const TextStyle(color: Color(0xFF93C5FD), fontSize: 11.5, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                          ),
                          child: Column(
                            children: [
                              Text(
                                '$remaining / $_maxDailyClaims',
                                style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900),
                              ),
                              Text(
                                isAr ? 'صندوق اليوم' : 'Boxes left',
                                style: const TextStyle(color: Colors.white70, fontSize: 9.5),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        InkWell(
                          onTap: () => _showPointsGuideSheet(isDark, isAr),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.gold.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.help_outline_rounded, color: Color(0xFFFDE047), size: 13),
                                const SizedBox(width: 4),
                                Text(
                                  isAr ? 'كيف يعمل؟' : 'Guide',
                                  style: const TextStyle(color: Color(0xFFFDE047), fontSize: 10.5, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        _isNextCombo
                            ? (isAr ? '🌟 الصندوق القادم مضاعف (صندوق الكومبو الذهبي)!' : '🌟 Next Box: Golden Combo Multiplier!')
                            : (isAr
                                ? 'مسار الكومبو الذهبي ($_comboProgress من 5 صناديق)'
                                : 'Golden Combo Track ($_comboProgress of 5)'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 11.8, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFDE047).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        isAr ? '$_pointsPerUsd = 1\$' : '$_pointsPerUsd = \$1',
                        style: const TextStyle(color: Color(0xFFFDE047), fontSize: 11, fontWeight: FontWeight.w900),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _buildComboStepper(activeStep),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComboStepper(int completedCount) {
    return Row(
      children: List.generate(5, (i) {
        final isGolden = i == 4;
        final done = i < completedCount;
        final nextUp = i == completedCount;
        return Expanded(
          child: Row(
            children: [
              Expanded(
                child: Container(
                  height: 30,
                  decoration: BoxDecoration(
                    gradient: (done || (isGolden && _isNextCombo))
                        ? const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFFDE047)])
                        : null,
                    color: (done || (isGolden && _isNextCombo))
                        ? null
                        : Colors.white.withValues(alpha: nextUp ? 0.22 : 0.10),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isGolden
                          ? const Color(0xFFFDE047)
                          : (done ? Colors.transparent : Colors.white.withValues(alpha: 0.18)),
                    ),
                  ),
                  child: Center(
                    child: Icon(
                      isGolden
                          ? Icons.auto_awesome_rounded
                          : (done ? Icons.check_circle_rounded : Icons.card_giftcard_rounded),
                      size: 16,
                      color: (done || (isGolden && _isNextCombo))
                          ? const Color(0xFF0F172A)
                          : (isGolden ? const Color(0xFFFDE047) : Colors.white70),
                    ),
                  ),
                ),
              ),
              if (i < 4) const SizedBox(width: 6),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildSystemFlowCard(bool isDark, bool isAr) {
    final bg = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    return InkWell(
      onTap: () => _showPointsGuideSheet(isDark, isAr),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: border),
          boxShadow: [
            if (!isDark)
              BoxShadow(
                color: AppColors.royalBlue.withValues(alpha: 0.05),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
          ],
        ),
        child: Row(
          children: [
            _flowNode(
              isDark: isDark,
              icon: Icons.flag_rounded,
              color: const Color(0xFF3B82F6),
              title: isAr ? '1. حقّق الهدف' : '1. Hit Goal',
              sub: isAr ? 'نقاط المرحلة' : 'Stage target',
            ),
            Icon(
              isAr ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
              size: 18,
              color: isDark ? Colors.white38 : Colors.black26,
            ),
            _flowNode(
              isDark: isDark,
              icon: Icons.card_giftcard_rounded,
              color: AppColors.gold,
              title: isAr ? '2. افتح الصندوق' : '2. Open Box',
              sub: isAr ? '+1 إلى +5 محفظة' : '+1..+5 wallet',
            ),
            Icon(
              isAr ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
              size: 18,
              color: isDark ? Colors.white38 : Colors.black26,
            ),
            _flowNode(
              isDark: isDark,
              icon: Icons.bolt_rounded,
              color: const Color(0xFF10B981),
              title: isAr ? '3. اشحن مجاناً' : '3. Free Topup',
              sub: isAr ? '$_pointsPerUsd = 1\$' : '$_pointsPerUsd = \$1',
            ),
          ],
        ),
      ),
    );
  }

  Widget _flowNode({
    required bool isDark,
    required IconData icon,
    required Color color,
    required String title,
    required String sub,
  }) {
    return Expanded(
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 17),
          ),
          const SizedBox(height: 5),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isDark ? Colors.white : AppColors.royalBlue,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isDark ? Colors.white54 : AppColors.lightTextFaint,
              fontSize: 9.8,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFunModeBanner(bool isDark, bool isAr) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkElevated : Colors.orange.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.orange.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, color: Colors.orange, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isAr
                  ? 'وضع الترفيه مفعّل بمنطقتك — استمتع بالتحديات واكسب النقاط عبر المتجر.'
                  : 'Fun Mode active in your region — play freely and earn via Store.',
              style: TextStyle(color: isDark ? Colors.white70 : Colors.black87, fontSize: 11.8),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PurchaseBalanceScreen())),
            child: Text(isAr ? 'النقاط' : 'Points', style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionsRow(bool isDark, bool isAr) {
    final bg = isDark ? AppColors.darkSurface : Colors.white;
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
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.orange.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFFF97316), Color(0xFFEF4444)]),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.local_fire_department_rounded, color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr ? 'الاستريك اليومي' : 'Daily Streak',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isDark ? Colors.white : AppColors.royalBlue,
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                          ),
                        ),
                        Text(
                          isAr ? 'مكافآت يومية' : 'Daily bonus',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
        const SizedBox(width: 10),
        Expanded(
          child: InkWell(
            onTap: () => _showPointsGuideSheet(isDark, isAr),
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.gold.withValues(alpha: 0.38)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFD97706)]),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.menu_book_rounded, color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr ? 'دليل المكافآت' : 'Rewards Guide',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isDark ? Colors.white : AppColors.royalBlue,
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                          ),
                        ),
                        Text(
                          isAr ? 'فائدة النقاط' : 'Point benefits',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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

  Widget _buildSearchBar(bool isDark, bool isAr) {
    return TextField(
      controller: _searchController,
      onChanged: (v) => setState(() => _searchQuery = v),
      style: TextStyle(color: isDark ? Colors.white : AppColors.royalBlue, fontSize: 13.5),
      decoration: InputDecoration(
        hintText: isAr ? 'ابحث عن لعبة أو تحدي...' : 'Search games or goals...',
        hintStyle: TextStyle(color: isDark ? Colors.white54 : AppColors.lightTextFaint, fontSize: 13),
        prefixIcon: const Icon(Icons.search_rounded, size: 20),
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
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
      ),
    );
  }

  Widget _buildCategoryChips(bool isDark, bool isAr) {
    final cats = [
      {'id': 'all', 'ar': 'الكل (${_games.length})', 'en': 'All (${_games.length})', 'icon': Icons.apps_rounded},
      {'id': 'arcade', 'ar': 'أركيد', 'en': 'Arcade', 'icon': Icons.sports_esports_rounded},
      {'id': 'puzzle', 'ar': 'ذكاء وألغاز', 'en': 'Puzzle', 'icon': Icons.extension_rounded},
      {'id': 'reflex', 'ar': 'سرعة', 'en': 'Reflex', 'icon': Icons.bolt_rounded},
      {'id': 'classic', 'ar': 'كلاسيك', 'en': 'Classic', 'icon': Icons.emoji_events_rounded},
    ];
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: cats.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, idx) {
          final c = cats[idx];
          final id = c['id'] as String;
          final active = _selectedCategory == id;
          final activeBg = isDark ? AppColors.primary : AppColors.royalBlue;
          return ChoiceChip(
            avatar: Icon(
              c['icon'] as IconData,
              size: 15,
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
                fontSize: 12,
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
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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
    final goal = (isAr ? game['goal_ar'] : game['goal_en'])?.toString() ??
        (isAr ? game['desc_ar'] : game['desc_en'])?.toString() ??
        '';
    final category = _categoryLabel(game['category']?.toString() ?? 'arcade', isAr);

    return InkWell(
      onTap: () => _openGame(game),
      borderRadius: BorderRadius.circular(22),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: color.withValues(alpha: isDark ? 0.36 : 0.28), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: isDark ? 0.14 : 0.10),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(21),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Upper showcase strip with SVG Emblem & Category Pill
              Container(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      color.withValues(alpha: isDark ? 0.22 : 0.14),
                      color.withValues(alpha: 0.02),
                    ],
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GameEmblemBadge(gameKey: key, accentColor: color, size: 52),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        category,
                        style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isDark ? Colors.white : AppColors.royalBlue,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: isDark ? 0.12 : 0.08),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: color.withValues(alpha: 0.22)),
                            ),
                            child: Text(
                              '🎯 $goal',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isDark ? Colors.white70 : AppColors.royalBlue.withValues(alpha: 0.85),
                                fontSize: 10.8,
                                fontWeight: FontWeight.w700,
                                height: 1.25,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [color, color.withValues(alpha: 0.82)],
                          ),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: color.withValues(alpha: 0.25),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 17),
                            const SizedBox(width: 4),
                            Text(
                              isAr ? 'ابدأ التحدي' : 'Start Mission',
                              style: const TextStyle(color: Colors.white, fontSize: 11.8, fontWeight: FontWeight.w900),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

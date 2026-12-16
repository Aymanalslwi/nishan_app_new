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
  String _selectedCategory = 'all';
  String _searchQuery = '';
  List<Map<String, dynamic>> _games = _defaultGames;

  static const List<Map<String, dynamic>> _defaultGames = [
    {
      'key': '2048_rush', 'category': 'puzzle',
      'title_ar': 'تحدي 2048', 'title_en': '2048 Rush',
      'desc_ar': 'ادمج الأرقام المتشابهة', 'desc_en': 'Merge number tiles',
      'asset': 'assets/games/game_2048.html', 'min_seconds': 15, 'min_score': 48, 'accent': '#F59E0B',
    },
    {
      'key': 'brick_breaker', 'category': 'arcade',
      'title_ar': 'كاسر الطوب', 'title_en': 'Brick Breaker',
      'desc_ar': 'حطّم الكتل بالكرة', 'desc_en': 'Smash blocks fast',
      'asset': 'assets/games/game_brick_breaker.html', 'min_seconds': 15, 'min_score': 20, 'accent': '#3B82F6',
    },
    {
      'key': 'turbo_dodge', 'category': 'arcade',
      'title_ar': 'سباق التفادي', 'title_en': 'Turbo Dodge',
      'desc_ar': 'تجاوز الحواجز واجمع النجوم', 'desc_en': 'Dodge lane barriers',
      'asset': 'assets/games/game_turbo_dodge.html', 'min_seconds': 15, 'min_score': 15, 'accent': '#10B981',
    },
    {
      'key': 'memory_flip', 'category': 'puzzle',
      'title_ar': 'تطابق الذاكرة', 'title_en': 'Memory Flip',
      'desc_ar': 'طابق البطاقات سريعاً', 'desc_en': 'Match 8 pairs fast',
      'asset': 'assets/games/game_memory_flip.html', 'min_seconds': 12, 'min_score': 1, 'accent': '#8B5CF6',
    },
    {
      'key': 'neon_snake', 'category': 'classic',
      'title_ar': 'ثعبان النيون', 'title_en': 'Neon Snake',
      'desc_ar': 'التهم الكرات المضيئة', 'desc_en': 'Collect glowing orbs',
      'asset': 'assets/games/game_neon_snake.html', 'min_seconds': 15, 'min_score': 30, 'accent': '#22C55E',
    },
    {
      'key': 'flappy_hop', 'category': 'reflex',
      'title_ar': 'القفز الطائر', 'title_en': 'Flappy Hop',
      'desc_ar': 'اعبر بين الأعمدة', 'desc_en': 'Glide through gates',
      'asset': 'assets/games/game_flappy_hop.html', 'min_seconds': 15, 'min_score': 5, 'accent': '#0EA5E9',
    },
    {
      'key': 'block_tetris', 'category': 'puzzle',
      'title_ar': 'مكعبات نيشان', 'title_en': 'Block Drop',
      'desc_ar': 'رتّب القطع وأكمل الصفوف', 'desc_en': 'Clear falling lines',
      'asset': 'assets/games/game_block_tetris.html', 'min_seconds': 15, 'min_score': 20, 'accent': '#6366F1',
    },
    {
      'key': 'whack_spark', 'category': 'reflex',
      'title_ar': 'صائد الشرار', 'title_en': 'Whack Spark',
      'desc_ar': 'التقط البرق وتجنب القنابل', 'desc_en': 'Tap bolts, dodge bombs',
      'asset': 'assets/games/game_whack_spark.html', 'min_seconds': 15, 'min_score': 30, 'accent': '#EAB308',
    },
    {
      'key': 'color_switch_tap', 'category': 'reflex',
      'title_ar': 'تطابق الألوان', 'title_en': 'Color Catch',
      'desc_ar': 'طابق لون القاعدة الساقطة', 'desc_en': 'Match orb colors',
      'asset': 'assets/games/game_color_catch.html', 'min_seconds': 15, 'min_score': 30, 'accent': '#EC4899',
    },
    {
      'key': 'bubble_pop', 'category': 'puzzle',
      'title_ar': 'فقاعات الألوان', 'title_en': 'Bubble Pop',
      'desc_ar': 'فجّر الفقاعات المتشابهة', 'desc_en': 'Pop color groups',
      'asset': 'assets/games/game_bubble_pop.html', 'min_seconds': 15, 'min_score': 40, 'accent': '#06B6D4',
    },
    {
      'key': 'math_blitz', 'category': 'puzzle',
      'title_ar': 'سباق الحساب', 'title_en': 'Math Blitz',
      'desc_ar': 'حل المسائل بسرعة عالية', 'desc_en': 'Rapid math duel',
      'asset': 'assets/games/game_math_blitz.html', 'min_seconds': 15, 'min_score': 40, 'accent': '#14B8A6',
    },
    {
      'key': 'stack_tower', 'category': 'reflex',
      'title_ar': 'برج التوازن', 'title_en': 'Stack Tower',
      'desc_ar': 'ابنِ البرج بدقة مثالية', 'desc_en': 'Stack blocks cleanly',
      'asset': 'assets/games/game_stack_tower.html', 'min_seconds': 15, 'min_score': 40, 'accent': '#F97316',
    },
    {
      'key': 'space_blaster', 'category': 'arcade',
      'title_ar': 'مدافع الفضاء', 'title_en': 'Space Blaster',
      'desc_ar': 'دمّر أسراب النيازك', 'desc_en': 'Blast meteor waves',
      'asset': 'assets/games/game_space_blaster.html', 'min_seconds': 15, 'min_score': 40, 'accent': '#38BDF8',
    },
    {
      'key': 'simon_echo', 'category': 'puzzle',
      'title_ar': 'صدى الأضواء', 'title_en': 'Signal Echo',
      'desc_ar': 'أعد تسلسل الألوان المضيئة', 'desc_en': 'Repeat light pattern',
      'asset': 'assets/games/game_simon_echo.html', 'min_seconds': 15, 'min_score': 30, 'accent': '#A855F7',
    },
    {
      'key': 'tic_tac_pro', 'category': 'classic',
      'title_ar': 'تحدي X-O الذكي', 'title_en': 'Smart X vs O',
      'desc_ar': 'جولات سريعة ضد AI', 'desc_en': 'Tactical AI rounds',
      'asset': 'assets/games/game_tic_tac_pro.html', 'min_seconds': 12, 'min_score': 10, 'accent': '#F43F5E',
    },
    {
      'key': 'penalty_kick', 'category': 'classic',
      'title_ar': 'ركلات الترجيح', 'title_en': 'Penalty Pro',
      'desc_ar': 'سدد الأهداف وتجاوز الحارس', 'desc_en': 'Beat the keeper',
      'asset': 'assets/games/game_penalty_kick.html', 'min_seconds': 15, 'min_score': 20, 'accent': '#16A34A',
    },
    {
      'key': 'air_pong', 'category': 'classic',
      'title_ar': 'تنس النيون', 'title_en': 'Neon Pong',
      'desc_ar': 'تحدي المضرب والسرعة', 'desc_en': 'Arcade paddle duel',
      'asset': 'assets/games/game_air_pong.html', 'min_seconds': 15, 'min_score': 20, 'accent': '#2563EB',
    },
    {
      'key': 'fruit_slice', 'category': 'reflex',
      'title_ar': 'تقطيع الفواكه', 'title_en': 'Fruit Slash',
      'desc_ar': 'اقطع الفواكه واحذر القنابل', 'desc_en': 'Slice flying fruits',
      'asset': 'assets/games/game_fruit_slice.html', 'min_seconds': 15, 'min_score': 30, 'accent': '#FB7185',
    },
    {
      'key': 'mines_safe', 'category': 'puzzle',
      'title_ar': 'كاسح الألغام', 'title_en': 'Safe Mines',
      'desc_ar': 'اكشف الخلايا الآمنة بذكاء', 'desc_en': 'Reveal safe squares',
      'asset': 'assets/games/game_mines_safe.html', 'min_seconds': 15, 'min_score': 25, 'accent': '#64748B',
    },
    {
      'key': 'tap_jump_runner', 'category': 'arcade',
      'title_ar': 'العدّاء القافز', 'title_en': 'Dash Runner',
      'desc_ar': 'اقفز فوق الأشواك واجمع الذهب', 'desc_en': 'Jump spikes & grab coins',
      'asset': 'assets/games/game_dash_runner.html', 'min_seconds': 15, 'min_score': 30, 'accent': '#D946EF',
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
          if (rawGames is List && rawGames.length >= _defaultGames.length) {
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
      case 'neon_snake':
        return Icons.route_rounded;
      case 'flappy_hop':
        return Icons.flutter_dash_rounded;
      case 'block_tetris':
        return Icons.extension_rounded;
      case 'whack_spark':
        return Icons.bolt_rounded;
      case 'color_switch_tap':
        return Icons.palette_rounded;
      case 'bubble_pop':
        return Icons.bubble_chart_rounded;
      case 'math_blitz':
        return Icons.calculate_rounded;
      case 'stack_tower':
        return Icons.layers_rounded;
      case 'space_blaster':
        return Icons.rocket_launch_rounded;
      case 'simon_echo':
        return Icons.lightbulb_rounded;
      case 'tic_tac_pro':
        return Icons.tag_rounded;
      case 'penalty_kick':
        return Icons.sports_soccer_rounded;
      case 'air_pong':
        return Icons.sports_tennis_rounded;
      case 'fruit_slice':
        return Icons.content_cut_rounded;
      case 'mines_safe':
        return Icons.flag_rounded;
      case 'tap_jump_runner':
        return Icons.directions_run_rounded;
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

  List<Map<String, dynamic>> get _filteredGames {
    final q = _searchQuery.trim().toLowerCase();
    return _games.where((g) {
      final catOk = _selectedCategory == 'all' || (g['category']?.toString() ?? 'arcade') == _selectedCategory;
      if (!catOk) return false;
      if (q.isEmpty) return true;
      final ar = (g['title_ar'] ?? '').toString().toLowerCase();
      final en = (g['title_en'] ?? '').toString().toLowerCase();
      return ar.contains(q) || en.contains(q);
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
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 32),
                physics: const BouncingScrollPhysics(),
                children: [
                  _buildVaultHeader(isDark, isAr, auth.user?.points ?? 0, remaining),
                  const SizedBox(height: 14),
                  if (!_adsSupportedCountry) ...[
                    _buildFunModeBanner(isDark, isAr),
                    const SizedBox(height: 14),
                  ],
                  _buildQuickActionsRow(isDark, isAr),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isAr ? 'ألعاب نيشان (${_games.length} لعبة)' : 'Nishan Arcade (${_games.length} Games)',
                        style: TextStyle(
                          color: isDark ? Colors.white : AppColors.darkSurface,
                          fontSize: 18,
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
                          isAr ? 'مجانية • بلا إنترنت' : 'Free • Offline',
                          style: const TextStyle(color: Colors.green, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildSearchBar(isDark, isAr),
                  const SizedBox(height: 10),
                  _buildCategoryChips(isDark, isAr),
                  const SizedBox(height: 14),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: filtered.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 0.92,
                    ),
                    itemBuilder: (_, idx) => _buildGameTile(filtered[idx], isDark, isAr),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildSearchBar(bool isDark, bool isAr) {
    return TextField(
      onChanged: (v) => setState(() => _searchQuery = v),
      style: TextStyle(color: isDark ? Colors.white : Colors.black87, fontSize: 13.5),
      decoration: InputDecoration(
        hintText: isAr ? 'ابحث عن لعبة...' : 'Search games...',
        hintStyle: TextStyle(color: isDark ? Colors.white54 : Colors.black45, fontSize: 13),
        prefixIcon: const Icon(Icons.search_rounded, size: 20),
        filled: true,
        fillColor: isDark ? AppColors.darkElevated : Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: isDark ? Colors.white12 : Colors.black12),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: isDark ? Colors.white12 : Colors.black12),
        ),
      ),
    );
  }

  Widget _buildCategoryChips(bool isDark, bool isAr) {
    final cats = [
      {'id': 'all', 'ar': 'الكل (${_games.length})', 'en': 'All (${_games.length})'},
      {'id': 'arcade', 'ar': 'أركيد وسرعة', 'en': 'Arcade'},
      {'id': 'puzzle', 'ar': 'ذكاء وألغاز', 'en': 'Puzzle'},
      {'id': 'reflex', 'ar': 'مهارة وتحدي', 'en': 'Reflex'},
      {'id': 'classic', 'ar': 'كلاسيك ورياضة', 'en': 'Classic'},
    ];
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: cats.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, idx) {
          final c = cats[idx];
          final active = _selectedCategory == c['id'];
          return ChoiceChip(
            label: Text(
              isAr ? c['ar']! : c['en']!,
              style: TextStyle(
                color: active ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
            selected: active,
            selectedColor: isDark ? AppColors.primary : AppColors.royalBlue,
            backgroundColor: isDark ? AppColors.darkElevated : Colors.white,
            onSelected: (_) => setState(() => _selectedCategory = c['id']!),
          );
        },
      ),
    );
  }

  Widget _buildVaultHeader(bool isDark, bool isAr, int totalPoints, int remaining) {
    return Container(
      padding: const EdgeInsets.all(20),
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
                    style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900),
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
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _isNextCombo
                    ? (isAr ? '🌟 الصندوق القادم: صندوق الكومبو الذهبي!' : '🌟 Next: Golden Combo Box!')
                    : (isAr
                        ? 'تقدم صندوق الكومبو الذهبي ($_comboProgress / 5)'
                        : 'Golden Combo Progress ($_comboProgress / 5)'),
                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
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
          const Icon(Icons.info_outline_rounded, color: Colors.orange, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isAr
                  ? 'وضع الترفيه مفعّل بمنطقتك — استمتع باللعب واكسب النقاط عبر المتجر والباقات.'
                  : 'Fun Mode active in your region — play freely and earn loyalty points via Store packs.',
              style: TextStyle(color: isDark ? Colors.white70 : Colors.black87, fontSize: 12),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PurchaseBalanceScreen())),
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
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkElevated : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.local_fire_department_rounded, color: Colors.orange, size: 24),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(isAr ? 'الاستريك اليومي' : 'Daily Streak', style: TextStyle(color: isDark ? Colors.white : Colors.black87, fontWeight: FontWeight.bold, fontSize: 13)),
                        Text(isAr ? 'نقاط متصاعدة' : 'Daily points', style: TextStyle(color: isDark ? Colors.white60 : Colors.black54, fontSize: 11)),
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
            onTap: () {
              AppNotifications.showInfo(context, isAr ? 'ترقبوا بطولات نيشان بجوائز كبرى قريباً!' : 'Nishan tournaments coming soon!');
            },
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkElevated : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFFFD700).withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.emoji_events_rounded, color: Color(0xFFFFD700), size: 24),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(isAr ? 'مسابقات نيشان' : 'Tournaments', style: TextStyle(color: isDark ? Colors.white : Colors.black87, fontWeight: FontWeight.bold, fontSize: 13)),
                        Text(isAr ? 'قريباً جوائز' : 'Grand prizes', style: TextStyle(color: isDark ? Colors.white60 : Colors.black54, fontSize: 11)),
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

  Widget _buildGameTile(Map<String, dynamic> game, bool isDark, bool isAr) {
    final key = game['key']?.toString() ?? '2048_rush';
    final color = _parseColor(game['accent']?.toString());
    final title = (isAr ? game['title_ar'] : game['title_en'])?.toString() ?? key;
    final desc = (isAr ? game['desc_ar'] : game['desc_en'])?.toString() ?? '';

    return InkWell(
      onTap: () => _openGame(game),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkElevated : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.28)),
          boxShadow: [
            BoxShadow(color: color.withValues(alpha: 0.08), blurRadius: 14, offset: const Offset(0, 6)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(_iconForGame(key), color: color, size: 26),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    isAr ? 'العب' : 'Play',
                    style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isDark ? Colors.white : AppColors.darkSurface,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  desc,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isDark ? Colors.white60 : Colors.black54,
                    fontSize: 11.5,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

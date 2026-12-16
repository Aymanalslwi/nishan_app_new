import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';
import '../utils/ad_helper.dart';
import '../utils/app_theme.dart';
import '../utils/notifications.dart';
import '../widgets/rewards/game_emblems.dart';
import 'web_game_screen.dart';

class RewardsScreen extends StatefulWidget {
  const RewardsScreen({super.key});

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _isLoading = true;
  bool _isClaimingBonus = false;
  int _dailyClaims = 0;
  int _maxDailyClaims = 20;
  int _comboProgress = 0;
  bool _isNextCombo = false;
  bool _bonus20Unlocked = false;
  bool _bonus20Claimed = false;
  bool _adsSupportedCountry = true;
  String _selectedCategory = 'all';
  String _searchQuery = '';
  List<Map<String, dynamic>> _games = _defaultGames;

  static const List<Map<String, dynamic>> _defaultGames = [
    {
      'key': 'chess_blitz', 'category': 'classic',
      'title_ar': 'الشطرنج السريع', 'title_en': 'Blitz Chess',
      'desc_ar': 'تفوّق بقيمة القطع المأسورة أو كش مات', 'desc_en': 'Out-capture AI before timeout',
      'goal_ar': 'تفوّق بالقطع (60-90ث)', 'goal_en': 'Rapid chess (60-90s)',
      'asset': 'assets/games/game_chess_blitz.html', 'min_seconds': 15, 'min_score': 5, 'accent': '#10B981',
    },
    {
      'key': 'billiards_pro', 'category': 'classic',
      'title_ar': 'بلياردو نيشان', 'title_en': 'Pro Billiards',
      'desc_ar': 'صوّب بالعصا وأدخل الكرات قبل نفاد الضربات', 'desc_en': 'Cue shot angles & pocket balls',
      'goal_ar': 'أدخل 4-6 كرات بالضربات', 'goal_en': 'Pocket 4-6 balls',
      'asset': 'assets/games/game_billiards_pro.html', 'min_seconds': 12, 'min_score': 4, 'accent': '#059669',
    },
    {
      'key': 'carrom_king', 'category': 'classic',
      'title_ar': 'كيرم نيشان', 'title_en': 'Royal Carrom',
      'desc_ar': 'حرّك المضرب وأدخل الأقراص والملكة', 'desc_en': 'Flick striker & pocket Queen',
      'goal_ar': 'اجمع النقاط ضمن الضربات', 'goal_en': 'Hit carrom target score',
      'asset': 'assets/games/game_carrom_king.html', 'min_seconds': 12, 'min_score': 15, 'accent': '#EA580C',
    },
    {
      'key': 'archery_pro', 'category': 'reflex',
      'title_ar': 'رماية السهام', 'title_en': 'Bullseye Archery',
      'desc_ar': 'واجه الرياح وصوّب نحو الهدف المتحرك', 'desc_en': 'Compensate wind on targets',
      'goal_ar': 'احصد 45-75 نقطة بالأسهم', 'goal_en': 'Score 45-75 with arrows',
      'asset': 'assets/games/game_archery_pro.html', 'min_seconds': 12, 'min_score': 35, 'accent': '#E11D48',
    },
    {
      'key': '2048_rush', 'category': 'puzzle',
      'title_ar': 'تحدي 2048', 'title_en': '2048 Rush',
      'desc_ar': 'ادمج الأرقام قبل نفاد الحركات', 'desc_en': 'Merge tiles within move cap',
      'goal_ar': 'صل لـ 64/128 قبل نفاد الحركات', 'goal_en': 'Reach 64/128 inside moves',
      'asset': 'assets/games/game_2048.html', 'min_seconds': 15, 'min_score': 40, 'accent': '#F59E0B',
    },
    {
      'key': 'brick_breaker', 'category': 'arcade',
      'title_ar': 'كاسر الطوب', 'title_en': 'Brick Breaker',
      'desc_ar': 'حطّم الطوب المدرّع بالكرة السريعة', 'desc_en': 'Smash armored multi-hit bricks',
      'goal_ar': 'حطّم 16-24 طوبة بقلبين', 'goal_en': 'Break 16-24 bricks',
      'asset': 'assets/games/game_brick_breaker.html', 'min_seconds': 15, 'min_score': 20, 'accent': '#3B82F6',
    },
    {
      'key': 'turbo_dodge', 'category': 'arcade',
      'title_ar': 'سباق التفادي', 'title_en': 'Turbo Dodge',
      'desc_ar': 'اصمد واجمع النجوم بين الحواجز', 'desc_en': 'Survive speed & grab stars',
      'goal_ar': 'صمود 22-30ث + جمع النجوم', 'goal_en': 'Survive + collect stars',
      'asset': 'assets/games/game_turbo_dodge.html', 'min_seconds': 18, 'min_score': 12, 'accent': '#10B981',
    },
    {
      'key': 'memory_flip', 'category': 'puzzle',
      'title_ar': 'تطابق الذاكرة', 'title_en': 'Memory Flip',
      'desc_ar': 'طابق كل الأزواج ضمن الوقت والحركات', 'desc_en': 'Match pairs under time & moves',
      'goal_ar': 'طابق 8 أزواج بالمهلة', 'goal_en': 'Match 8 pairs under cap',
      'asset': 'assets/games/game_memory_flip.html', 'min_seconds': 12, 'min_score': 1, 'accent': '#8B5CF6',
    },
    {
      'key': 'neon_snake', 'category': 'classic',
      'title_ar': 'ثعبان النيون', 'title_en': 'Neon Snake',
      'desc_ar': 'التهم الكرات وتجنب الحواجز الحمراء', 'desc_en': 'Eat orbs & avoid walls',
      'goal_ar': 'التهم 9-15 كرة مضيئة', 'goal_en': 'Eat 9-15 glowing orbs',
      'asset': 'assets/games/game_neon_snake.html', 'min_seconds': 12, 'min_score': 30, 'accent': '#22C55E',
    },
    {
      'key': 'flappy_hop', 'category': 'reflex',
      'title_ar': 'القفز الطائر', 'title_en': 'Flappy Hop',
      'desc_ar': 'اعبر بين الأعمدة الضيقة بتحكم دقيق', 'desc_en': 'Thread tight pillars cleanly',
      'goal_ar': 'اعبر 4 / 8 / 12 عموداً', 'goal_en': 'Pass 4 / 8 / 12 gates',
      'asset': 'assets/games/game_flappy_hop.html', 'min_seconds': 10, 'min_score': 4, 'accent': '#0EA5E9',
    },
    {
      'key': 'block_tetris', 'category': 'puzzle',
      'title_ar': 'مكعبات نيشان', 'title_en': 'Block Drop',
      'desc_ar': 'رتّب القطع وأكمل صفوفاً أفقية كاملة', 'desc_en': 'Clear full horizontal rows',
      'goal_ar': 'أكمل 3 / 4 / 5 صفوف', 'goal_en': 'Clear 3 / 4 / 5 rows',
      'asset': 'assets/games/game_block_tetris.html', 'min_seconds': 15, 'min_score': 3, 'accent': '#6366F1',
    },
    {
      'key': 'whack_spark', 'category': 'reflex',
      'title_ar': 'صائد الشرار', 'title_en': 'Whack Spark',
      'desc_ar': 'التقط الشرار بسرعة قبل انتهاء المؤقت', 'desc_en': 'Beat score before timer',
      'goal_ar': 'اجمع النقاط قبل المؤقت', 'goal_en': 'Beat score before timeout',
      'asset': 'assets/games/game_whack_spark.html', 'min_seconds': 15, 'min_score': 40, 'accent': '#EAB308',
    },
    {
      'key': 'color_switch_tap', 'category': 'reflex',
      'title_ar': 'تطابق الألوان', 'title_en': 'Color Catch',
      'desc_ar': 'طابق الألوان المتساقطة بسرعة عالية', 'desc_en': 'Match rapid falling orbs',
      'goal_ar': 'التقط 12-20 كرة مطابقة', 'goal_en': 'Catch 12-20 orbs',
      'asset': 'assets/games/game_color_catch.html', 'min_seconds': 15, 'min_score': 40, 'accent': '#EC4899',
    },
    {
      'key': 'bubble_pop', 'category': 'puzzle',
      'title_ar': 'فقاعات الألوان', 'title_en': 'Bubble Pop',
      'desc_ar': 'فجّر المجموعات الكبيرة قبل نفاد النقرات', 'desc_en': 'Pop big groups in limited taps',
      'goal_ar': 'حقق الهدف ضمن النقرات', 'goal_en': 'Score inside tap limit',
      'asset': 'assets/games/game_bubble_pop.html', 'min_seconds': 12, 'min_score': 40, 'accent': '#06B6D4',
    },
    {
      'key': 'math_blitz', 'category': 'puzzle',
      'title_ar': 'سباق الحساب', 'title_en': 'Math Blitz',
      'desc_ar': 'احسب المعادلات بسرعة خلال 6ث للسؤال', 'desc_en': 'Timed 6s math challenges',
      'goal_ar': 'حل 9-13 مسألة ذكية', 'goal_en': 'Solve 9-13 equations',
      'asset': 'assets/games/game_math_blitz.html', 'min_seconds': 12, 'min_score': 40, 'accent': '#14B8A6',
    },
    {
      'key': 'stack_tower', 'category': 'reflex',
      'title_ar': 'برج التوازن', 'title_en': 'Stack Tower',
      'desc_ar': 'أسقط الكتل بدقة نحو القمة المحددة', 'desc_en': 'Stack floors to summit height',
      'goal_ar': 'ابنِ 8 / 10 / 12 طابقاً', 'goal_en': 'Build 8 / 10 / 12 floors',
      'asset': 'assets/games/game_stack_tower.html', 'min_seconds': 12, 'min_score': 40, 'accent': '#F97316',
    },
    {
      'key': 'space_blaster', 'category': 'arcade',
      'title_ar': 'مدافع الفضاء', 'title_en': 'Space Blaster',
      'desc_ar': 'دمّر النيازك المدرّعة بدرعين فقط', 'desc_en': 'Blast armored meteor waves',
      'goal_ar': 'دمّر 14-22 نيزكاً', 'goal_en': 'Destroy 14-22 meteors',
      'asset': 'assets/games/game_space_blaster.html', 'min_seconds': 15, 'min_score': 40, 'accent': '#38BDF8',
    },
    {
      'key': 'simon_echo', 'category': 'puzzle',
      'title_ar': 'صدى الأضواء', 'title_en': 'Signal Echo',
      'desc_ar': 'أعد تسلسل الألوان دون أي خطأ', 'desc_en': 'Repeat patterns error-free',
      'goal_ar': 'أكمل 4 / 5 / 6 تسلسلات', 'goal_en': 'Clear 4 / 5 / 6 patterns',
      'asset': 'assets/games/game_simon_echo.html', 'min_seconds': 15, 'min_score': 30, 'accent': '#A855F7',
    },
    {
      'key': 'tic_tac_pro', 'category': 'classic',
      'title_ar': 'تحدي X-O الذكي', 'title_en': 'Smart X vs O',
      'desc_ar': 'تغلب على AI التكتيكي في جولات حاسمة', 'desc_en': 'Outsmart tactical AI rounds',
      'goal_ar': 'انتصر 2-3 مرات على AI', 'goal_en': 'Win 2-3 rounds vs AI',
      'asset': 'assets/games/game_tic_tac_pro.html', 'min_seconds': 12, 'min_score': 20, 'accent': '#F43F5E',
    },
    {
      'key': 'penalty_kick', 'category': 'classic',
      'title_ar': 'ركلات الترجيح', 'title_en': 'Penalty Pro',
      'desc_ar': 'سجّل الأهداف قبل نفاد الركلات المحدودة', 'desc_en': 'Score goals in limited kicks',
      'goal_ar': 'سجّل 4-6 أهداف من الركلات', 'goal_en': 'Score 4-6 penalty goals',
      'asset': 'assets/games/game_penalty_kick.html', 'min_seconds': 12, 'min_score': 30, 'accent': '#16A34A',
    },
    {
      'key': 'air_pong', 'category': 'classic',
      'title_ar': 'تنس النيون', 'title_en': 'Neon Pong',
      'desc_ar': 'مواجهة أهداف حقيقية ضد الخصم السريع', 'desc_en': 'Real goal match vs fast AI',
      'goal_ar': 'سجّل 4 / 5 / 6 أهداف', 'goal_en': 'Score 4 / 5 / 6 goals',
      'asset': 'assets/games/game_air_pong.html', 'min_seconds': 15, 'min_score': 20, 'accent': '#2563EB',
    },
    {
      'key': 'fruit_slice', 'category': 'reflex',
      'title_ar': 'تقطيع الفواكه', 'title_en': 'Fruit Slash',
      'desc_ar': 'قطّع الفواكه بالوقت المحدد واحذر القنابل', 'desc_en': 'Slice target fruits in time',
      'goal_ar': 'قطّع 13-20 فاكهة بالوقت', 'goal_en': 'Slice 13-20 fruits on timer',
      'asset': 'assets/games/game_fruit_slice.html', 'min_seconds': 15, 'min_score': 40, 'accent': '#FB7185',
    },
    {
      'key': 'mines_safe', 'category': 'puzzle',
      'title_ar': 'كاسح الألغام', 'title_en': 'Safe Mines',
      'desc_ar': 'اكشف الخلايا الآمنة بين 7 ألغام مخفية', 'desc_en': 'Solve dense 7-mine field',
      'goal_ar': 'اكشف 16-24 مربعاً آمناً', 'goal_en': 'Reveal 16-24 safe tiles',
      'asset': 'assets/games/game_mines_safe.html', 'min_seconds': 15, 'min_score': 30, 'accent': '#64748B',
    },
    {
      'key': 'tap_jump_runner', 'category': 'arcade',
      'title_ar': 'العدّاء القافز', 'title_en': 'Dash Runner',
      'desc_ar': 'اصمد للمدة واجمع العملات فوق الأشواك', 'desc_en': 'Survive timer & collect coins',
      'goal_ar': 'صمود 22-30ث + جمع عملات', 'goal_en': 'Survive + collect coins',
      'asset': 'assets/games/game_dash_runner.html', 'min_seconds': 18, 'min_score': 30, 'accent': '#D946EF',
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
    final seen = <String>{};
    final merged = <Map<String, dynamic>>[];

    // Prioritize our curated order from _defaultGames first so newly added games appear cleanly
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
    if (mounted) {
      if (res['status'] == 'success') {
        final rawGames = res['games'];
        setState(() {
          _dailyClaims = (res['daily_claims'] ?? 0) as int;
          _maxDailyClaims = (res['max_daily_claims'] ?? 20) as int;
          _comboProgress = (res['combo_progress'] ?? 0) as int;
          _isNextCombo = res['is_next_combo'] == true;
          _bonus20Unlocked = res['bonus_20_unlocked'] == true;
          _bonus20Claimed = res['bonus_20_claimed'] == true;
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

  Future<void> _claimAdFreeBonusBox() async {
    if (_isClaimingBonus) return;
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final token = auth.token;
    if (token == null || auth.isGuest) return;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';

    setState(() => _isClaimingBonus = true);
    final res = await ApiService.claimDaily20Bonus(token);
    if (!mounted) return;
    setState(() => _isClaimingBonus = false);

    if (res['status'] == 'success') {
      final pts = (res['points_won'] ?? 3) as int;
      await auth.refreshProfile();
      await _loadRewardsStatus();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) {
          final isDark = Provider.of<ThemeProvider>(ctx, listen: false).isDark;
          return AlertDialog(
            backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            title: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.card_giftcard_rounded, color: AppColors.gold, size: 28),
                const SizedBox(width: 8),
                Text(
                  isAr ? 'صندوق الهدية المجاني!' : 'Bonus Gift Box Opened!',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '+$pts ${isAr ? 'نقطة' : 'pts'}',
                  style: const TextStyle(color: AppColors.gold, fontSize: 38, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 8),
                Text(
                  isAr
                      ? 'هدية إكمال الـ 20 صندوقاً اليومية (بدون إعلان).'
                      : 'Ad-free milestone gift for completing 20 daily boxes!',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: isDark ? Colors.white70 : Colors.black54, fontSize: 13),
                ),
              ],
            ),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.gold,
                  foregroundColor: const Color(0xFF0F172A),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(isAr ? 'تم' : 'Awesome', style: const TextStyle(fontWeight: FontWeight.w900)),
              ),
            ],
          );
        },
      );
    } else {
      AppNotifications.showError(
        context,
        res['message']?.toString() ?? (isAr ? 'تعذر استلام الهدية الآن.' : 'Could not claim bonus.'),
      );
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
                  _buildDaily20GiftCard(isDark, isAr),
                  if (!_adsSupportedCountry) ...[
                    const SizedBox(height: 12),
                    _buildFunModeBanner(isDark, isAr),
                  ],
                  const SizedBox(height: 16),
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
                          isAr ? 'أوفلاين • لعب مباشر' : 'Offline • Direct Play',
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
                        childAspectRatio: 0.78,
                      ),
                      itemBuilder: (_, idx) => _buildGameTile(filtered[idx], isDark, isAr),
                    ),
                ],
              ),
            ),
    );
  }

  Widget _buildVaultHeader(bool isDark, bool isAr, int totalPoints, int remaining) {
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
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(11),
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
                            isAr ? 'رصيد نقاطك' : 'Your Points Balance',
                            style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                '$totalPoints',
                                style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                isAr ? 'نقطة' : 'pts',
                                style: const TextStyle(color: Color(0xFFFDE047), fontSize: 13.5, fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                      ),
                      child: Column(
                        children: [
                          Text(
                            '$remaining / $_maxDailyClaims',
                            style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900),
                          ),
                          Text(
                            isAr ? 'صندوق اليوم' : 'Boxes left',
                            style: const TextStyle(color: Colors.white70, fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  _isNextCombo
                      ? (isAr ? '🌟 الصندوق القادم: صندوق الكومبو الذهبي!' : '🌟 Next Box: Golden Combo Box!')
                      : (isAr
                          ? 'مسار الكومبو الذهبي ($_comboProgress من 5 صناديق)'
                          : 'Golden Combo Track ($_comboProgress of 5)'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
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

  Widget _buildDaily20GiftCard(bool isDark, bool isAr) {
    final bg = isDark ? AppColors.darkSurface : Colors.white;
    final progress = (_dailyClaims / (_maxDailyClaims > 0 ? _maxDailyClaims : 20)).clamp(0.0, 1.0);
    final unlocked = _bonus20Unlocked;
    final claimed = _bonus20Claimed;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: unlocked
              ? AppColors.gold
              : (claimed ? const Color(0xFF10B981).withValues(alpha: 0.45) : (isDark ? AppColors.darkBorder : AppColors.lightBorder)),
          width: unlocked ? 1.5 : 1.0,
        ),
        boxShadow: [
          if (unlocked)
            BoxShadow(color: AppColors.gold.withValues(alpha: 0.22), blurRadius: 14, offset: const Offset(0, 4)),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              gradient: unlocked
                  ? AppColors.primaryGradient
                  : (claimed
                      ? const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)])
                      : LinearGradient(colors: [Colors.amber.withValues(alpha: 0.22), Colors.amber.withValues(alpha: 0.1)])),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              claimed ? Icons.verified_rounded : Icons.redeem_rounded,
              color: (unlocked || claimed) ? Colors.white : AppColors.gold,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  claimed
                      ? (isAr ? 'تم استلام صندوق الهدية اليومي!' : 'Daily Bonus Gift Claimed!')
                      : unlocked
                          ? (isAr ? '🎁 صندوق الهدية جاهز (بدون إعلان!)' : '🎁 Ad-Free Bonus Gift Unlocked!')
                          : (isAr
                              ? 'صندوق الهدية المجاني بدون إعلان ($_dailyClaims / $_maxDailyClaims)'
                              : 'Ad-Free Gift Box ($_dailyClaims / $_maxDailyClaims)'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isDark ? Colors.white : AppColors.royalBlue,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: isDark ? Colors.white12 : AppColors.lightBorder,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      claimed ? const Color(0xFF10B981) : AppColors.gold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (unlocked && !claimed) ...[
            const SizedBox(width: 10),
            ElevatedButton(
              onPressed: _isClaimingBonus ? null : _claimAdFreeBonusBox,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.gold,
                foregroundColor: const Color(0xFF0F172A),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                minimumSize: const Size(0, 36),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
              ),
              child: _isClaimingBonus
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(isAr ? 'افتح الهدية' : 'Claim', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900)),
            ),
          ],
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
                  ? 'وضع الترفيه مفعّل بمنطقتك — استمتع بالتحديات والألعاب مجاناً.'
                  : 'Fun Mode active in your region — enjoy all arcade challenges freely.',
              style: TextStyle(color: isDark ? Colors.white70 : Colors.black87, fontSize: 12),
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
      {'id': 'classic', 'ar': 'لوحية ورياضة', 'en': 'Classic', 'icon': Icons.emoji_events_rounded},
      {'id': 'arcade', 'ar': 'أركيد', 'en': 'Arcade', 'icon': Icons.sports_esports_rounded},
      {'id': 'puzzle', 'ar': 'ذكاء وألغاز', 'en': 'Puzzle', 'icon': Icons.extension_rounded},
      {'id': 'reflex', 'ar': 'سرعة', 'en': 'Reflex', 'icon': Icons.bolt_rounded},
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
              Container(
                padding: const EdgeInsets.fromLTRB(12, 11, 12, 9),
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
                    GameEmblemBadge(gameKey: key, accentColor: color, size: 50),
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
                  padding: const EdgeInsets.fromLTRB(12, 2, 12, 11),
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
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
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
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                height: 1.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 6.5),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [color, color.withValues(alpha: 0.82)],
                          ),
                          borderRadius: BorderRadius.circular(11),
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
                            const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 16),
                            const SizedBox(width: 4),
                            Text(
                              isAr ? 'ابدأ التحدي' : 'Start Mission',
                              style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w900),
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

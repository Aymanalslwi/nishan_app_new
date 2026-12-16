import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';
import '../utils/app_theme.dart';
import '../widgets/rewards/game_emblems.dart';

class LeaderboardScreen extends StatefulWidget {
  final List<Map<String, dynamic>> gamesCatalog;

  const LeaderboardScreen({super.key, required this.gamesCatalog});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  bool _isLoading = true;
  String? _errorMsg;
  int _secondsRemaining = 0;
  List<int> _prizes = const [2000, 1000, 500];
  List<Map<String, dynamic>> _entries = const [];
  int? _myRank;
  int _myScore = 0;
  int _myWins = 0;
  Map<String, dynamic>? _lastWeek;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _loadLeaderboard();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _secondsRemaining <= 0) return;
      setState(() => _secondsRemaining = (_secondsRemaining - 1).clamp(0, 9999999));
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadLeaderboard() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final res = await ApiService.getWeeklyLeaderboard(token: auth.token);
    if (!mounted) return;

    if (res['status'] == 'success') {
      final rawPrizes = res['prizes'];
      final rawEntries = res['entries'];
      setState(() {
        _secondsRemaining = (res['seconds_remaining'] is num) ? (res['seconds_remaining'] as num).toInt() : 0;
        if (rawPrizes is List && rawPrizes.length >= 3) {
          _prizes = rawPrizes.take(3).map((e) => (e is num) ? e.toInt() : 0).toList();
        }
        if (rawEntries is List) {
          _entries = rawEntries.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
        _myRank = (res['my_rank'] is num) ? (res['my_rank'] as num).toInt() : null;
        _myScore = (res['my_score'] is num) ? (res['my_score'] as num).toInt() : 0;
        _myWins = (res['my_wins'] is num) ? (res['my_wins'] as num).toInt() : 0;
        _lastWeek = res['last_week'] is Map ? Map<String, dynamic>.from(res['last_week'] as Map) : null;
        _isLoading = false;
      });
    } else {
      setState(() {
        _errorMsg = res['message']?.toString();
        _isLoading = false;
      });
    }
  }

  String _formatCountdown(int totalSecs, bool isAr) {
    final days = totalSecs ~/ 86400;
    final hours = (totalSecs % 86400) ~/ 3600;
    final mins = (totalSecs % 3600) ~/ 60;
    final secs = totalSecs % 60;
    final h = hours.toString().padLeft(2, '0');
    final m = mins.toString().padLeft(2, '0');
    final s = secs.toString().padLeft(2, '0');
    if (days > 0) {
      return isAr ? '$daysي  $h:$m:$s' : '${days}d  $h:$m:$s';
    }
    return '$h:$m:$s';
  }

  void _showGamePointsSheet(bool isDark, bool isAr) {
    final sorted = List<Map<String, dynamic>>.from(widget.gamesCatalog)
      ..sort((a, b) => ((b['lb_points'] ?? 15) as num).compareTo((a['lb_points'] ?? 15) as num));

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        maxChildSize: 0.88,
        minChildSize: 0.4,
        builder: (_, scrollCtrl) => Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
              child: Row(
                children: [
                  const Icon(Icons.stars_rounded, color: AppColors.gold, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isAr ? 'نقاط الصدارة لكل لعبة' : 'Leaderboard Points per Game',
                      style: TextStyle(
                        color: isDark ? Colors.white : AppColors.royalBlue,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Text(
                isAr
                    ? 'تُضاف نقاط الصدارة تلقائياً عند الفوز بكل جولة (حسب صعوبة ومدّة اللعبة) حتى لو أغلقت الصندوق، ويتوّج أعلى 3 لاعبين كل جمعة الساعة 10:00 مساءً.'
                    : 'Points are awarded automatically on every win based on game skill & length, and Top 3 winners claim prizes every Friday at 10:00 PM.',
                style: TextStyle(
                  color: isDark ? Colors.white70 : Colors.black54,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.separated(
                controller: scrollCtrl,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                itemCount: sorted.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, idx) {
                  final g = sorted[idx];
                  final pts = (g['lb_points'] ?? 15) as num;
                  final key = g['key']?.toString() ?? '';
                  final title = (isAr ? g['title_ar'] : g['title_en'])?.toString() ?? key;
                  final hex = g['accent']?.toString() ?? '#F59E0B';
                  final accent = hex.startsWith('#') && hex.length == 7
                      ? Color(int.parse('FF${hex.substring(1)}', radix: 16))
                      : AppColors.gold;
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkElevated : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                    ),
                    child: Row(
                      children: [
                        GameEmblemBadge(gameKey: key, accentColor: accent, size: 36),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              color: isDark ? Colors.white : AppColors.royalBlue,
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppColors.gold.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '+$pts ${isAr ? 'نقطة' : 'pts'}',
                            style: const TextStyle(
                              color: AppColors.gold,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final bg = isDark ? AppTheme.darkBackground : const Color(0xFFF1F5F9);
    final surface = isDark ? AppColors.darkSurface : Colors.white;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text(
          isAr ? 'لوحة الصدارة الأسبوعية' : 'Weekly Leaderboard',
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
        ),
        centerTitle: true,
        backgroundColor: bg,
        foregroundColor: isDark ? Colors.white : AppColors.royalBlue,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        actions: [
          IconButton(
            tooltip: isAr ? 'نقاط كل لعبة' : 'Game Points',
            icon: const Icon(Icons.info_outline_rounded),
            onPressed: () => _showGamePointsSheet(isDark, isAr),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadLeaderboard,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                children: [
                  _buildHeroBanner(isDark, isAr),
                  const SizedBox(height: 12),
                  _buildMySummaryCard(isDark, isAr, surface),
                  if (_errorMsg != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        _errorMsg!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.redAccent, fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  _buildTopPodium(isDark, isAr, surface),
                  if (_lastWeek != null && (_lastWeek!['winners'] is List) && (_lastWeek!['winners'] as List).isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _buildLastWeekBanner(isDark, isAr, surface),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isAr ? 'ترتيب المتنافسين' : 'Top Challengers',
                        style: TextStyle(
                          color: isDark ? Colors.white : AppColors.royalBlue,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _showGamePointsSheet(isDark, isAr),
                        icon: const Icon(Icons.stars_rounded, size: 16, color: AppColors.gold),
                        label: Text(
                          isAr ? 'نقاط الألعاب' : 'Game Points',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (_entries.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 16),
                      decoration: BoxDecoration(
                        color: surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                      ),
                      child: Column(
                        children: [
                          const Icon(Icons.emoji_events_outlined, size: 42, color: AppColors.gold),
                          const SizedBox(height: 10),
                          Text(
                            isAr ? 'انطلق الآن وكن أول المتصدرين هذا الأسبوع!' : 'Be the first on the leaderboard this week!',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: isDark ? Colors.white70 : Colors.black54,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ..._entries.map((e) => _buildRankRow(e, isDark, isAr, surface)),
                ],
              ),
            ),
    );
  }

  Widget _buildHeroBanner(bool isDark, bool isAr) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF021B4A), Color(0xFF0F3D8A)],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.emoji_events_rounded, color: AppColors.gold, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr ? 'توزيع الجوائز كل جمعة 10:00 م' : 'Prizes Delivered Friday 10:00 PM',
                      style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isAr
                          ? 'الأول ${_prizes[0]} • الثاني ${_prizes[1]} • الثالث ${_prizes[2]} نقطة'
                          : '1st: ${_prizes[0]} • 2nd: ${_prizes[1]} • 3rd: ${_prizes[2]} pts',
                      style: const TextStyle(color: Color(0xFFFDE047), fontSize: 12, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.timer_outlined, color: Color(0xFFFDE047), size: 17),
                const SizedBox(width: 6),
                Text(
                  isAr
                      ? 'المتبقي للتسليم: ${_formatCountdown(_secondsRemaining, isAr)}'
                      : 'Time left: ${_formatCountdown(_secondsRemaining, isAr)}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMySummaryCard(bool isDark, bool isAr, Color surface) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _metricItem(
            isDark,
            isAr ? 'مركزك الحالي' : 'Your Rank',
            _myRank != null ? '#$_myRank' : '—',
            AppColors.gold,
          ),
          Container(width: 1, height: 28, color: isDark ? Colors.white12 : Colors.black12),
          _metricItem(
            isDark,
            isAr ? 'نقاط الأسبوع' : 'Week Score',
            '$_myScore',
            const Color(0xFF10B981),
          ),
          Container(width: 1, height: 28, color: isDark ? Colors.white12 : Colors.black12),
          _metricItem(
            isDark,
            isAr ? 'مرات الفوز' : 'Wins',
            '$_myWins',
            AppColors.royalBlue,
          ),
        ],
      ),
    );
  }

  Widget _metricItem(bool isDark, String label, String val, Color col) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: isDark ? Colors.white60 : Colors.black54,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          val,
          style: TextStyle(
            color: isDark && col == AppColors.royalBlue ? Colors.lightBlueAccent : col,
            fontSize: 17,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }

  Widget _buildTopPodium(bool isDark, bool isAr, Color surface) {
    if (_entries.isEmpty) return const SizedBox.shrink();
    final e1 = _entries.isNotEmpty ? _entries[0] : null;
    final e2 = _entries.length > 1 ? _entries[1] : null;
    final e3 = _entries.length > 2 ? _entries[2] : null;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: _podiumSlot(e2, 2, _prizes[1], const Color(0xFF94A3B8), 118, isDark, isAr, surface)),
        const SizedBox(width: 8),
        Expanded(child: _podiumSlot(e1, 1, _prizes[0], const Color(0xFFF59E0B), 138, isDark, isAr, surface)),
        const SizedBox(width: 8),
        Expanded(child: _podiumSlot(e3, 3, _prizes[2], const Color(0xFFD97706), 110, isDark, isAr, surface)),
      ],
    );
  }

  Widget _podiumSlot(
    Map<String, dynamic>? entry,
    int rank,
    int prize,
    Color medalColor,
    double height,
    bool isDark,
    bool isAr,
    Color surface,
  ) {
    final name = entry?['username']?.toString() ?? '—';
    final score = entry?['score'] ?? 0;

    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: rank == 1 ? medalColor : medalColor.withValues(alpha: 0.45),
          width: rank == 1 ? 1.6 : 1.0,
        ),
        boxShadow: [
          if (rank == 1)
            BoxShadow(color: medalColor.withValues(alpha: 0.18), blurRadius: 12, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: medalColor.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              rank == 1 ? '👑 #1' : '#$rank',
              style: TextStyle(color: medalColor, fontSize: 11.5, fontWeight: FontWeight.w900),
            ),
          ),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isDark ? Colors.white : AppColors.royalBlue,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            '$score ${isAr ? 'ن' : 'pt'}',
            style: TextStyle(
              color: isDark ? Colors.white70 : Colors.black87,
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '+$prize',
              style: const TextStyle(color: Color(0xFF10B981), fontSize: 10.5, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLastWeekBanner(bool isDark, bool isAr, Color surface) {
    final winners = (_lastWeek!['winners'] as List)
        .map((w) => Map<String, dynamic>.from(w as Map))
        .toList();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isAr ? '🏆 أبطال الجمعة الماضية (${_lastWeek!['week_key']})' : '🏆 Last Friday Champions',
            style: TextStyle(
              color: isDark ? Colors.white : AppColors.royalBlue,
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: winners
                .map((w) => Chip(
                      backgroundColor: AppColors.gold.withValues(alpha: 0.12),
                      side: BorderSide(color: AppColors.gold.withValues(alpha: 0.3)),
                      label: Text(
                        '#${w['rank']} ${w['username']} (+${w['prize']})',
                        style: TextStyle(
                          color: isDark ? Colors.white : AppColors.royalBlue,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ))
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildRankRow(Map<String, dynamic> e, bool isDark, bool isAr, Color surface) {
    final rank = (e['rank'] ?? 0) as int;
    final username = e['username']?.toString() ?? 'Player';
    final score = (e['score'] ?? 0) as int;
    final wins = (e['wins_count'] ?? 0) as int;
    final isMe = e['is_me'] == true;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: isMe ? AppColors.gold.withValues(alpha: isDark ? 0.16 : 0.12) : surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: isMe ? AppColors.gold : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
          width: isMe ? 1.4 : 1.0,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text(
              '#$rank',
              style: TextStyle(
                color: rank <= 3 ? AppColors.gold : (isDark ? Colors.white70 : Colors.black54),
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMe ? '$username (${isAr ? 'أنت' : 'You'})' : username,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isDark ? Colors.white : AppColors.royalBlue,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  isAr ? '$wins فوز' : '$wins wins',
                  style: TextStyle(
                    color: isDark ? Colors.white54 : Colors.black45,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$score ${isAr ? 'نقطة' : 'pts'}',
              style: const TextStyle(color: Color(0xFF10B981), fontSize: 12.5, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }
}

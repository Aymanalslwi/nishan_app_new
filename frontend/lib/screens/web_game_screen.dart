import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';
import '../utils/ad_helper.dart';
import '../utils/app_theme.dart';
import '../utils/notifications.dart';

class WebGameScreen extends StatefulWidget {
  final String gameKey;
  final String title;
  final String assetPath;
  final int minSeconds;
  final int minScore;
  final int lbPoints;
  final Color accentColor;
  final bool adsSupportedCountry;
  final int initialRemainingClaims;

  const WebGameScreen({
    super.key,
    required this.gameKey,
    required this.title,
    required this.assetPath,
    required this.minSeconds,
    required this.minScore,
    this.lbPoints = 15,
    required this.accentColor,
    required this.adsSupportedCountry,
    required this.initialRemainingClaims,
  });

  @override
  State<WebGameScreen> createState() => _WebGameScreenState();
}

class _WebGameScreenState extends State<WebGameScreen> {
  late final WebViewController _controller;
  bool _isLoadingPage = true;
  bool _roundDialogOpen = false;
  bool _adsSupported = true;
  String? _sessionToken;
  late int _remainingClaims;

  @override
  void initState() {
    super.initState();
    _adsSupported = widget.adsSupportedCountry;
    _remainingClaims = widget.initialRemainingClaims;
    _initController();
    _prepareRound();
  }

  Future<void> _prepareRound() async {
    final blockedLocally = await AdHelper.isCountryBlockedForAds();
    if (mounted) {
      setState(() {
        _adsSupported = widget.adsSupportedCountry && !blockedLocally;
      });
    }

    if (_adsSupported) {
      AdHelper.loadRewardedAd();
    }
    AdHelper.loadInterstitialAd();

    if (!mounted) return;
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final token = auth.token;
    if (!auth.isGuest && token != null) {
      final res = await ApiService.startGameSession(token, widget.gameKey);
      if (mounted && res['status'] == 'success') {
        setState(() {
          _sessionToken = res['session_token'] as String?;
          _remainingClaims = (res['remaining_claims'] ?? _remainingClaims) as int;
        });
      }
    }
  }

  Future<void> _initController() async {
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.transparent)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            final url = request.url;
            if (url.startsWith('https://nishan.local')) {
              return NavigationDecision.navigate;
            }
            if (url.startsWith('http://') || url.startsWith('https://')) {
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _isLoadingPage = false);
          },
        ),
      )
      ..setOnConsoleMessage((msg) {
        debugPrint('NishanWebGame [${msg.level.name}]: ${msg.message}');
      })
      ..addJavaScriptChannel(
        'NishanGameChannel',
        onMessageReceived: (JavaScriptMessage msg) {
          _handleJsMessage(msg.message);
        },
      );

    await _loadLocalHtml();
  }

  Future<void> _loadLocalHtml() async {
    final raw = await rootBundle.loadString(widget.assetPath);
    if (!mounted) return;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isDark = Provider.of<ThemeProvider>(context, listen: false).isDark;
    final bgColor = isDark ? const Color(0xFF071124) : const Color(0xFFF1F5F9);
    await _controller.setBackgroundColor(bgColor);

    final cfgJson = jsonEncode({
      'lang': isAr ? 'ar' : 'en',
      'theme': isDark ? 'dark' : 'light',
      'minSeconds': widget.minSeconds,
      'minScore': widget.minScore,
    });

    final lightInit = isDark ? '' : "document.documentElement.classList.add('light');";
    String headBundle = '<script>window.__NISHAN_CFG__=$cfgJson;$lightInit</script>';
    if (raw.contains('NishanSDK')) {
      final css = await rootBundle.loadString('assets/games/nishan_common.css');
      final sdk = await rootBundle.loadString('assets/games/nishan_sdk.js');
      headBundle = '<style>\n$css\n</style>\n<script>\nwindow.__NISHAN_CFG__=$cfgJson;$lightInit\n$sdk\n</script>';
    }

    final html = raw.contains('</head>')
        ? raw.replaceFirst('</head>', '$headBundle\n</head>')
        : raw.contains('<head>')
            ? raw.replaceFirst('<head>', '<head>\n$headBundle')
            : '$headBundle\n$raw';

    await _controller.loadHtmlString(html, baseUrl: 'https://nishan.local/');
  }

  void _handleJsMessage(String raw) {
    if (!mounted || _roundDialogOpen) return;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      if (data['type'] == 'round_end') {
        final won = data['won'] == true;
        final score = (data['score'] is num) ? (data['score'] as num).toInt() : 0;
        final elapsed = (data['elapsed'] is num) ? (data['elapsed'] as num).toInt() : 0;
        _onRoundEnded(won: won, score: score, elapsed: elapsed);
      }
    } catch (_) {}
  }

  Future<void> _restartRound({bool triggerTransitionAd = false}) async {
    final token = Provider.of<AuthProvider>(context, listen: false).token;
    if (triggerTransitionAd) {
      await AdHelper.maybeShowGameTransitionInterstitial(context, authToken: token);
    }
    _sessionToken = null;
    await _prepareRound();
    await _controller.runJavaScript('window.resetNishanGame && window.resetNishanGame();');
  }

  Future<void> _onRoundEnded({
    required bool won,
    required int score,
    required int elapsed,
  }) async {
    _roundDialogOpen = true;
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isDark = Provider.of<ThemeProvider>(context, listen: false).isDark;

    int lbEarned = 0;
    int? myWeekRank;
    int? myWeekScore;
    Map<String, dynamic>? lbBreakdown;
    bool canClaimBox = won &&
        !auth.isGuest &&
        auth.token != null &&
        _adsSupported &&
        _remainingClaims > 0 &&
        _sessionToken != null;

    if (won && !auth.isGuest && auth.token != null && _sessionToken != null) {
      final winRes = await ApiService.recordGameWin(
        auth.token!,
        sessionToken: _sessionToken!,
        score: score,
        won: true,
      );
      if (winRes['status'] == 'success') {
        lbEarned = (winRes['lb_points_earned'] is num) ? (winRes['lb_points_earned'] as num).toInt() : 0;
        myWeekRank = (winRes['my_week_rank'] is num) ? (winRes['my_week_rank'] as num).toInt() : null;
        myWeekScore = (winRes['my_week_score'] is num) ? (winRes['my_week_score'] as num).toInt() : null;
        if (winRes['lb_breakdown'] is Map) {
          lbBreakdown = Map<String, dynamic>.from(winRes['lb_breakdown'] as Map);
        }
        if (winRes['can_claim_box'] is bool) {
          canClaimBox = winRes['can_claim_box'] == true;
        }
        if (winRes['remaining_claims'] is num) {
          _remainingClaims = (winRes['remaining_claims'] as num).toInt();
        }
      }
    }

    if (!mounted) {
      _roundDialogOpen = false;
      return;
    }

    String? nextAction;
    if (won && canClaimBox) {
      nextAction = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _MysteryRewardDialog(
          isDark: isDark,
          isAr: isAr,
          accentColor: widget.accentColor,
          score: score,
          elapsed: elapsed,
          lbEarned: lbEarned,
          lbBreakdown: lbBreakdown,
          myWeekRank: myWeekRank,
          myWeekScore: myWeekScore,
          onWatchAdAndClaim: () async {
            final completer = _AdClaimResult();
            AdHelper.showRewardedAd(
              () async {
                final claimRes = await ApiService.claimGameSession(
                  auth.token!,
                  sessionToken: _sessionToken!,
                  score: score,
                  won: true,
                );
                await auth.refreshProfile();
                if (!mounted) {
                  completer.resolveCancelled();
                  return;
                }
                if (claimRes['status'] == 'success') {
                  final pts = (claimRes['points_won'] ?? 1) as int;
                  final rem = (claimRes['remaining_claims'] ?? (_remainingClaims - 1)) as int;
                  setState(() => _remainingClaims = rem);
                  completer.resolveSuccess(pts);
                } else {
                  completer.resolveError(
                    claimRes['message']?.toString() ?? (isAr ? 'تعذر استلام المكافأة.' : 'Could not claim reward.'),
                  );
                }
              },
              () {
                if (!completer.done) {
                  completer.resolveCancelled();
                }
              },
              onAdNotReady: () {
                final diag = AdHelper.testMode ? ' (${AdHelper.lastDiagnostic})' : '';
                completer.resolveError(
                  isAr
                      ? 'الإعلان غير جاهز حالياً$diag — حاول بعد ثوانٍ.'
                      : 'Ad not ready yet$diag — tap again in a few seconds.',
                );
              },
              onExcessiveFails: () {
                final diag = AdHelper.testMode ? ' (${AdHelper.lastDiagnostic})' : '';
                completer.resolveError(
                  isAr
                      ? 'تعذر تحميل الإعلان من Unity حالياً$diag.'
                      : 'Unity ad failed to load$diag.',
                );
              },
              onVpnDetected: () {
                completer.resolveError(
                  isAr
                      ? 'يرجى إيقاف الـ VPN لفتح صندوق المكافأة.'
                      : 'Please disable VPN to open reward boxes.',
                );
              },
            );
            return completer.wait();
          },
        ),
      );
    } else {
      nextAction = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (dialogCtx) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: won ? const Color(0xFF10B981).withValues(alpha: 0.5) : Colors.white12,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (won ? const Color(0xFF10B981) : widget.accentColor).withValues(alpha: 0.14),
                  ),
                  child: Icon(
                    won ? Icons.emoji_events_rounded : Icons.sports_esports_rounded,
                    size: 40,
                    color: won ? const Color(0xFF10B981) : widget.accentColor,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  won
                      ? (isAr ? 'انتصار رائع!' : 'Victory!')
                      : (isAr ? 'انتهت الجولة — حاول مجدداً' : 'Round Over — Try Again'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isDark ? Colors.white : AppColors.royalBlue,
                    fontSize: 18.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isAr ? 'النتيجة: $score • المدة: $elapsed ثانية' : 'Score: $score • ${elapsed}s',
                  style: TextStyle(
                    color: isDark ? Colors.white70 : Colors.black54,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (won && lbEarned > 0) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        Text(
                          isAr
                              ? '${lbBreakdown?['quality_label_ar'] ?? '🏆'} • +$lbEarned نقطة بالصدارة'
                              : '${lbBreakdown?['quality_label_en'] ?? '🏆'} • +$lbEarned Rank Pts',
                          style: const TextStyle(color: Color(0xFF10B981), fontSize: 12, fontWeight: FontWeight.w900),
                        ),
                        if (lbBreakdown != null)
                          Text(
                            isAr
                                ? 'أساسي ${lbBreakdown['base']} + سرعة ${lbBreakdown['speed_bonus']} + مهارة ${lbBreakdown['skill_bonus']}'
                                : 'Base ${lbBreakdown['base']} + Speed ${lbBreakdown['speed_bonus']} + Skill ${lbBreakdown['skill_bonus']}',
                            style: TextStyle(
                              color: isDark ? Colors.white60 : Colors.black54,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.of(dialogCtx).pop('replay'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: widget.accentColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                        ),
                        child: Text(
                          isAr ? 'جولة جديدة' : 'Play Again',
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(dialogCtx).pop('close'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                        ),
                        child: Text(
                          isAr ? 'إغلاق' : 'Close',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    _roundDialogOpen = false;
    if (!mounted) return;

    if (lbEarned > 0) {
      AppNotifications.showSuccess(
        context,
        isAr ? '🏆 +$lbEarned نقطة في صدارة الأسبوع' : '🏆 +$lbEarned Weekly Leaderboard Points',
      );
    }

    if (nextAction == 'replay') {
      await _restartRound(triggerTransitionAd: true);
    } else if (nextAction == 'exit') {
      await AdHelper.maybeShowGameTransitionInterstitial(context, authToken: auth.token);
      if (mounted) Navigator.of(context).pop();
    } else {
      _sessionToken = null;
      await _prepareRound();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF071124) : const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: Text(widget.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
        centerTitle: true,
        elevation: 0,
        backgroundColor: isDark ? const Color(0xFF071124) : const Color(0xFFF1F5F9),
        foregroundColor: isDark ? Colors.white : const Color(0xFF0F172A),
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.bolt_rounded, size: 15, color: Color(0xFFF59E0B)),
                  const SizedBox(width: 3),
                  Text(
                    '≤${widget.lbPoints}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFFF59E0B),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          SafeArea(child: WebViewWidget(controller: _controller)),
          if (_isLoadingPage) const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}

class _AdClaimOutcome {
  final int? pointsWon;
  final String? error;
  final bool cancelled;

  _AdClaimOutcome({this.pointsWon, this.error, this.cancelled = false});
}

class _AdClaimResult {
  final Completer<_AdClaimOutcome> _completer = Completer<_AdClaimOutcome>();
  bool get done => _completer.isCompleted;

  void resolveSuccess(int pts) {
    if (!done) _completer.complete(_AdClaimOutcome(pointsWon: pts));
  }

  void resolveError(String msg) {
    if (!done) _completer.complete(_AdClaimOutcome(error: msg));
  }

  void resolveCancelled() {
    if (!done) _completer.complete(_AdClaimOutcome(cancelled: true));
  }

  Future<_AdClaimOutcome> wait() => _completer.future;
}

class _MysteryRewardDialog extends StatefulWidget {
  final bool isDark;
  final bool isAr;
  final Color accentColor;
  final int score;
  final int elapsed;
  final int lbEarned;
  final Map<String, dynamic>? lbBreakdown;
  final int? myWeekRank;
  final int? myWeekScore;
  final Future<_AdClaimOutcome> Function() onWatchAdAndClaim;

  const _MysteryRewardDialog({
    required this.isDark,
    required this.isAr,
    required this.accentColor,
    required this.score,
    required this.elapsed,
    required this.lbEarned,
    this.lbBreakdown,
    this.myWeekRank,
    this.myWeekScore,
    required this.onWatchAdAndClaim,
  });

  @override
  State<_MysteryRewardDialog> createState() => _MysteryRewardDialogState();
}

class _MysteryRewardDialogState extends State<_MysteryRewardDialog> with TickerProviderStateMixin {
  late final AnimationController _idleCtrl;
  late final AnimationController _wobbleCtrl;
  late final AnimationController _openCtrl;

  bool _isClaiming = false;
  bool _opened = false;
  int _pointsWon = 0;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _idleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1450),
    )..repeat(reverse: true);
    _wobbleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _openCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
  }

  @override
  void dispose() {
    _idleCtrl.dispose();
    _wobbleCtrl.dispose();
    _openCtrl.dispose();
    super.dispose();
  }

  Future<void> _triggerOpenFlow() async {
    if (_isClaiming || _opened) return;
    HapticFeedback.lightImpact();
    setState(() {
      _isClaiming = true;
      _notice = null;
    });
    _wobbleCtrl.repeat(reverse: true);

    final outcome = await widget.onWatchAdAndClaim();
    if (!mounted) return;
    _wobbleCtrl.stop();
    _wobbleCtrl.value = 0;

    if (outcome.pointsWon != null) {
      HapticFeedback.mediumImpact();
      setState(() {
        _isClaiming = false;
        _opened = true;
        _pointsWon = outcome.pointsWon!;
      });
      await _openCtrl.forward();
    } else {
      setState(() {
        _isClaiming = false;
        _notice = outcome.error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final surface = widget.isDark ? AppColors.darkSurface : Colors.white;
    final textCol = widget.isDark ? Colors.white : const Color(0xFF0F172A);
    final mutedCol = widget.isDark ? Colors.white70 : Colors.black54;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: _opened
                ? const Color(0xFFF59E0B)
                : const Color(0xFFF59E0B).withValues(alpha: 0.55),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFF59E0B).withValues(alpha: _opened ? 0.28 : 0.14),
              blurRadius: 28,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: Listenable.merge([_idleCtrl, _wobbleCtrl, _openCtrl]),
              builder: (_, __) {
                final bobY = _opened ? 0.0 : (-4.5 + _idleCtrl.value * 9.0);
                final rotZ = _isClaiming
                    ? (math.sin(_wobbleCtrl.value * math.pi * 2) * 0.09)
                    : (_opened ? 0.0 : (math.sin(_idleCtrl.value * math.pi) * 0.015));
                final scale = _isClaiming
                    ? (1.0 + _wobbleCtrl.value * 0.06)
                    : (_opened ? 1.0 : (1.0 + _idleCtrl.value * 0.025));

                return Transform.translate(
                  offset: Offset(0, bobY),
                  child: Transform.rotate(
                    angle: rotZ,
                    child: Transform.scale(
                      scale: scale,
                      child: SizedBox(
                        width: 150,
                        height: 126,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            CustomPaint(
                              size: const Size(150, 126),
                              painter: _TreasureChestPainter(
                                openProgress: _openCtrl.value,
                                shimmer: _idleCtrl.value,
                                isDark: widget.isDark,
                              ),
                            ),
                            if (_opened && _openCtrl.value > 0.28)
                              Transform.scale(
                                scale: Curves.elasticOut.transform(
                                  ((_openCtrl.value - 0.28) / 0.72).clamp(0.0, 1.0),
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [Color(0xFFF59E0B), Color(0xFFFDE047)],
                                    ),
                                    borderRadius: BorderRadius.circular(18),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFFF59E0B).withValues(alpha: 0.55),
                                        blurRadius: 16,
                                      ),
                                    ],
                                  ),
                                  child: Text(
                                    '+$_pointsWon ${widget.isAr ? 'نقطة' : 'pts'}',
                                    style: const TextStyle(
                                      color: Color(0xFF0F172A),
                                      fontSize: 22,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),
            Text(
              _opened
                  ? (widget.isAr ? '🎉 تم فتح الصندوق!' : '🎉 Mystery Box Opened!')
                  : (widget.isAr ? 'صندوق المفاجآت جاهز!' : 'Mystery Box Unlocked!'),
              textAlign: TextAlign.center,
              style: TextStyle(color: textCol, fontSize: 19, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            Text(
              _opened
                  ? (widget.isAr
                      ? 'تمت إضافة +$_pointsWon نقطة إلى محفظتك بنجاح'
                      : '+$_pointsWon points added directly to your wallet!')
                  : (widget.isAr
                      ? 'النتيجة: ${widget.score} • المدة: ${widget.elapsed}ث'
                      : 'Score: ${widget.score} • Time: ${widget.elapsed}s'),
              textAlign: TextAlign.center,
              style: TextStyle(color: mutedCol, fontSize: 12.8, fontWeight: FontWeight.w700),
            ),
            if (widget.lbEarned > 0) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Column(
                  children: [
                    Text(
                      widget.isAr
                          ? '${widget.lbBreakdown?['quality_label_ar'] ?? '🏆'} • +${widget.lbEarned} نقطة صدارة${widget.myWeekRank != null ? ' • #${widget.myWeekRank}' : ''}'
                          : '${widget.lbBreakdown?['quality_label_en'] ?? '🏆'} • +${widget.lbEarned} Rank Pts',
                      style: const TextStyle(color: Color(0xFF10B981), fontSize: 11.8, fontWeight: FontWeight.w900),
                    ),
                    if (widget.lbBreakdown != null)
                      Text(
                        widget.isAr
                            ? 'أساسي ${widget.lbBreakdown!['base']} + سرعة ${widget.lbBreakdown!['speed_bonus']} + مهارة ${widget.lbBreakdown!['skill_bonus']}'
                            : 'Base ${widget.lbBreakdown!['base']} + Speed ${widget.lbBreakdown!['speed_bonus']} + Skill ${widget.lbBreakdown!['skill_bonus']}',
                        style: TextStyle(color: mutedCol, fontSize: 10.5, fontWeight: FontWeight.w600),
                      ),
                  ],
                ),
              ),
            ],
            if (_notice != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _notice!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.orangeAccent, fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
            const SizedBox(height: 18),
            if (!_opened) ...[
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: _isClaiming ? null : _triggerOpenFlow,
                  icon: _isClaiming
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.play_circle_fill_rounded, color: Colors.white),
                  label: Text(
                    _isClaiming
                        ? (widget.isAr ? 'جاري تجهيز الصندوق...' : 'Preparing Box...')
                        : (widget.isAr ? 'شاهد إعلان لفتح الصندوق' : 'Watch Ad to Open Box'),
                    style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF59E0B),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 4,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: _isClaiming ? null : () => Navigator.of(context).pop('close'),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(
                    widget.isAr ? 'إغلاق' : 'Close',
                    style: TextStyle(color: mutedCol, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ] else ...[
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(context).pop('replay'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: widget.accentColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                      ),
                      child: Text(
                        widget.isAr ? 'جولة جديدة' : 'Play Again',
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop('close'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                      ),
                      child: Text(
                        widget.isAr ? 'إغلاق' : 'Close',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TreasureChestPainter extends CustomPainter {
  final double openProgress;
  final double shimmer;
  final bool isDark;

  _TreasureChestPainter({
    required this.openProgress,
    required this.shimmer,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height * 0.62;

    final auraRadius = 46 + openProgress * 26 + shimmer * 5;
    final auraPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFFDE047).withValues(alpha: 0.30 + openProgress * 0.35),
          const Color(0xFFF59E0B).withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: Offset(cx, cy - 8), radius: auraRadius));
    canvas.drawCircle(Offset(cx, cy - 8), auraRadius, auraPaint);

    if (openProgress > 0.05) {
      final rayPaint = Paint()
        ..color = const Color(0xFFFDE047).withValues(alpha: 0.32 * openProgress)
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round;
      for (int i = 0; i < 9; i++) {
        final angle = -math.pi + (i / 8) * math.pi;
        const r1 = 18.0;
        final r2 = 34.0 + openProgress * 32.0;
        canvas.drawLine(
          Offset(cx + math.cos(angle) * r1, cy - 10 + math.sin(angle) * r1),
          Offset(cx + math.cos(angle) * r2, cy - 10 + math.sin(angle) * r2),
          rayPaint,
        );
      }

      final sparkColors = [
        const Color(0xFFFDE047),
        const Color(0xFF10B981),
        const Color(0xFF38BDF8),
        const Color(0xFFF43F5E),
      ];
      for (int i = 0; i < 14; i++) {
        final a = -math.pi * 0.95 + (i / 13) * math.pi * 0.90;
        final d = 22 + openProgress * (36 + (i % 3) * 14);
        final sp = Paint()
          ..color = sparkColors[i % sparkColors.length].withValues(alpha: (1 - openProgress * 0.3).clamp(0.0, 1.0));
        canvas.drawCircle(
          Offset(cx + math.cos(a) * d, cy - 12 + math.sin(a) * d),
          (i % 2 == 0 ? 3.2 : 2.3),
          sp,
        );
      }
    }

    final baseRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy + 12), width: 78, height: 40),
      const Radius.circular(10),
    );
    final basePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF1E3A8A), Color(0xFF0A1D4E)],
      ).createShader(baseRect.outerRect);
    canvas.drawRRect(baseRect, basePaint);

    if (openProgress > 0.08) {
      final glowRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy - 6), width: 68, height: 14),
        const Radius.circular(6),
      );
      canvas.drawRRect(
        glowRect,
        Paint()..color = const Color(0xFFFDE047).withValues(alpha: 0.75 * openProgress),
      );
    }

    final goldBorder = Paint()
      ..color = const Color(0xFFF59E0B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2;
    canvas.drawRRect(baseRect, goldBorder);
    canvas.drawLine(Offset(cx - 22, cy - 6), Offset(cx - 22, cy + 32), goldBorder);
    canvas.drawLine(Offset(cx + 22, cy - 6), Offset(cx + 22, cy + 32), goldBorder);

    canvas.save();
    canvas.translate(cx - 39, cy - 8);
    canvas.rotate(-openProgress * 0.78);
    final lidRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0, -22, 78, 24),
      const Radius.circular(10),
    );
    final lidPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF2563EB), Color(0xFF1E3A8A)],
      ).createShader(lidRect.outerRect);
    canvas.drawRRect(lidRect, lidPaint);
    canvas.drawRRect(lidRect, goldBorder);
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(32, -5, 14, 14), const Radius.circular(4)),
      Paint()..color = const Color(0xFFFDE047),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TreasureChestPainter oldDelegate) =>
      oldDelegate.openProgress != openProgress || oldDelegate.shimmer != shimmer;
}

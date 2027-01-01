import 'dart:async';
import 'dart:convert';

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
  final int initialRemainingStarRounds;
  final int initialAdCooldownSeconds;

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
    this.initialRemainingStarRounds = 20,
    this.initialAdCooldownSeconds = 0,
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
  late int _remainingStarRounds;
  late int _adCooldownSeconds;

  @override
  void initState() {
    super.initState();
    _adsSupported = widget.adsSupportedCountry;
    _remainingClaims = widget.initialRemainingClaims;
    _remainingStarRounds = widget.initialRemainingStarRounds;
    _adCooldownSeconds = widget.initialAdCooldownSeconds;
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
          _remainingStarRounds = (res['remaining_star_rounds'] ?? _remainingStarRounds) as int;
          _adCooldownSeconds = (res['ad_cooldown_seconds'] ?? 0) as int;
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
        final draw = data['draw'] == true;
        final reason = data['reason']?.toString();
        final score = (data['score'] is num) ? (data['score'] as num).toInt() : 0;
        final elapsed = (data['elapsed'] is num) ? (data['elapsed'] as num).toInt() : 0;
        _onRoundEnded(won: won, draw: draw, reason: reason, score: score, elapsed: elapsed);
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
    bool draw = false,
    String? reason,
    required int score,
    required int elapsed,
  }) async {
    _roundDialogOpen = true;
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isDark = Provider.of<ThemeProvider>(context, listen: false).isDark;

    int lbEarned = 0;
    int? myWeekRank;
    int myWeekScore = 0;
    int? nextStageTarget;
    int? nextStageNum;
    int? nextStageReward;
    int stagePtsUnlocked = 0;
    List<Map<String, dynamic>> unlockedStages = const [];
    Map<String, dynamic>? lbBreakdown;
    bool starTankEmpty = _remainingStarRounds <= 0;
    bool canDoubleStars = false;
    bool canAdOnlyStars = false;
    int adOnlyStars = 12;
    bool canLossAd = false;
    int lossMinStars = 8;

    if (!auth.isGuest && auth.token != null && _sessionToken != null) {
      final winRes = await ApiService.recordGameWin(
        auth.token!,
        sessionToken: _sessionToken!,
        score: score,
        won: won,
        draw: draw,
      );
      if (winRes['status'] == 'success') {
        lbEarned = (winRes['lb_points_earned'] is num) ? (winRes['lb_points_earned'] as num).toInt() : 0;
        myWeekRank = (winRes['my_week_rank'] is num) ? (winRes['my_week_rank'] as num).toInt() : null;
        myWeekScore = (winRes['my_week_score'] is num) ? (winRes['my_week_score'] as num).toInt() : 0;
        starTankEmpty = winRes['star_tank_empty'] == true;
        if (winRes['lb_breakdown'] is Map) {
          lbBreakdown = Map<String, dynamic>.from(winRes['lb_breakdown'] as Map);
        }
        if (winRes['next_stage'] is Map) {
          final ns = winRes['next_stage'] as Map;
          nextStageNum = (ns['stage'] as num?)?.toInt();
          nextStageTarget = (ns['target_stars'] as num?)?.toInt();
          nextStageReward = (ns['reward_points'] as num?)?.toInt();
        }
        stagePtsUnlocked = (winRes['stage_points_added'] is num) ? (winRes['stage_points_added'] as num).toInt() : 0;
        if (winRes['newly_unlocked_stages'] is List) {
          unlockedStages = (winRes['newly_unlocked_stages'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
        if (winRes['loss_min_stars'] is num) {
          lossMinStars = (winRes['loss_min_stars'] as num).toInt();
        }
        if (winRes['remaining_claims'] is num) {
          _remainingClaims = (winRes['remaining_claims'] as num).toInt();
        }
        if (winRes['remaining_star_rounds'] is num) {
          _remainingStarRounds = (winRes['remaining_star_rounds'] as num).toInt();
        }
        if (winRes['ad_cooldown_seconds'] is num) {
          _adCooldownSeconds = (winRes['ad_cooldown_seconds'] as num).toInt();
        }
        canDoubleStars = won &&
            !draw &&
            !starTankEmpty &&
            lbEarned > 0 &&
            _adsSupported &&
            _remainingClaims > 0 &&
            _adCooldownSeconds == 0 &&
            (winRes['can_double_stars'] == true);
        canAdOnlyStars = won &&
            !draw &&
            starTankEmpty &&
            _adsSupported &&
            _remainingClaims > 0 &&
            _adCooldownSeconds == 0 &&
            (winRes['can_ad_only_stars'] == true);
        if (winRes['ad_only_stars'] is num && (winRes['ad_only_stars'] as num).toInt() > 0) {
          adOnlyStars = (winRes['ad_only_stars'] as num).toInt();
        }
        canLossAd = !won &&
            !draw &&
            _adsSupported &&
            _remainingClaims > 0 &&
            _adCooldownSeconds == 0 &&
            (winRes['can_loss_ad'] == true);
        if (stagePtsUnlocked > 0) {
          await auth.refreshProfile();
        }
      }
    }

    if (!mounted) {
      _roundDialogOpen = false;
      return;
    }

    Future<_AdClaimOutcome> handleRewardedBoost() async {
      final completer = _AdClaimResult();
      AdHelper.showRewardedAd(
        () async {
          final claimRes = await ApiService.claimGameSession(
            auth.token!,
            sessionToken: _sessionToken!,
            score: score,
            won: won,
          );
          await auth.refreshProfile();
          if (!mounted) {
            completer.resolveCancelled();
            return;
          }
          if (claimRes['status'] == 'success') {
            final fallbackAdded = won ? (canAdOnlyStars ? adOnlyStars : lbEarned) : lossMinStars;
            final starsAdded = (claimRes['stars_won'] ?? fallbackAdded) as int;
            final stagePts = (claimRes['stage_points_added'] ?? 0) as int;
            final weekScore = (claimRes['my_week_score'] ?? (myWeekScore + starsAdded)) as int;
            final remClaims = (claimRes['remaining_claims'] ?? (_remainingClaims - 1)) as int;
            final remStarRounds = (claimRes['remaining_star_rounds'] ?? _remainingStarRounds) as int;
            final cd = (claimRes['ad_cooldown_seconds'] ?? 0) as int;
            final unlocked = (claimRes['newly_unlocked_stages'] is List)
                ? (claimRes['newly_unlocked_stages'] as List)
                    .map((e) => Map<String, dynamic>.from(e as Map))
                    .toList()
                : <Map<String, dynamic>>[];
            int? nsNum;
            int? nsTarget;
            int? nsReward;
            if (claimRes['next_stage'] is Map) {
              final ns = claimRes['next_stage'] as Map;
              nsNum = (ns['stage'] as num?)?.toInt();
              nsTarget = (ns['target_stars'] as num?)?.toInt();
              nsReward = (ns['reward_points'] as num?)?.toInt();
            }
            setState(() {
              _remainingClaims = remClaims;
              _remainingStarRounds = remStarRounds;
              _adCooldownSeconds = cd;
            });
            completer.resolveSuccess(
              starsAdded: starsAdded,
              stagePointsAdded: stagePts,
              newWeekScore: weekScore,
              newlyUnlocked: unlocked,
              nextStageNum: nsNum,
              nextStageTarget: nsTarget,
              nextStageReward: nsReward,
            );
          } else {
            completer.resolveError(
              claimRes['message']?.toString() ?? (isAr ? 'تعذر احتساب المكافأة.' : 'Could not apply boost.'),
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
                ? 'يرجى إيقاف الـ VPN لمشاهدة الإعلان.'
                : 'Please disable VPN to watch the ad.',
          );
        },
      );
      return completer.wait();
    }

    final nextAction = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _RoundResultDialog(
        isDark: isDark,
        isAr: isAr,
        won: won,
        draw: draw,
        reason: reason,
        accentColor: widget.accentColor,
        score: score,
        elapsed: elapsed,
        starsEarned: lbEarned,
        starTankEmpty: starTankEmpty,
        canDoubleStars: canDoubleStars,
        canAdOnlyStars: canAdOnlyStars,
        adOnlyStars: adOnlyStars,
        canLossAd: canLossAd,
        lossMinStars: lossMinStars,
        lbBreakdown: lbBreakdown,
        myWeekRank: myWeekRank,
        initialWeekScore: myWeekScore,
        initialStagePointsAdded: stagePtsUnlocked,
        initialUnlockedStages: unlockedStages,
        nextStageNum: nextStageNum,
        nextStageTarget: nextStageTarget,
        nextStageReward: nextStageReward,
        onWatchAdAndBoost: (canDoubleStars || canAdOnlyStars || canLossAd) ? handleRewardedBoost : null,
      ),
    );

    _roundDialogOpen = false;
    if (!mounted) return;

    if (stagePtsUnlocked > 0) {
      AppNotifications.showSuccess(
        context,
        isAr ? '🎉 عبرت مرحلة جديدة وربحت +$stagePtsUnlocked نقطة!' : '🎉 New Stage Cleared! +$stagePtsUnlocked pts!',
      );
    }

    if (nextAction == 'replay') {
      await _restartRound(triggerTransitionAd: true);
    } else {
      await AdHelper.maybeShowGameTransitionInterstitial(context, authToken: auth.token);
      if (mounted) Navigator.of(context).pop();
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
                  const Icon(Icons.star_rounded, size: 16, color: Color(0xFFF59E0B)),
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
  final int? starsAdded;
  final int stagePointsAdded;
  final int? newWeekScore;
  final List<Map<String, dynamic>> newlyUnlocked;
  final int? nextStageNum;
  final int? nextStageTarget;
  final int? nextStageReward;
  final String? error;
  final bool cancelled;

  _AdClaimOutcome({
    this.starsAdded,
    this.stagePointsAdded = 0,
    this.newWeekScore,
    this.newlyUnlocked = const [],
    this.nextStageNum,
    this.nextStageTarget,
    this.nextStageReward,
    this.error,
    this.cancelled = false,
  });
}

class _AdClaimResult {
  final Completer<_AdClaimOutcome> _completer = Completer<_AdClaimOutcome>();
  bool get done => _completer.isCompleted;

  void resolveSuccess({
    required int starsAdded,
    required int stagePointsAdded,
    required int newWeekScore,
    required List<Map<String, dynamic>> newlyUnlocked,
    int? nextStageNum,
    int? nextStageTarget,
    int? nextStageReward,
  }) {
    if (!done) {
      _completer.complete(
        _AdClaimOutcome(
          starsAdded: starsAdded,
          stagePointsAdded: stagePointsAdded,
          newWeekScore: newWeekScore,
          newlyUnlocked: newlyUnlocked,
          nextStageNum: nextStageNum,
          nextStageTarget: nextStageTarget,
          nextStageReward: nextStageReward,
        ),
      );
    }
  }

  void resolveError(String msg) {
    if (!done) _completer.complete(_AdClaimOutcome(error: msg));
  }

  void resolveCancelled() {
    if (!done) _completer.complete(_AdClaimOutcome(cancelled: true));
  }

  Future<_AdClaimOutcome> wait() => _completer.future;
}

class _RoundResultDialog extends StatefulWidget {
  final bool isDark;
  final bool isAr;
  final bool won;
  final bool draw;
  final String? reason;
  final Color accentColor;
  final int score;
  final int elapsed;
  final int starsEarned;
  final bool starTankEmpty;
  final bool canDoubleStars;
  final bool canAdOnlyStars;
  final int adOnlyStars;
  final bool canLossAd;
  final int lossMinStars;
  final Map<String, dynamic>? lbBreakdown;
  final int? myWeekRank;
  final int initialWeekScore;
  final int initialStagePointsAdded;
  final List<Map<String, dynamic>> initialUnlockedStages;
  final int? nextStageNum;
  final int? nextStageTarget;
  final int? nextStageReward;
  final Future<_AdClaimOutcome> Function()? onWatchAdAndBoost;

  const _RoundResultDialog({
    required this.isDark,
    required this.isAr,
    required this.won,
    this.draw = false,
    this.reason,
    required this.accentColor,
    required this.score,
    required this.elapsed,
    required this.starsEarned,
    required this.starTankEmpty,
    required this.canDoubleStars,
    this.canAdOnlyStars = false,
    this.adOnlyStars = 12,
    required this.canLossAd,
    required this.lossMinStars,
    this.lbBreakdown,
    this.myWeekRank,
    required this.initialWeekScore,
    required this.initialStagePointsAdded,
    required this.initialUnlockedStages,
    this.nextStageNum,
    this.nextStageTarget,
    this.nextStageReward,
    this.onWatchAdAndBoost,
  });

  @override
  State<_RoundResultDialog> createState() => _RoundResultDialogState();
}

class _RoundResultDialogState extends State<_RoundResultDialog> with TickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  bool _isBoosting = false;
  bool _boostDone = false;
  late int _roundStars;
  late int _weekScore;
  late int _stagePointsAdded;
  late List<Map<String, dynamic>> _unlockedStages;
  int? _nextStageNum;
  int? _nextStageTarget;
  int? _nextStageReward;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _roundStars = widget.starsEarned;
    _weekScore = widget.initialWeekScore;
    _stagePointsAdded = widget.initialStagePointsAdded;
    _unlockedStages = List<Map<String, dynamic>>.from(widget.initialUnlockedStages);
    _nextStageNum = widget.nextStageNum;
    _nextStageTarget = widget.nextStageTarget;
    _nextStageReward = widget.nextStageReward;
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  Future<void> _triggerBoost() async {
    if (_isBoosting || _boostDone || widget.onWatchAdAndBoost == null) return;
    HapticFeedback.lightImpact();
    setState(() {
      _isBoosting = true;
      _notice = null;
    });

    final outcome = await widget.onWatchAdAndBoost!();
    if (!mounted) return;

    if (outcome.starsAdded != null) {
      HapticFeedback.mediumImpact();
      setState(() {
        _isBoosting = false;
        _boostDone = true;
        _roundStars += outcome.starsAdded!;
        _weekScore = outcome.newWeekScore ?? (_weekScore + outcome.starsAdded!);
        if (outcome.stagePointsAdded > 0) {
          _stagePointsAdded += outcome.stagePointsAdded;
          _unlockedStages = [..._unlockedStages, ...outcome.newlyUnlocked];
        }
        if (outcome.nextStageNum != null || outcome.newlyUnlocked.isNotEmpty) {
          _nextStageNum = outcome.nextStageNum;
          _nextStageTarget = outcome.nextStageTarget;
          _nextStageReward = outcome.nextStageReward;
        }
      });
    } else {
      setState(() {
        _isBoosting = false;
        _notice = outcome.error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final surface = widget.isDark ? AppColors.darkSurface : Colors.white;
    final textCol = widget.isDark ? Colors.white : const Color(0xFF0F172A);
    final mutedCol = widget.isDark ? Colors.white70 : Colors.black54;
    final showStars = _roundStars > 0;
    final showAdButton = !_boostDone &&
        widget.onWatchAdAndBoost != null &&
        (widget.canDoubleStars || widget.canAdOnlyStars || widget.canLossAd);
    final accent = widget.won
        ? const Color(0xFF10B981)
        : (widget.draw ? const Color(0xFF38BDF8) : widget.accentColor);
    final badgeColor = widget.won
        ? const Color(0xFF10B981)
        : (widget.draw ? const Color(0xFF38BDF8) : const Color(0xFFF59E0B));

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: _boostDone ? const Color(0xFFF59E0B) : accent.withValues(alpha: 0.48),
            width: 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: (_boostDone ? const Color(0xFFF59E0B) : accent).withValues(alpha: 0.18),
              blurRadius: 24,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: _pulseCtrl,
              builder: (_, __) {
                final scale = 1.0 + _pulseCtrl.value * 0.05;
                return Transform.scale(
                  scale: scale,
                  child: Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: badgeColor.withValues(alpha: 0.15),
                    ),
                    child: Icon(
                      widget.won
                          ? (_boostDone ? Icons.auto_awesome_rounded : Icons.emoji_events_rounded)
                          : (widget.draw
                              ? Icons.handshake_rounded
                              : (_boostDone ? Icons.star_rounded : Icons.sports_esports_rounded)),
                      size: 40,
                      color: badgeColor,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            Text(
              widget.won
                  ? (_boostDone
                      ? (widget.canAdOnlyStars
                          ? (widget.isAr ? '⭐ تم إضافة نجومك بنجاح!' : '⭐ Stars Added!')
                          : (widget.isAr ? '🎉 تم مضاعفة النجوم بنجاح!' : '🎉 Stars Doubled!'))
                      : (widget.isAr ? 'انتصار رائع!' : 'Victory!'))
                  : (widget.draw
                      ? (widget.isAr ? 'تعادل!' : 'Draw!')
                      : (_boostDone
                          ? (widget.isAr ? '⭐ تم تعويضك بالنجوم!' : '⭐ Stars Awarded!')
                          : (widget.isAr ? 'انتهت الجولة — حاول مجدداً' : 'Round Over — Try Again'))),
              textAlign: TextAlign.center,
              style: TextStyle(color: textCol, fontSize: 18.5, fontWeight: FontWeight.w900),
            ),
            if (widget.reason != null && widget.reason!.trim().isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                widget.reason!.trim(),
                textAlign: TextAlign.center,
                style: TextStyle(color: badgeColor, fontSize: 12.5, fontWeight: FontWeight.w800),
              ),
            ],
            const SizedBox(height: 5),
            Text(
              widget.isAr
                  ? 'النتيجة: ${widget.score} • المدة: ${widget.elapsed}ث'
                  : 'Score: ${widget.score} • ${widget.elapsed}s',
              style: TextStyle(color: mutedCol, fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
            if (showStars && _roundStars > 0) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.35)),
                ),
                child: Column(
                  children: [
                    Text(
                      widget.isAr
                          ? '+$_roundStars نجمة للمراحل ⭐'
                          : '+$_roundStars Stage Stars ⭐',
                      style: const TextStyle(color: Color(0xFFF59E0B), fontSize: 16, fontWeight: FontWeight.w900),
                    ),
                    if (widget.won && widget.lbBreakdown != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        widget.isAr
                            ? 'أساسي ${widget.lbBreakdown!['base']} + سرعة ${widget.lbBreakdown!['speed_bonus']} + مهارة ${widget.lbBreakdown!['skill_bonus']}${_boostDone ? ' (×2)' : ''}'
                            : 'Base ${widget.lbBreakdown!['base']} + Speed ${widget.lbBreakdown!['speed_bonus']} + Skill ${widget.lbBreakdown!['skill_bonus']}${_boostDone ? ' (2x)' : ''}',
                        style: TextStyle(color: mutedCol, fontSize: 10.8, fontWeight: FontWeight.w600),
                      ),
                    ],
                    if (_nextStageNum != null && _nextStageTarget != null && _nextStageReward != null) ...[
                      const SizedBox(height: 5),
                      Text(
                        widget.isAr
                            ? 'المرحلة $_nextStageNum: متبقي ${(_nextStageTarget! - _weekScore).clamp(0, _nextStageTarget!)} ⭐ لربح +$_nextStageReward نقطة'
                            : 'Stage $_nextStageNum: ${(_nextStageTarget! - _weekScore).clamp(0, _nextStageTarget!)} ⭐ left for +$_nextStageReward pts',
                        style: TextStyle(color: textCol.withValues(alpha: 0.8), fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            if (_stagePointsAdded > 0) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.45)),
                ),
                child: Text(
                  widget.isAr
                      ? '🎊 تخطيت ${_unlockedStages.length} مرحلة! +$_stagePointsAdded نقطة لمحفظتك'
                      : '🎊 Stage Cleared! +$_stagePointsAdded wallet pts added!',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xFF10B981), fontSize: 12.5, fontWeight: FontWeight.w900),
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
            const SizedBox(height: 16),
            if (showAdButton) ...[
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton.icon(
                  onPressed: _isBoosting ? null : _triggerBoost,
                  icon: _isBoosting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.play_circle_fill_rounded, color: Colors.white),
                  label: Text(
                    _isBoosting
                        ? (widget.isAr ? 'جاري تحميل الإعلان...' : 'Loading Ad...')
                        : (widget.canAdOnlyStars
                            ? (widget.isAr
                                ? 'شاهد إعلان واكسب +${widget.adOnlyStars} ⭐'
                                : 'Watch Ad & Earn +${widget.adOnlyStars} ⭐')
                            : (widget.won
                                ? (widget.isAr
                                    ? 'شاهد إعلان وضاعف النجوم (+${widget.starsEarned} ⭐)'
                                    : 'Watch Ad to Double (+${widget.starsEarned} ⭐)')
                                : (widget.isAr
                                    ? 'شاهد إعلان واحصل على +${widget.lossMinStars} ⭐'
                                    : 'Watch Ad for +${widget.lossMinStars} ⭐'))),
                    style: const TextStyle(color: Colors.white, fontSize: 13.2, fontWeight: FontWeight.w900),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF59E0B),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 3,
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isBoosting ? null : () => Navigator.of(context).pop('replay'),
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
                    onPressed: _isBoosting ? null : () => Navigator.of(context).pop('close'),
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
        ),
      ),
    );
  }
}

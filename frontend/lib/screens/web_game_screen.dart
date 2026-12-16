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
  final Color accentColor;
  final bool adsSupportedCountry;
  final int initialRemainingClaims;
  final int initialComboProgress;
  final bool initialIsNextCombo;

  const WebGameScreen({
    super.key,
    required this.gameKey,
    required this.title,
    required this.assetPath,
    required this.minSeconds,
    required this.minScore,
    required this.accentColor,
    required this.adsSupportedCountry,
    required this.initialRemainingClaims,
    required this.initialComboProgress,
    required this.initialIsNextCombo,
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
  late int _comboProgress;
  late bool _isNextCombo;

  @override
  void initState() {
    super.initState();
    _adsSupported = widget.adsSupportedCountry;
    _remainingClaims = widget.initialRemainingClaims;
    _comboProgress = widget.initialComboProgress;
    _isNextCombo = widget.initialIsNextCombo;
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

    AdHelper.loadRewardedAd();
    AdHelper.loadInterstitialAd();

    if (!mounted) return;
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final token = auth.token;
    if (!auth.isGuest && token != null && _adsSupported && _remainingClaims > 0) {
      final res = await ApiService.startGameSession(token, widget.gameKey);
      if (mounted && res['status'] == 'success') {
        setState(() {
          _sessionToken = res['session_token'] as String?;
          _remainingClaims = (res['remaining_claims'] ?? _remainingClaims) as int;
          _comboProgress = (res['combo_progress'] ?? _comboProgress) as int;
          _isNextCombo = res['is_next_combo'] == true;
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

    final canClaimBox = won &&
        !auth.isGuest &&
        auth.token != null &&
        _adsSupported &&
        _remainingClaims > 0 &&
        _sessionToken != null;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        bool isClaimingAd = false;
        String? adNotice;

        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final surface = isDark ? AppColors.darkSurface : Colors.white;
            final textCol = isDark ? Colors.white : const Color(0xFF0F172A);
            final mutedCol = isDark ? Colors.white70 : Colors.black54;

            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(horizontal: 22),
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: canClaimBox
                        ? (_isNextCombo
                            ? const Color(0xFFF59E0B)
                            : widget.accentColor.withValues(alpha: 0.6))
                        : Colors.white12,
                    width: 1.5,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: (canClaimBox ? const Color(0xFFF59E0B) : widget.accentColor)
                            .withValues(alpha: 0.14),
                      ),
                      child: Icon(
                        canClaimBox
                            ? Icons.card_giftcard_rounded
                            : (won ? Icons.emoji_events_rounded : Icons.sports_esports_rounded),
                        size: 42,
                        color: canClaimBox ? const Color(0xFFF59E0B) : widget.accentColor,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      canClaimBox
                          ? (_isNextCombo
                              ? (isAr ? 'صندوق الكومبو الذهبي جاهز!' : 'Golden Combo Box Ready!')
                              : (isAr ? 'أحسنت! صندوق نقاطك جاهز' : 'Well Done! Mystery Box Ready'))
                          : (won
                              ? (isAr ? 'اكتملت الجولة بنجاح!' : 'Round Completed!')
                              : (isAr ? 'انتهت الجولة — حاول مجدداً' : 'Round Over — Try Again')),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: textCol,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isAr
                          ? 'نتيجة المرحلة: $score • المدة: $elapsed ثانية'
                          : 'Stage Score: $score • Duration: ${elapsed}s',
                      style: TextStyle(color: mutedCol, fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 12),
                    if (canClaimBox) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.3)),
                        ),
                        child: Text(
                          isAr
                              ? '🎁 صندوق نيشان يمنحك +1 إلى +5 نقاط محفظة حقيقية (تُستخدم لشحن ألعابك مجاناً)'
                              : '🎁 Grants +1 to +5 real Nishan Wallet points for free game topups',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFFF59E0B),
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            height: 1.35,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isAr
                            ? 'شاهد إعلاناً قصيراً لفتح الصندوق وكشف جائزتك المضمونة فوراً.'
                            : 'Watch a short rewarded video to open your guaranteed point box.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: mutedCol, fontSize: 12.5, height: 1.4),
                      ),
                    ]
                    else
                      Text(
                        auth.isGuest
                            ? (isAr
                                ? 'سجّل الدخول بحسابك لجمع النقاط من الصناديق.'
                                : 'Sign in to earn points from mystery boxes.')
                            : (!_adsSupported
                                ? (isAr
                                    ? 'أنت تلعب في وضع الترفيه المجاني؛ يمكنك كسب نقاط ولاء من طلبات الشحن في المتجر.'
                                    : 'Playing in Fun Mode. Earn loyalty points on store topups.')
                                : (_remainingClaims <= 0
                                    ? (isAr
                                        ? 'وصلت للحد اليومي لصناديق المكافآت. استمتع باللعب للترفيه وعد غداً!'
                                        : 'Daily reward box cap reached. Enjoy free play or return tomorrow!')
                                    : (isAr
                                        ? 'حقّق هدف المرحلة والمدة المطلوبة لفتح صندوق النقاط.'
                                        : 'Reach the stage score & duration target to unlock the box.'))),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: mutedCol, fontSize: 12.5, height: 1.4),
                      ),
                    if (adNotice != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.orange.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          adNotice!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.orangeAccent,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    if (canClaimBox) ...[
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton.icon(
                          onPressed: isClaimingAd
                              ? null
                              : () {
                                  setModalState(() {
                                    isClaimingAd = true;
                                    adNotice = null;
                                  });
                                  AdHelper.showRewardedAd(
                                    () async {
                                      final claimRes = await ApiService.claimGameSession(
                                        auth.token!,
                                        sessionToken: _sessionToken!,
                                        score: score,
                                        won: true,
                                      );
                                      await auth.refreshProfile();
                                      if (!mounted) return;
                                      if (claimRes['status'] == 'success') {
                                        final pts = (claimRes['points_won'] ?? 1) as int;
                                        final combo = claimRes['is_combo_box'] == true;
                                        setState(() {
                                          _remainingClaims =
                                              (claimRes['remaining_claims'] ?? (_remainingClaims - 1)) as int;
                                          _comboProgress = (claimRes['combo_progress'] ?? 0) as int;
                                          _isNextCombo = claimRes['is_next_combo'] == true;
                                        });
                                        if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                                        await _showBoxResultDialog(pts, combo);
                                      } else {
                                        setModalState(() {
                                          isClaimingAd = false;
                                          adNotice = claimRes['message']?.toString() ??
                                              (isAr ? 'تعذر استلام المكافأة.' : 'Could not claim reward.');
                                        });
                                      }
                                    },
                                    () {
                                      if (dialogCtx.mounted) {
                                        setModalState(() => isClaimingAd = false);
                                      }
                                    },
                                    onAdNotReady: () {
                                      if (dialogCtx.mounted) {
                                        setModalState(() {
                                          isClaimingAd = false;
                                          adNotice = isAr
                                              ? 'الإعلان قيد التجهيز — اضغط مرة أخرى بعد ثوانٍ دون خسارة فوزك.'
                                              : 'Ad is still loading — tap again in a few seconds.';
                                        });
                                      }
                                    },
                                    onVpnDetected: () {
                                      if (dialogCtx.mounted) {
                                        setModalState(() {
                                          isClaimingAd = false;
                                          adNotice = isAr
                                              ? 'يرجى إيقاف الـ VPN لفتح صندوق المكافأة.'
                                              : 'Please disable VPN to open reward boxes.';
                                        });
                                      }
                                    },
                                  );
                                },
                          icon: isClaimingAd
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.play_circle_fill_rounded, color: Colors.white),
                          label: Text(
                            isClaimingAd
                                ? (isAr ? 'جاري تجهيز الإعلان...' : 'Loading Ad...')
                                : (isAr ? 'شاهد إعلاناً وافتح الصندوق' : 'Watch Ad & Open Box'),
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFF59E0B),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: isClaimingAd
                                ? null
                                : () async {
                                    Navigator.of(dialogCtx).pop();
                                    _roundDialogOpen = false;
                                    await _restartRound(triggerTransitionAd: true);
                                  },
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: Text(isAr ? 'لعب مجدداً' : 'Play Again'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextButton(
                            onPressed: isClaimingAd
                                ? null
                                : () async {
                                    Navigator.of(dialogCtx).pop();
                                    _roundDialogOpen = false;
                                    await AdHelper.maybeShowGameTransitionInterstitial(
                                      context,
                                      authToken: auth.token,
                                    );
                                    if (mounted) Navigator.of(context).pop();
                                  },
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: Text(isAr ? 'الخروج' : 'Exit'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    _roundDialogOpen = false;
  }

  Future<void> _showBoxResultDialog(int pointsWon, bool isComboBox) async {
    if (!mounted) return;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isDark = Provider.of<ThemeProvider>(context, listen: false).isDark;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isComboBox ? Icons.auto_awesome_rounded : Icons.monetization_on_rounded,
              color: const Color(0xFFF59E0B),
              size: 28,
            ),
            const SizedBox(width: 8),
            Text(
              isComboBox
                  ? (isAr ? 'صندوق الكومبو الذهبي!' : 'Golden Combo Box!')
                  : (isAr ? 'تم فتح الصندوق!' : 'Box Opened!'),
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '+$pointsWon ${isAr ? 'نقطة' : 'pts'}',
              style: const TextStyle(
                color: Color(0xFFF59E0B),
                fontSize: 38,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isAr
                  ? 'تمت إضافة المكافأة إلى رصيدك مباشرة.'
                  : 'Added directly to your Nishan points balance.',
              textAlign: TextAlign.center,
              style: TextStyle(color: isDark ? Colors.white70 : Colors.black54, fontSize: 13),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              if (mounted) Navigator.of(context).pop();
            },
            child: Text(isAr ? 'العودة' : 'Done'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              await _restartRound(triggerTransitionAd: false);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: widget.accentColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(isAr ? 'جولة جديدة' : 'New Round'),
          ),
        ],
      ),
    );
    if (mounted) {
      AppNotifications.showSuccess(
        context,
        isAr ? '🎉 تمت إضافة +$pointsWon نقطة إلى حسابك' : '🎉 Added +$pointsWon points to your balance',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';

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
                color: (_adsSupported ? const Color(0xFFF59E0B) : Colors.blueGrey)
                    .withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _adsSupported ? Icons.card_giftcard_rounded : Icons.sports_esports_rounded,
                    size: 15,
                    color: _adsSupported ? const Color(0xFFF59E0B) : Colors.blueGrey,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    _adsSupported
                        ? '$_remainingClaims'
                        : (isAr ? 'ترفيه' : 'Fun'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: _adsSupported ? const Color(0xFFF59E0B) : Colors.blueGrey,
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
          if (_isLoadingPage)
            const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}

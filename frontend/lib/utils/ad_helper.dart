import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:unity_ads_plugin/unity_ads_plugin.dart';

import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import 'vpn_checker.dart';

class AdHelper {
  // Unity Ads Config (synced from Backend Settings before init)
  static String androidGameId = '800539745';
  static String iosGameId = '800539746';

  static String interstitialAdUnitId = 'BP_Interstitial_Android';
  static String rewardedAdUnitId = 'BP_Rewarded_Android';
  static String bannerAdUnitId = 'BP_Banner_Android';
  static bool testMode = false;

  static DateTime _lastAdShownTime =
      DateTime.now().subtract(const Duration(minutes: 5));
  static DateTime _lastCheckerAdTime =
      DateTime.now().subtract(const Duration(minutes: 5));
  static int _activityCount = 0;
  static int _gameTransitionsWithoutAd = 0;
  static bool _isInitialized = false;
  static bool _isRewardedReady = false;
  static bool _isInterstitialReady = false;
  static bool _loadingRewarded = false;
  static bool _loadingInterstitial = false;
  static int _rewardedAdFailedCount = 0;
  static Completer<bool>? _initCompleter;
  static String? _initializedSignature;
  static String lastDiagnostic = 'idle';

  static bool get isRewardedReady => _isRewardedReady;
  static bool get isInterstitialReady => _isInterstitialReady;

  static String get _activeGameId => Platform.isAndroid ? androidGameId : iosGameId;

  /// Fetches live Unity configuration from backend once before initializing the SDK.
  static Future<bool> syncAndInitialize() async {
    try {
      final res = await ApiService.getAdConfig();
      if (res['status'] == 'success' && res['unity_config'] is Map) {
        final cfg = Map<String, dynamic>.from(res['unity_config'] as Map);
        final nextAndroid = cfg['android_game_id']?.toString().trim();
        final nextIos = cfg['ios_game_id']?.toString().trim();
        final nextRewarded = cfg['rewarded_id']?.toString().trim();
        final nextInterstitial = cfg['interstitial_id']?.toString().trim();
        final nextTestMode = cfg['test_mode'];
        if (nextAndroid != null && nextAndroid.isNotEmpty) androidGameId = nextAndroid;
        if (nextIos != null && nextIos.isNotEmpty) iosGameId = nextIos;
        if (nextRewarded != null && nextRewarded.isNotEmpty) rewardedAdUnitId = nextRewarded;
        if (nextInterstitial != null && nextInterstitial.isNotEmpty) {
          interstitialAdUnitId = nextInterstitial;
        }
        if (nextTestMode is bool) testMode = nextTestMode;
      }
    } catch (_) {}
    return initialize();
  }

  /// Updates Unity Ads IDs / Test Mode dynamically from server config and re-initializes if changed.
  static Future<void> applyServerConfig(Map<String, dynamic>? cfg) async {
    if (cfg == null) return;
    final nextAndroid = cfg['android_game_id']?.toString().trim();
    final nextIos = cfg['ios_game_id']?.toString().trim();
    final nextRewarded = cfg['rewarded_id']?.toString().trim();
    final nextInterstitial = cfg['interstitial_id']?.toString().trim();
    final nextTestMode = cfg['test_mode'];

    bool changed = false;
    if (nextAndroid != null && nextAndroid.isNotEmpty && nextAndroid != androidGameId) {
      androidGameId = nextAndroid;
      changed = true;
    }
    if (nextIos != null && nextIos.isNotEmpty && nextIos != iosGameId) {
      iosGameId = nextIos;
      changed = true;
    }
    if (nextRewarded != null && nextRewarded.isNotEmpty && nextRewarded != rewardedAdUnitId) {
      rewardedAdUnitId = nextRewarded;
      _isRewardedReady = false;
      _loadingRewarded = false;
    }
    if (nextInterstitial != null &&
        nextInterstitial.isNotEmpty &&
        nextInterstitial != interstitialAdUnitId) {
      interstitialAdUnitId = nextInterstitial;
      _isInterstitialReady = false;
      _loadingInterstitial = false;
    }
    if (nextTestMode is bool && nextTestMode != testMode) {
      testMode = nextTestMode;
      changed = true;
    }

    if (changed || !_isInitialized) {
      _isInitialized = false;
      _initCompleter = null;
      _isRewardedReady = false;
      _isInterstitialReady = false;
      _loadingRewarded = false;
      _loadingInterstitial = false;
      await initialize();
    }
  }

  /// Initialize Unity Ads and actually await its onComplete / onFailed callback (up to 12s).
  static Future<bool> initialize() async {
    final sig = '$_activeGameId|$testMode';
    if (_isInitialized && _initializedSignature == sig) return true;
    if (_initCompleter != null) {
      return _initCompleter!.future;
    }

    final completer = Completer<bool>();
    _initCompleter = completer;
    lastDiagnostic = 'initializing($_activeGameId,test=$testMode)';

    try {
      await UnityAds.init(
        gameId: _activeGameId,
        testMode: testMode,
        onComplete: () {
          debugPrint('Unity Ads Initialized (gameId=$_activeGameId, testMode=$testMode)');
          _isInitialized = true;
          _initializedSignature = sig;
          lastDiagnostic = 'ready($_activeGameId,test=$testMode)';
          if (!completer.isCompleted) completer.complete(true);
          loadInterstitialAd();
          loadRewardedAd();
        },
        onFailed: (error, message) {
          debugPrint('Unity Ads Initialization Failed: $error - $message');
          _isInitialized = false;
          _initCompleter = null;
          lastDiagnostic = 'init_failed:${error.name}:$message';
          if (!completer.isCompleted) completer.complete(false);
        },
      );
      return await completer.future.timeout(
        const Duration(seconds: 12),
        onTimeout: () {
          _initCompleter = null;
          if (!_isInitialized) {
            lastDiagnostic = 'init_timeout($_activeGameId)';
          }
          return _isInitialized;
        },
      );
    } catch (e) {
      debugPrint('Unity Ads Init Exception: $e');
      _isInitialized = false;
      _initCompleter = null;
      lastDiagnostic = 'init_exc:$e';
      if (!completer.isCompleted) completer.complete(false);
      return false;
    }
  }

  static Future<void> loadInterstitialAd() async {
    if (_loadingInterstitial) return;
    final ok = await initialize();
    if (!ok || _loadingInterstitial) return;

    _loadingInterstitial = true;
    Future.delayed(const Duration(seconds: 12), () {
      if (_loadingInterstitial && !_isInterstitialReady) {
        _loadingInterstitial = false;
      }
    });

    await UnityAds.load(
      placementId: interstitialAdUnitId,
      onComplete: (placementId) {
        _loadingInterstitial = false;
        _isInterstitialReady = true;
        debugPrint('Unity Interstitial Ad Loaded & Cached');
      },
      onFailed: (placementId, error, message) {
        _loadingInterstitial = false;
        _isInterstitialReady = false;
        lastDiagnostic = 'inter_load_failed:${error.name}:$message';
        debugPrint('Unity Interstitial Load Failed: $error - $message');
        Future.delayed(const Duration(seconds: 12), loadInterstitialAd);
      },
    );
  }

  static Future<void> loadRewardedAd() async {
    if (_loadingRewarded) return;
    final ok = await initialize();
    if (!ok || _loadingRewarded) return;

    _loadingRewarded = true;
    Future.delayed(const Duration(seconds: 12), () {
      if (_loadingRewarded && !_isRewardedReady) {
        _loadingRewarded = false;
      }
    });

    await UnityAds.load(
      placementId: rewardedAdUnitId,
      onComplete: (placementId) {
        _loadingRewarded = false;
        _isRewardedReady = true;
        lastDiagnostic = 'rewarded_ready';
        debugPrint('Unity Rewarded Ad Loaded & Cached (Ready to show!)');
      },
      onFailed: (placementId, error, message) {
        _loadingRewarded = false;
        _isRewardedReady = false;
        lastDiagnostic = 'reward_load_failed:${error.name}:$message';
        debugPrint('Unity Rewarded Load Failed: $error - $message');
        Future.delayed(const Duration(seconds: 8), loadRewardedAd);
      },
    );
  }

  /// Wait briefly for a preloaded Rewarded Ad if one is still caching.
  static Future<bool> ensureRewardedReady({
    Duration timeout = const Duration(seconds: 6),
  }) async {
    final ok = await initialize();
    if (!ok) return false;
    if (_isRewardedReady) return true;
    unawaited(loadRewardedAd());

    final deadline = DateTime.now().add(timeout);
    while (!_isRewardedReady && DateTime.now().isBefore(deadline)) {
      await Future.delayed(const Duration(milliseconds: 220));
    }
    return _isRewardedReady;
  }

  static Future<bool> ensureInterstitialReady({
    Duration timeout = const Duration(milliseconds: 1800),
  }) async {
    final ok = await initialize();
    if (!ok) return false;
    if (_isInterstitialReady) return true;
    unawaited(loadInterstitialAd());

    final deadline = DateTime.now().add(timeout);
    while (!_isInterstitialReady && DateTime.now().isBefore(deadline)) {
      await Future.delayed(const Duration(milliseconds: 180));
    }
    return _isInterstitialReady;
  }

  /// Country-level ad blocking removed so ads work in all countries including Yemen.
  static Future<bool> isCountryBlockedForAds() async {
    return false;
  }

  static Future<bool> _shouldBlockVpn() async {
    // Allow developer testing even over proxy/VPN while Unity Test Mode is active.
    if (testMode) return false;
    return VpnChecker.isVpnActive();
  }

  static bool _isAdminUser(BuildContext context) {
    if (testMode) return false;
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      return authProvider.user?.isAdmin == true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _showInterstitialInternal({String? authToken}) async {
    if (!_isInterstitialReady) {
      unawaited(loadInterstitialAd());
      return;
    }

    _isInterstitialReady = false;
    _lastAdShownTime = DateTime.now();
    _activityCount = 0;
    _gameTransitionsWithoutAd = 0;

    final completer = Completer<void>();
    await UnityAds.showVideoAd(
      placementId: interstitialAdUnitId,
      onComplete: (placementId) {
        _lastAdShownTime = DateTime.now();
        loadInterstitialAd();
        if (authToken != null && authToken.isNotEmpty) {
          ApiService.trackInterstitialAd(authToken);
        }
        if (!completer.isCompleted) completer.complete();
      },
      onSkipped: (placementId) {
        _lastAdShownTime = DateTime.now();
        loadInterstitialAd();
        if (authToken != null && authToken.isNotEmpty) {
          ApiService.trackInterstitialAd(authToken);
        }
        if (!completer.isCompleted) completer.complete();
      },
      onFailed: (placementId, error, message) {
        lastDiagnostic = 'inter_show_failed:${error.name}:$message';
        loadInterstitialAd();
        if (!completer.isCompleted) completer.complete();
      },
    );
    await completer.future.timeout(const Duration(seconds: 35), onTimeout: () {});
  }

  /// Non-blocking ad attempt when user verifies an account in Account Checker.
  /// Enforces a minimum 2.5-minute cooldown between checker interstitials.
  static Future<void> tryShowCheckerAdGracefully({
    Duration maxWait = const Duration(milliseconds: 1200),
    String? authToken,
  }) async {
    try {
      final now = DateTime.now();
      if (now.difference(_lastCheckerAdTime).inSeconds < 150 ||
          now.difference(_lastAdShownTime).inSeconds < 90) {
        return;
      }
      if (await _shouldBlockVpn()) return;
      final ready = await ensureInterstitialReady(timeout: maxWait);
      if (ready) {
        _lastCheckerAdTime = DateTime.now();
        await _showInterstitialInternal(authToken: authToken);
      }
    } catch (_) {}
  }

  /// Non-blocking Rewarded Ad attempt for unlocking Collectible Account Card download.
  /// Never blocks saving/viewing the card if no ad fills or network fails.
  static Future<bool> tryShowRewardedWithGrace({
    Duration maxWait = const Duration(seconds: 3),
  }) async {
    try {
      if (await _shouldBlockVpn()) return false;
      final ready = await ensureRewardedReady(timeout: maxWait);
      if (!ready) return false;

      _isRewardedReady = false;
      final completer = Completer<bool>();
      await UnityAds.showVideoAd(
        placementId: rewardedAdUnitId,
        onComplete: (placementId) {
          _rewardedAdFailedCount = 0;
          _lastAdShownTime = DateTime.now();
          loadRewardedAd();
          if (!completer.isCompleted) completer.complete(true);
        },
        onSkipped: (placementId) {
          _lastAdShownTime = DateTime.now();
          loadRewardedAd();
          if (!completer.isCompleted) completer.complete(false);
        },
        onFailed: (placementId, error, message) {
          lastDiagnostic = 'reward_show_failed:${error.name}:$message';
          loadRewardedAd();
          if (!completer.isCompleted) completer.complete(false);
        },
      );
      return await completer.future.timeout(
        const Duration(seconds: 45),
        onTimeout: () => false,
      );
    } catch (_) {
      return false;
    }
  }

  /// Policy-compliant Interstitial ONLY at natural transitions between finished rounds.
  static Future<void> maybeShowGameTransitionInterstitial(
    BuildContext context, {
    String? authToken,
  }) async {
    _gameTransitionsWithoutAd++;

    if (_isAdminUser(context)) return;
    // Always enforce at least 3 round transitions & 3 minutes between passive interstitials.
    if (_gameTransitionsWithoutAd < 3) return;

    const minSecondsBetweenAds = 180;
    if (DateTime.now().difference(_lastAdShownTime).inSeconds <
        minSecondsBetweenAds) {
      return;
    }

    if (await _shouldBlockVpn()) return;

    await _showInterstitialInternal(authToken: authToken);
  }

  /// Gentle Rewards navigation Interstitial with strict 5-minute cooldown (never on Top-Up screens).
  static void recordActivityAndMaybeShow(BuildContext context) async {
    _activityCount++;

    final timePassed = DateTime.now().difference(_lastAdShownTime);
    const cooldownLimit = 300; // 5 minutes minimum between passive nav ads
    if (timePassed.inSeconds < cooldownLimit) return;

    const activityLimit = 10;
    if (_activityCount < activityLimit) return;

    if (_isAdminUser(context)) return;
    if (await _shouldBlockVpn()) return;

    final random = Random();
    const double prob = 0.45;
    if (random.nextDouble() < prob) {
      String? token;
      try {
        if (context.mounted) {
          token = Provider.of<AuthProvider>(context, listen: false).token;
        }
      } catch (_) {}
      await _showInterstitialInternal(authToken: token);
    } else {
      unawaited(loadInterstitialAd());
    }
  }

  /// Show Rewarded Ad (pre-waits briefly if still caching) and invoke callback only on full view.
  static void showRewardedAd(
    Function onRewardEarned,
    Function onAdFailedOrClosed, {
    Function? onAdNotReady,
    Function? onVpnDetected,
    Function? onExcessiveFails,
  }) async {
    if (await _shouldBlockVpn()) {
      if (onVpnDetected != null) {
        onVpnDetected();
      } else if (onAdNotReady != null) {
        onAdNotReady();
      } else {
        onAdFailedOrClosed();
      }
      return;
    }

    final ready = await ensureRewardedReady(timeout: const Duration(seconds: 6));
    if (!ready) {
      _rewardedAdFailedCount++;
      if (_rewardedAdFailedCount >= 10 && onExcessiveFails != null) {
        onExcessiveFails();
      } else if (onAdNotReady != null) {
        onAdNotReady();
      } else {
        onAdFailedOrClosed();
      }
      return;
    }

    _isRewardedReady = false;

    await UnityAds.showVideoAd(
      placementId: rewardedAdUnitId,
      onComplete: (placementId) async {
        _rewardedAdFailedCount = 0;
        _lastAdShownTime = DateTime.now();
        _gameTransitionsWithoutAd = 0;
        await onRewardEarned();
        onAdFailedOrClosed();
        loadRewardedAd();
      },
      onSkipped: (placementId) {
        _lastAdShownTime = DateTime.now();
        onAdFailedOrClosed();
        loadRewardedAd();
      },
      onFailed: (placementId, error, message) {
        debugPrint('Unity Rewarded Show Failed: $error - $message');
        lastDiagnostic = 'reward_show_failed:${error.name}:$message';
        _rewardedAdFailedCount++;
        if (_rewardedAdFailedCount >= 10 && onExcessiveFails != null) {
          onExcessiveFails();
        } else if (onAdNotReady != null) {
          onAdNotReady();
        } else {
          onAdFailedOrClosed();
        }
        loadRewardedAd();
      },
    );
  }
}

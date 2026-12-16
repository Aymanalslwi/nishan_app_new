import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unity_ads_plugin/unity_ads_plugin.dart';

import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import 'vpn_checker.dart';

class AdHelper {
  // Unity Ads IDs
  static const String androidGameId = '800194630';
  static const String iosGameId = '800194631';

  static const String interstitialAdUnitId = 'Interstitial_Android';
  static const String rewardedAdUnitId = 'Rewarded_Android';
  static const String bannerAdUnitId = 'Banner_Android';

  static DateTime _lastAdShownTime =
      DateTime.now().subtract(const Duration(minutes: 5));
  static int _activityCount = 0;
  static int _gameTransitionsWithoutAd = 0;
  static bool _isInitialized = false;
  static bool _isRewardedReady = false;
  static bool _isInterstitialReady = false;
  static bool _loadingRewarded = false;
  static bool _loadingInterstitial = false;
  static int _rewardedAdFailedCount = 0;

  static bool get isRewardedReady => _isRewardedReady;
  static bool get isInterstitialReady => _isInterstitialReady;

  /// Initialize Unity Ads with pre-caching for Rewarded and Interstitial placements.
  static Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      await UnityAds.init(
        gameId: Platform.isAndroid ? androidGameId : iosGameId,
        testMode: false,
        onComplete: () {
          debugPrint('Unity Ads Initialized Successfully! Pre-caching ads...');
          _isInitialized = true;
          loadInterstitialAd();
          loadRewardedAd();
        },
        onFailed: (error, message) {
          debugPrint('Unity Ads Initialization Failed: $error - $message');
        },
      );
    } catch (e) {
      debugPrint('Unity Ads Init Exception: $e');
    }
  }

  static void loadInterstitialAd() {
    if (_loadingInterstitial) return;
    _loadingInterstitial = true;
    UnityAds.load(
      placementId: interstitialAdUnitId,
      onComplete: (placementId) {
        _loadingInterstitial = false;
        _isInterstitialReady = true;
        debugPrint('Unity Interstitial Ad Loaded & Cached');
      },
      onFailed: (placementId, error, message) {
        _loadingInterstitial = false;
        _isInterstitialReady = false;
        debugPrint('Unity Interstitial Load Failed: $error - $message');
        Future.delayed(const Duration(seconds: 15), loadInterstitialAd);
      },
    );
  }

  static void loadRewardedAd() {
    if (_loadingRewarded) return;
    _loadingRewarded = true;
    UnityAds.load(
      placementId: rewardedAdUnitId,
      onComplete: (placementId) {
        _loadingRewarded = false;
        _isRewardedReady = true;
        debugPrint('Unity Rewarded Ad Loaded & Cached (Ready to show!)');
      },
      onFailed: (placementId, error, message) {
        _loadingRewarded = false;
        _isRewardedReady = false;
        debugPrint('Unity Rewarded Load Failed: $error - $message');
        Future.delayed(const Duration(seconds: 10), loadRewardedAd);
      },
    );
  }

  /// Wait briefly for a preloaded Rewarded Ad if one is still caching.
  static Future<bool> ensureRewardedReady({
    Duration timeout = const Duration(seconds: 5),
  }) async {
    if (!_isInitialized) {
      await initialize();
    }
    if (_isRewardedReady) return true;
    loadRewardedAd();

    final deadline = DateTime.now().add(timeout);
    while (!_isRewardedReady && DateTime.now().isBefore(deadline)) {
      await Future.delayed(const Duration(milliseconds: 250));
    }
    return _isRewardedReady;
  }

  /// Check if the user's country is blocked for ads (Yemen, Sudan, Somalia, Syria).
  static Future<bool> isCountryBlockedForAds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final country = prefs.getString('user_country')?.toLowerCase() ?? '';

      const blockedCountries = [
        'yemen', 'ye', 'اليمن',
        'sudan', 'sd', 'السودان',
        'somalia', 'so', 'الصومال',
        'syria', 'sy', 'سوريا',
      ];

      for (final blocked in blockedCountries) {
        if (country.contains(blocked)) {
          return true;
        }
      }
    } catch (_) {}
    return false;
  }

  static bool _isAdminUser(BuildContext context) {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      return authProvider.user?.isAdmin == true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _showInterstitialInternal({String? authToken}) async {
    if (!_isInterstitialReady) {
      loadInterstitialAd();
      return;
    }

    _isInterstitialReady = false;
    _lastAdShownTime = DateTime.now();
    _activityCount = 0;
    _gameTransitionsWithoutAd = 0;

    UnityAds.showVideoAd(
      placementId: interstitialAdUnitId,
      onComplete: (placementId) {
        _lastAdShownTime = DateTime.now();
        loadInterstitialAd();
        if (authToken != null && authToken.isNotEmpty) {
          ApiService.trackInterstitialAd(authToken);
        }
      },
      onSkipped: (placementId) {
        _lastAdShownTime = DateTime.now();
        loadInterstitialAd();
        if (authToken != null && authToken.isNotEmpty) {
          ApiService.trackInterstitialAd(authToken);
        }
      },
      onFailed: (placementId, error, message) {
        loadInterstitialAd();
      },
    );
  }

  /// Policy-compliant Interstitial ONLY at natural transitions between finished rounds.
  /// Never shown mid-game and never shown back-to-back after a Rewarded Ad.
  static Future<void> maybeShowGameTransitionInterstitial(
    BuildContext context, {
    String? authToken,
  }) async {
    _gameTransitionsWithoutAd++;

    if (_isAdminUser(context)) return;
    if (_gameTransitionsWithoutAd < 2) return;

    const minSecondsBetweenAds = kDebugMode ? 60 : 120;
    if (DateTime.now().difference(_lastAdShownTime).inSeconds <
        minSecondsBetweenAds) {
      return;
    }

    if (await VpnChecker.isVpnActive()) return;
    if (await isCountryBlockedForAds()) return;

    await _showInterstitialInternal(authToken: authToken);
  }

  /// Store browsing transition Interstitial (high cooldown, non-intrusive).
  static void recordActivityAndMaybeShow(BuildContext context) async {
    _activityCount++;

    final timePassed = DateTime.now().difference(_lastAdShownTime);
    const cooldownLimit = kDebugMode ? 60 : 300;
    if (timePassed.inSeconds < cooldownLimit) return;

    const activityLimit = kDebugMode ? 4 : 6;
    if (_activityCount < activityLimit) return;

    if (_isAdminUser(context)) return;
    if (await VpnChecker.isVpnActive()) return;
    if (await isCountryBlockedForAds()) return;

    final random = Random();
    const double prob = kDebugMode ? 0.5 : 0.6;
    if (random.nextDouble() < prob) {
      String? token;
      try {
        if (context.mounted) {
          token = Provider.of<AuthProvider>(context, listen: false).token;
        }
      } catch (_) {}
      await _showInterstitialInternal(authToken: token);
    } else {
      loadInterstitialAd();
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
    if (await VpnChecker.isVpnActive()) {
      if (onVpnDetected != null) {
        onVpnDetected();
      } else if (onAdNotReady != null) {
        onAdNotReady();
      } else {
        onAdFailedOrClosed();
      }
      return;
    }

    if (await isCountryBlockedForAds()) {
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

    final ready = await ensureRewardedReady(timeout: const Duration(seconds: 5));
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

    UnityAds.showVideoAd(
      placementId: rewardedAdUnitId,
      onComplete: (placementId) async {
        _rewardedAdFailedCount = 0;
        _lastAdShownTime = DateTime.now();
        _gameTransitionsWithoutAd = 0; // Never follow Rewarded with Interstitial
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

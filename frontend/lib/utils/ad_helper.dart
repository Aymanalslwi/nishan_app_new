import 'dart:io';
import 'package:unity_ads_plugin/unity_ads_plugin.dart';
import 'dart:math';
import 'vpn_checker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AdHelper {
  // Unity Ads IDs
  static const String androidGameId = '800194630';
  static const String iosGameId = '800194631';
  
  static const String interstitialAdUnitId = 'Interstitial_Android';
  static const String rewardedAdUnitId = 'Rewarded_Android';
  static const String bannerAdUnitId = 'Banner_Android';

  static DateTime _lastAdShownTime = DateTime.now().subtract(const Duration(minutes: 5));
  static int _activityCount = 0;
  static bool _isInitialized = false;
  static int _rewardedAdFailedCount = 0;

  /// Initialize Unity Ads with instant pre-caching
  static Future<void> initialize() async {
    if (_isInitialized) return;
    
    try {
      await UnityAds.init(
        gameId: Platform.isAndroid ? androidGameId : iosGameId,
        testMode: false, // Real production ads everywhere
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

  /// Load Interstitial Ad (pre-cache)
  static void loadInterstitialAd() {
    UnityAds.load(
      placementId: interstitialAdUnitId,
      onComplete: (placementId) => debugPrint('Unity Interstitial Ad Loaded & Cached'),
      onFailed: (placementId, error, message) {
        debugPrint('Unity Interstitial Load Failed: $error - $message');
        // Retry loading after 15 seconds
        Future.delayed(const Duration(seconds: 15), () {
          loadInterstitialAd();
        });
      },
    );
  }

  /// Show Interstitial Ad (Randomly based on probability)
  static void showRandomInterstitialAd({double probability = 0.5}) async {
    final random = Random();
    if (random.nextDouble() > probability) {
      return; // Skip showing ad
    }

    bool isVpn = await VpnChecker.isVpnActive();
    if (isVpn) return; // Silent abort if VPN is active

    UnityAds.showVideoAd(
      placementId: interstitialAdUnitId,
      onComplete: (placementId) {
        loadInterstitialAd(); // Reload immediately for next time
      },
      onFailed: (placementId, error, message) {
        loadInterstitialAd();
      },
      onSkipped: (placementId) {
        loadInterstitialAd();
      },
    );
    _lastAdShownTime = DateTime.now();
    _activityCount = 0;
  }

  static void recordActivityAndMaybeShow(BuildContext context) async {
    _activityCount++;

    // 1. Cooldown check: 60s in testing, 300s (5 minutes) in production
    final timePassed = DateTime.now().difference(_lastAdShownTime);
    const cooldownLimit = kDebugMode ? 60 : 300;
    if (timePassed.inSeconds < cooldownLimit) {
      return;
    }

    // 2. Activity threshold: 4 actions in testing, 6 actions in production
    const activityLimit = kDebugMode ? 4 : 6;
    if (_activityCount < activityLimit) {
      return;
    }

    // 3. Admin protection: Ads are disabled for admin users
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      if (authProvider.user?.isAdmin == true) return;
    } catch (_) {}

    // 4. VPN check
    bool isVpn = await VpnChecker.isVpnActive();
    if (isVpn) return;

    // 5. Trigger showing of ad based on probability
    final random = Random();
    const double prob = kDebugMode ? 0.5 : 0.6;
    if (random.nextDouble() < prob) {
      UnityAds.showVideoAd(
        placementId: interstitialAdUnitId,
        onComplete: (placementId) {
          loadInterstitialAd();
        },
        onFailed: (placementId, error, message) {
          loadInterstitialAd();
        },
        onSkipped: (placementId) {
          loadInterstitialAd();
        },
      );
      _lastAdShownTime = DateTime.now();
      _activityCount = 0;
    } else {
      loadInterstitialAd();
    }
  }

  /// Load Rewarded Ad (pre-cache)
  static void loadRewardedAd() {
    UnityAds.load(
      placementId: rewardedAdUnitId,
      onComplete: (placementId) => debugPrint('Unity Rewarded Ad Loaded & Cached (Ready to show!)'),
      onFailed: (placementId, error, message) {
        debugPrint('Unity Rewarded Load Failed: $error - $message');
        // Retry pre-caching after 10 seconds so an ad is always ready in memory
        Future.delayed(const Duration(seconds: 10), () {
          loadRewardedAd();
        });
      },
    );
  }

  /// Check if the user's country is blocked for ads (e.g. Yemen, Sudan, Somalia, Syria)
  static Future<bool> isCountryBlockedForAds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final country = prefs.getString('user_country')?.toLowerCase() ?? '';
      
      final blockedCountries = [
        'yemen', 'ye', 'اليمن',
        'sudan', 'sd', 'السودان',
        'somalia', 'so', 'الصومال',
        'syria', 'sy', 'سوريا'
      ];
      
      for (String blocked in blockedCountries) {
        if (country.contains(blocked)) {
          return true;
        }
      }
    } catch (_) {}
    return false;
  }

  /// Show Rewarded Ad and trigger callback if rewarded
  static void showRewardedAd(
    Function onRewardEarned,
    Function onAdFailedOrClosed, {
    Function? onAdNotReady,
    Function? onVpnDetected,
    Function? onExcessiveFails,
  }) async {
    // 1. VPN check
    bool isVpn = await VpnChecker.isVpnActive();
    if (isVpn) {
      if (onVpnDetected != null) {
        onVpnDetected();
      } else if (onAdNotReady != null) {
        onAdNotReady();
      } else {
        onAdFailedOrClosed();
      }
      return;
    }

    // 2. Country check (Yemen block)
    bool isBlockedCountry = await isCountryBlockedForAds();
    if (isBlockedCountry) {
      _rewardedAdFailedCount++;
      if (_rewardedAdFailedCount >= 10) {
        if (onExcessiveFails != null) onExcessiveFails();
      } else {
        if (onAdNotReady != null) onAdNotReady();
      }
      return;
    }

    UnityAds.showVideoAd(
      placementId: rewardedAdUnitId,
      onComplete: (placementId) async {
        // User watched the whole video
        _rewardedAdFailedCount = 0; // Reset fail count on success
        await onRewardEarned();
        onAdFailedOrClosed(); // Clear loading state AFTER API call finishes
        loadRewardedAd(); // Immediately pre-cache next ad
      },
      onSkipped: (placementId) {
        // User skipped
        onAdFailedOrClosed();
        loadRewardedAd();
      },
      onFailed: (placementId, error, message) {
        debugPrint('Unity Rewarded Show Failed: $error - $message');
        _rewardedAdFailedCount++;
        if (_rewardedAdFailedCount >= 10) {
          if (onExcessiveFails != null) {
            onExcessiveFails();
          } else {
            onAdFailedOrClosed();
          }
        } else {
          if (onAdNotReady != null) {
            onAdNotReady();
          } else {
            onAdFailedOrClosed();
          }
        }
        loadRewardedAd();
      },
    );
  }
}

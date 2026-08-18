import 'dart:io';
import 'package:unity_ads_plugin/unity_ads_plugin.dart';
import 'dart:math';
import 'vpn_checker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import 'package:flutter/foundation.dart';

class AdHelper {
  // Unity Ads IDs
  static const String androidGameId = '800194630';
  static const String iosGameId = '800194631'; // Placeholder if needed
  
  static const String interstitialAdUnitId = 'Interstitial_Android';
  static const String rewardedAdUnitId = 'Rewarded_Android';
  static const String bannerAdUnitId = 'Banner_Android';

  static DateTime _lastAdShownTime = DateTime.now().subtract(const Duration(minutes: 5));
  static int _activityCount = 0;

  static bool _isInitialized = false;

  /// Initialize Unity Ads
  static Future<void> initialize() async {
    if (_isInitialized) return;
    
    await UnityAds.init(
      gameId: Platform.isAndroid ? androidGameId : iosGameId,
      testMode: kDebugMode, // Use test mode during development
      onComplete: () {
        debugPrint('Unity Ads Initialization Complete');
        _isInitialized = true;
        loadInterstitialAd();
        loadRewardedAd();
      },
      onFailed: (error, message) {
        debugPrint('Unity Ads Initialization Failed: $error - $message');
      },
    );
  }

  /// Load Interstitial Ad
  static void loadInterstitialAd() {
    UnityAds.load(
      placementId: interstitialAdUnitId,
      onComplete: (placementId) => debugPrint('Interstitial Ad Loaded'),
      onFailed: (placementId, error, message) => debugPrint('Interstitial Ad Failed to Load: $error - $message'),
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
        loadInterstitialAd(); // Reload for next time
      },
      onFailed: (placementId, error, message) {
        loadInterstitialAd();
      },
      onSkipped: (placementId) {
        loadInterstitialAd();
      }
    );
    _lastAdShownTime = DateTime.now();
    _activityCount = 0;
  }

  static void recordActivityAndMaybeShow(BuildContext context) async {
    _activityCount++;

    // 1. Cooldown check: 60s in testing, 300s (5 minutes) in production
    final timePassed = DateTime.now().difference(_lastAdShownTime);
    final cooldownLimit = kDebugMode ? 60 : 300;
    if (timePassed.inSeconds < cooldownLimit) {
      return;
    }

    // 2. Activity threshold: 4 actions in testing, 6 actions in production
    final activityLimit = kDebugMode ? 4 : 6;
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

    // 5. Trigger showing of ad based on probability (50% in testing, 60% in production)
    final random = Random();
    final double prob = kDebugMode ? 0.5 : 0.6;
    if (random.nextDouble() < prob) {
      // For Unity, we just show standard interstitial since rewarded is explicit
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
        }
      );
      _lastAdShownTime = DateTime.now();
      _activityCount = 0;
    } else {
      loadInterstitialAd();
    }
  }

  /// Load Rewarded Ad
  static void loadRewardedAd() {
    UnityAds.load(
      placementId: rewardedAdUnitId,
      onComplete: (placementId) => debugPrint('Rewarded Ad Loaded'),
      onFailed: (placementId, error, message) => debugPrint('Rewarded Ad Failed to Load: $error - $message'),
    );
  }

  static int _rewardedAdFailedCount = 0;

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
  static void showRewardedAd(Function onRewardEarned, Function onAdFailedOrClosed, {Function? onAdNotReady, Function? onVpnDetected, Function? onExcessiveFails}) async {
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
        _rewardedAdFailedCount = 0; // Reset on success
        await onRewardEarned();
        onAdFailedOrClosed(); // Clear loading state AFTER API call finishes
        loadRewardedAd();
      },
      onSkipped: (placementId) {
        // User skipped
        onAdFailedOrClosed();
        loadRewardedAd();
      },
      onFailed: (placementId, error, message) {
        _rewardedAdFailedCount++;
        if (_rewardedAdFailedCount >= 10) {
          if (onExcessiveFails != null) onExcessiveFails();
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

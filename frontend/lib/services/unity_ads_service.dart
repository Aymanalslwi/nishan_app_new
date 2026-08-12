import 'package:flutter/foundation.dart';
import 'package:unity_ads_plugin/unity_ads_plugin.dart';

class UnityAdsService {
  // Game IDs
  static const String androidGameId = '800194630';
  static const String iosGameId = '800194631'; // Update if needed
  
  // Ad Units
  static const String rewardedAdUnitId = 'Rewarded_Android';
  static const String interstitialAdUnitId = 'Interstitial_Android';
  static const String bannerAdUnitId = 'Banner_Android';

  // Initialization
  static Future<void> initialize() async {
    await UnityAds.init(
      gameId: androidGameId,
      testMode: kDebugMode, // Use test ads only in debug mode
      onComplete: () {
        debugPrint('Unity Ads Initialization Complete');
      },
      onFailed: (error, message) {
        debugPrint('Unity Ads Initialization Failed: $error - $message');
      },
    );
  }

  // Load Interstitial
  static void loadInterstitialAd() {
    UnityAds.load(
      placementId: interstitialAdUnitId,
      onComplete: (placementId) => debugPrint('Interstitial Ad Loaded'),
      onFailed: (placementId, error, message) => debugPrint('Interstitial Ad Failed: $error - $message'),
    );
  }

  // Show Interstitial
  static void showInterstitialAd() {
    UnityAds.showVideoAd(
      placementId: interstitialAdUnitId,
      onComplete: (placementId) {
        debugPrint('Interstitial Ad Completed');
        loadInterstitialAd(); // Load the next one
      },
      onFailed: (placementId, error, message) => debugPrint('Interstitial Ad Failed: $error - $message'),
      onStart: (placementId) => debugPrint('Interstitial Ad Started'),
      onClick: (placementId) => debugPrint('Interstitial Ad Clicked'),
      onSkipped: (placementId) {
        debugPrint('Interstitial Ad Skipped');
        loadInterstitialAd(); // Load the next one
      },
    );
  }

  // Load Rewarded
  static void loadRewardedAd() {
    UnityAds.load(
      placementId: rewardedAdUnitId,
      onComplete: (placementId) => debugPrint('Rewarded Ad Loaded'),
      onFailed: (placementId, error, message) => debugPrint('Rewarded Ad Failed: $error - $message'),
    );
  }

  // Show Rewarded
  static void showRewardedAd({required Function onRewarded, required Function onFailed}) {
    UnityAds.showVideoAd(
      placementId: rewardedAdUnitId,
      onStart: (placementId) => debugPrint('Rewarded Ad Started'),
      onClick: (placementId) => debugPrint('Rewarded Ad Clicked'),
      onSkipped: (placementId) {
        debugPrint('Rewarded Ad Skipped');
        onFailed();
        loadRewardedAd(); // Load the next one
      },
      onComplete: (placementId) {
        debugPrint('Rewarded Ad Completed - User Earned Reward');
        onRewarded();
        loadRewardedAd(); // Load the next one
      },
      onFailed: (placementId, error, message) {
        debugPrint('Rewarded Ad Failed: $error - $message');
        onFailed();
        loadRewardedAd();
      }
    );
  }
}

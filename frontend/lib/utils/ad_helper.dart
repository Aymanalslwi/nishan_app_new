import 'dart:io';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'dart:math';
import 'vpn_checker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';

class AdHelper {
  // Safety switch for 14-day closed testing.
  // Set to true during testing phase to force test ads.
  // Set to false after Google approval to enable real production ads.
  static const bool isTestingPhase = true;

  // Google Test IDs
  static const String testInterstitialId = 'ca-app-pub-3940256099942544/1033173712';
  static const String testRewardedId = 'ca-app-pub-3940256099942544/5224354917';
  static const String testRewardedInterstitialId = 'ca-app-pub-3940256099942544/5354046379';

  // Your Real AdMob IDs
  static const String realInterstitialId = 'ca-app-pub-3718776907196936/3407171196';
  static const String realRewardedId = 'ca-app-pub-3718776907196936/5092622106';
  static const String realRewardedInterstitialId = 'ca-app-pub-3718776907196936/8876908731';

  static String get interstitialAdUnitId {
    if (isTestingPhase) {
      return testInterstitialId;
    }
    if (Platform.isAndroid) {
      return realInterstitialId;
    } else if (Platform.isIOS) {
      return 'ca-app-pub-3940256099942544/4411468910';
    } else {
      throw UnsupportedError('Unsupported platform');
    }
  }

  static String get rewardedAdUnitId {
    if (isTestingPhase) {
      return testRewardedId;
    }
    if (Platform.isAndroid) {
      return realRewardedId;
    } else if (Platform.isIOS) {
      return 'ca-app-pub-3940256099942544/1712485313';
    } else {
      throw UnsupportedError('Unsupported platform');
    }
  }

  static String get rewardedInterstitialAdUnitId {
    if (isTestingPhase) {
      return testRewardedInterstitialId;
    }
    if (Platform.isAndroid) {
      return realRewardedInterstitialId;
    } else if (Platform.isIOS) {
      return 'ca-app-pub-3940256099942544/5354046379';
    } else {
      throw UnsupportedError('Unsupported platform');
    }
  }

  static InterstitialAd? _interstitialAd;
  static bool _isInterstitialAdLoading = false;
  static DateTime _lastAdShownTime = DateTime.now().subtract(const Duration(minutes: 5));
  static int _activityCount = 0;

  static RewardedAd? _rewardedAd;
  static bool _isRewardedAdLoading = false;

  static RewardedInterstitialAd? _rewardedInterstitialAd;
  static bool _isRewardedInterstitialLoading = false;

  /// Load Interstitial Ad
  static void loadInterstitialAd() {
    if (_isInterstitialAdLoading || _interstitialAd != null) return;
    _isInterstitialAdLoading = true;

    InterstitialAd.load(
      adUnitId: interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialAd = ad;
          _isInterstitialAdLoading = false;
        },
        onAdFailedToLoad: (err) {
          _isInterstitialAdLoading = false;
        },
      ),
    );
  }

  /// Show Interstitial Ad (Randomly based on probability 0.0 to 1.0)
  /// e.g. probability = 0.5 means 50% chance to show
  static void showRandomInterstitialAd({double probability = 0.5}) async {
    final random = Random();
    if (random.nextDouble() > probability) {
      return; // Skip showing ad
    }
    
    bool isVpn = await VpnChecker.isVpnActive();
    if (isVpn) return; // Silent abort if VPN is active

    if (_interstitialAd == null) {
      loadInterstitialAd();
      return;
    }

    _interstitialAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _interstitialAd = null;
        loadInterstitialAd(); // Reload for next time
      },
      onAdFailedToShowFullScreenContent: (ad, err) {
        ad.dispose();
        _interstitialAd = null;
        loadInterstitialAd();
      },
    );

    _interstitialAd!.show();
    _lastAdShownTime = DateTime.now();
    _activityCount = 0;
  }

  static void recordActivityAndMaybeShow(BuildContext context) async {
    _activityCount++;

    // 1. Cooldown check: 15s in testing, 300s (5 minutes) in production
    final timePassed = DateTime.now().difference(_lastAdShownTime);
    final cooldownLimit = isTestingPhase ? 15 : 300;
    if (timePassed.inSeconds < cooldownLimit) {
      return;
    }

    // 2. Activity threshold: 2 actions in testing, 6 actions in production
    final activityLimit = isTestingPhase ? 2 : 6;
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

    // 5. Trigger showing of ad based on probability (100% in testing, 60% in production)
    final random = Random();
    final double prob = isTestingPhase ? 1.0 : 0.6;
    if (random.nextDouble() < prob) {
      bool showRewarded = false;
      if (_rewardedInterstitialAd != null && _interstitialAd != null) {
        showRewarded = random.nextDouble() < 0.4; // 40% chance for Rewarded Interstitial, 60% chance for Standard Interstitial
      } else if (_rewardedInterstitialAd != null) {
        showRewarded = true;
      }
      
      if (showRewarded) {
        final messenger = ScaffoldMessenger.of(context);
        try {
          final authProvider = Provider.of<AuthProvider>(context, listen: false);
          final token = authProvider.token;
          
          showRewardedInterstitialAd(
            () async { // onRewardEarned
              if (token != null) {
                final updatedUser = await ApiService.updateUser(
                  token,
                  pointsDelta: 1,
                  description: 'حصلت على نقطة من مشاهدة إعلان',
                  source: 'Ad'
                );
                if (updatedUser != null) {
                  await authProvider.refreshProfile();
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('🎉 ربحت نقطة واحدة مقابل مشاهدة الإعلان!'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              }
            },
            () {}
          );
          _lastAdShownTime = DateTime.now();
          _activityCount = 0;
        } catch (_) {}
      } else if (_interstitialAd != null) {
        _interstitialAd!.fullScreenContentCallback = FullScreenContentCallback(
          onAdDismissedFullScreenContent: (ad) {
            ad.dispose();
            _interstitialAd = null;
            loadInterstitialAd(); // Reload for next time
          },
          onAdFailedToShowFullScreenContent: (ad, err) {
            ad.dispose();
            _interstitialAd = null;
            loadInterstitialAd();
          },
        );

        _interstitialAd!.show();
        _lastAdShownTime = DateTime.now();
        _activityCount = 0;
      } else {
        // Pre-load in background if not cached yet
        loadInterstitialAd();
        loadRewardedInterstitialAd();
      }
    }
  }

  /// Load Rewarded Ad
  static void loadRewardedAd() {
    if (_isRewardedAdLoading || _rewardedAd != null) return;
    _isRewardedAdLoading = true;

    RewardedAd.load(
      adUnitId: rewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewardedAd = ad;
          _isRewardedAdLoading = false;
        },
        onAdFailedToLoad: (err) {
          _isRewardedAdLoading = false;
        },
      ),
    );
  }

  /// Show Rewarded Ad and trigger callback if rewarded
  static void showRewardedAd(Function onRewardEarned, Function onAdFailedOrClosed, {Function? onAdNotReady, Function? onVpnDetected}) async {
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

    if (_rewardedAd == null) {
      // Ad is not ready yet
      if (onAdNotReady != null) {
        onAdNotReady();
      } else {
        onAdFailedOrClosed();
      }
      loadRewardedAd();
      return;
    }

    _rewardedAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _rewardedAd = null;
        loadRewardedAd(); // Reload for next time
        onAdFailedOrClosed();
      },
      onAdFailedToShowFullScreenContent: (ad, err) {
        ad.dispose();
        _rewardedAd = null;
        loadRewardedAd();
        onAdFailedOrClosed();
      },
    );

    _rewardedAd!.show(onUserEarnedReward: (AdWithoutView ad, RewardItem rewardItem) {
      onRewardEarned();
    });
  }

  /// Load Rewarded Interstitial Ad
  static void loadRewardedInterstitialAd() {
    if (_isRewardedInterstitialLoading || _rewardedInterstitialAd != null) return;
    _isRewardedInterstitialLoading = true;

    RewardedInterstitialAd.load(
      adUnitId: rewardedInterstitialAdUnitId,
      request: const AdRequest(),
      rewardedInterstitialAdLoadCallback: RewardedInterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _rewardedInterstitialAd = ad;
          _isRewardedInterstitialLoading = false;
        },
        onAdFailedToLoad: (err) {
          _isRewardedInterstitialLoading = false;
        },
      ),
    );
  }

  /// Show Rewarded Interstitial Ad
  static void showRewardedInterstitialAd(Function onRewardEarned, Function onAdFailedOrClosed, {Function? onAdNotReady, Function? onVpnDetected}) async {
    bool isVpn = await VpnChecker.isVpnActive();
    if (isVpn) {
      if (onVpnDetected != null) {
        onVpnDetected();
      } else {
        onAdFailedOrClosed();
      }
      return;
    }

    if (_rewardedInterstitialAd == null) {
      if (onAdNotReady != null) {
        onAdNotReady();
      } else {
        onAdFailedOrClosed();
      }
      loadRewardedInterstitialAd();
      return;
    }

    _rewardedInterstitialAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _rewardedInterstitialAd = null;
        loadRewardedInterstitialAd();
        onAdFailedOrClosed();
      },
      onAdFailedToShowFullScreenContent: (ad, err) {
        ad.dispose();
        _rewardedInterstitialAd = null;
        loadRewardedInterstitialAd();
        onAdFailedOrClosed();
      },
    );

    _rewardedInterstitialAd!.show(onUserEarnedReward: (AdWithoutView ad, RewardItem rewardItem) {
      onRewardEarned();
    });
  }
}

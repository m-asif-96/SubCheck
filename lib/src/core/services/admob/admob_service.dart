import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:sub_check/src/core/common/main_app_controller/main_app_controller.dart';
import 'package:sub_check/src/core/services/admob/ad_config.dart';
import 'package:sub_check/src/core/services/admob/ad_consent.dart';
import 'package:sub_check/src/core/services/admob/interstitial_policy.dart';

/// Starts the Mobile Ads SDK lazily and owns the interstitial ad.
///
/// Nothing here may block or break the app: every failure just means no ads.
/// Pro users never start the SDK at all.
class AdMobService {
  AdMobService._();

  /// True once the SDK is initialized. Banner widgets observe this.
  static final isReady = false.obs;

  /// Interstitials older than this are no longer valid.
  static const _interstitialLifetime = Duration(hours: 1);

  static final _policy = InterstitialPolicy();

  static Worker? _premiumWorker;
  static AppLifecycleListener? _lifecycle;
  static bool _starting = false;
  static InterstitialAd? _interstitial;
  static DateTime? _interstitialLoadedAt;
  static bool _loadingInterstitial = false;

  static MainAppController get _mainApp => Get.find<MainAppController>();

  static bool get _adsAllowed => !_mainApp.isPremium.value;

  /// Call after the first frame.
  static Future<void> init() async {
    if (!AdConfig.isSupportedPlatform || !AdConfig.hasAdUnits) return;
    if (!Get.isRegistered<MainAppController>()) return;

    // Until preferences are read, a Pro user still looks like a free one.
    await _mainApp.preferencesLoaded;

    _premiumWorker ??= ever<bool>(_mainApp.isPremium, (isPremium) {
      if (isPremium) {
        _disposeInterstitial();
      } else {
        _start();
      }
    });
    // A first launch offline has no consent answer yet; ask again on resume.
    _lifecycle ??= AppLifecycleListener(
      onResume: () {
        if (!isReady.value) _start();
      },
    );
    await _start();
  }

  static Future<void> _start() async {
    if (!_adsAllowed || _starting) return;
    if (isReady.value) {
      _loadInterstitial();
      return;
    }
    _starting = true;
    try {
      if (!await AdConsent.gather() || !_adsAllowed) return;
      await MobileAds.instance.initialize();
      isReady.value = true;
      _loadInterstitial();
    } catch (e) {
      debugPrint('[AdMobService] Initialization failed: $e');
    } finally {
      _starting = false;
    }
  }

  static Future<void> _loadInterstitial() async {
    final unitId = AdConfig.interstitialUnitId;
    if (!isReady.value || !_adsAllowed || unitId.isEmpty) return;
    if (_loadingInterstitial || _interstitial != null) return;

    _loadingInterstitial = true;
    try {
      await InterstitialAd.load(
        adUnitId: unitId,
        request: AdConfig.request,
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            _loadingInterstitial = false;
            // The user may have upgraded while this was in flight.
            if (!_adsAllowed) {
              ad.dispose();
              return;
            }
            _interstitial = ad;
            _interstitialLoadedAt = DateTime.now();
          },
          onAdFailedToLoad: (error) {
            // Usually offline. The next recorded action tries again.
            _loadingInterstitial = false;
            debugPrint(
              '[AdMobService] Interstitial not loaded: ${error.message}',
            );
          },
        ),
      );
    } catch (e) {
      _loadingInterstitial = false;
      debugPrint('[AdMobService] Interstitial request failed: $e');
    }
  }

  /// Call after a completed user action, at a natural break in the flow.
  /// Shows an interstitial only when one is due and already loaded.
  static Future<void> recordInterstitialAction() async {
    if (!isReady.value || !_adsAllowed) return;
    _policy.recordAction();

    final now = DateTime.now();
    final loadedAt = _interstitialLoadedAt;
    if (loadedAt != null && now.difference(loadedAt) >= _interstitialLifetime) {
      _disposeInterstitial();
    }

    final ad = _interstitial;
    if (ad == null) {
      await _loadInterstitial();
      return;
    }
    if (!_policy.isDue(now)) return;

    _interstitial = null;
    _interstitialLoadedAt = null;
    _policy.recordShown(now);
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _loadInterstitial();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _loadInterstitial();
      },
    );
    try {
      await ad.show();
    } catch (e) {
      ad.dispose();
      debugPrint('[AdMobService] Interstitial not shown: $e');
    }
  }

  static void _disposeInterstitial() {
    _interstitial?.dispose();
    _interstitial = null;
    _interstitialLoadedAt = null;
  }
}

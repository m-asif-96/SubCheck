import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// AdMob ad unit IDs and request settings.
///
/// Debug and profile builds always use Google's test units. Release builds read
/// the real IDs from `--dart-define`; a format without an ID shows no ads.
class AdConfig {
  AdConfig._();

  static const _androidBanner = String.fromEnvironment(
    'ADMOB_ANDROID_BANNER_ID',
  );
  static const _androidInterstitial = String.fromEnvironment(
    'ADMOB_ANDROID_INTERSTITIAL_ID',
  );
  static const _iosBanner = String.fromEnvironment('ADMOB_IOS_BANNER_ID');
  static const _iosInterstitial = String.fromEnvironment(
    'ADMOB_IOS_INTERSTITIAL_ID',
  );

  static bool get _isIos => defaultTargetPlatform == TargetPlatform.iOS;

  static bool get isSupportedPlatform =>
      !kIsWeb && (_isIos || defaultTargetPlatform == TargetPlatform.android);

  static String get bannerUnitId {
    if (kReleaseMode) return _isIos ? _iosBanner : _androidBanner;
    return _isIos
        ? 'ca-app-pub-3940256099942544/2934735716'
        : 'ca-app-pub-3940256099942544/6300978111';
  }

  static String get interstitialUnitId {
    if (kReleaseMode) return _isIos ? _iosInterstitial : _androidInterstitial;
    return _isIos
        ? 'ca-app-pub-3940256099942544/4411468910'
        : 'ca-app-pub-3940256099942544/1033173712';
  }

  static bool get hasAdUnits =>
      bannerUnitId.isNotEmpty || interstitialUnitId.isNotEmpty;

  /// Every ad in the app is requested as non-personalized.
  static const AdRequest request = AdRequest(nonPersonalizedAds: true);
}

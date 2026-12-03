import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:sub_check/src/core/common/main_app_controller/main_app_controller.dart';
import 'package:sub_check/src/core/services/admob/ad_config.dart';
import 'package:sub_check/src/core/services/admob/admob_service.dart';

/// A banner that takes no space at all until an ad has actually loaded, so
/// offline users and Pro users see no gap or placeholder.
///
/// Put any surrounding spacing in [padding]; it collapses with the ad.
class NonPersonalizedBannerAd extends StatelessWidget {
  const NonPersonalizedBannerAd({
    super.key,
    this.padding = const EdgeInsets.symmetric(vertical: 8),
  });

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final mainApp = Get.find<MainAppController>();

    return Obx(() {
      // Removing the slot disposes its ad the moment the user becomes Pro.
      if (mainApp.isPremium.value || !AdMobService.isReady.value) {
        return const SizedBox.shrink();
      }
      return _BannerSlot(padding: padding);
    });
  }
}

class _BannerSlot extends StatefulWidget {
  const _BannerSlot({required this.padding});

  final EdgeInsetsGeometry padding;

  @override
  State<_BannerSlot> createState() => _BannerSlotState();
}

class _BannerSlotState extends State<_BannerSlot> {
  /// Backoff after failed loads. Once used up, only an app resume retries.
  static const _retryDelays = [
    Duration(seconds: 30),
    Duration(minutes: 2),
    Duration(minutes: 5),
  ];

  late final AppLifecycleListener _lifecycle;
  BannerAd? _ad;
  Timer? _retryTimer;
  bool _isLoaded = false;
  bool _isVisible = false;
  int _failures = 0;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        _retryTimer?.cancel();
        _retryTimer = null;
        _failures = 0;
        _loadIfNeeded();
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Hidden dashboard tabs stay mounted; they must not request ads.
    _isVisible = Visibility.of(context);
    _loadIfNeeded();
  }

  void _loadIfNeeded() {
    final unitId = AdConfig.bannerUnitId;
    if (!_isVisible || unitId.isEmpty) return;
    if (_ad != null || _retryTimer != null) return;
    if (_failures > _retryDelays.length) return;

    final ad = BannerAd(
      adUnitId: unitId,
      size: AdSize.banner,
      request: AdConfig.request,
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (!mounted) return;
          setState(() {
            _isLoaded = true;
            _failures = 0;
          });
        },
        onAdFailedToLoad: (ad, error) {
          // A failed auto-refresh leaves the current ad on screen.
          if (!mounted || _isLoaded) return;
          debugPrint('[BannerAd] Not loaded: ${error.message}');
          ad.dispose();
          _ad = null;
          _scheduleRetry();
        },
      ),
    );
    _ad = ad;
    ad.load();
  }

  void _scheduleRetry() {
    if (_failures < _retryDelays.length) {
      _retryTimer = Timer(_retryDelays[_failures], () {
        _retryTimer = null;
        _loadIfNeeded();
      });
    }
    _failures++;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _retryTimer?.cancel();
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (ad == null || !_isLoaded) return const SizedBox.shrink();

    return Padding(
      padding: widget.padding,
      child: Center(
        child: SizedBox(
          width: ad.size.width.toDouble(),
          height: ad.size.height.toDouble(),
          child: AdWidget(ad: ad),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:sub_check/src/core/common/main_app_controller/main_app_controller.dart';
import 'package:sub_check/src/core/common/widgets/non_personalized_banner_ad.dart';
import 'package:sub_check/src/core/repository/i_subscription_repository.dart';
import 'package:sub_check/src/core/repository/subscription_repository.dart';
import 'package:sub_check/src/core/services/admob/ad_config.dart';
import 'package:sub_check/src/core/services/admob/interstitial_policy.dart';
import 'package:sub_check/src/core/services/hive_storage/hive_storage_service.dart';

void main() {
  test('ad requests are non-personalized', () {
    expect(AdConfig.request.nonPersonalizedAds, isTrue);
  });

  test('interstitial is capped by action count and interval', () {
    final policy = InterstitialPolicy();
    final start = DateTime(2026, 1, 1, 12);

    policy
      ..recordAction()
      ..recordAction();
    expect(policy.isDue(start), isFalse);
    policy.recordAction();
    expect(policy.isDue(start), isTrue);

    policy.recordShown(start);
    for (var i = 0; i < 3; i++) {
      policy.recordAction();
    }
    expect(policy.isDue(start.add(const Duration(minutes: 2))), isFalse);
    expect(policy.isDue(start.add(const Duration(minutes: 3))), isTrue);
  });

  testWidgets('banner takes no space while ads are unavailable', (
    tester,
  ) async {
    Get.put<ISubscriptionRepository>(
      SubscriptionRepository(HiveStorageService()),
    );
    Get.put(MainAppController());
    addTearDown(Get.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Column(children: [NonPersonalizedBannerAd()])),
      ),
    );

    expect(tester.getSize(find.byType(NonPersonalizedBannerAd)).height, 0);
  });
}

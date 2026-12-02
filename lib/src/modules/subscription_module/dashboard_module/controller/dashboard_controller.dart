import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../core/common/main_app_controller/main_app_controller.dart';
import '../../../../core/routes/app_pages.dart';
import '../../../../core/utils/custom_widgets/premium_upgrade_dialog.dart';

class DashboardController extends GetxController {
  final currentTabIndex = 0.obs;
  final MainAppController _mainApp = Get.find<MainAppController>();

  void changeTab(int index) {
    currentTabIndex.value = index;
  }

  void openAddSubscription([BuildContext? context]) {
    if (!_mainApp.canAddSubscription) {
      if (context != null) {
        PremiumUpgradeDialog.show(
          context: context,
          title: 'Subscription Limit Reached',
          message: 'Free tier allows tracking up to 5 subscriptions. Upgrade to SubCheck Pro to track unlimited subscriptions and unlock premium analytics.',
          featureHighlight: 'subscriptions',
        );
        return;
      }
    }
    Get.toNamed(AppRoutes.addSubscription);
  }
}

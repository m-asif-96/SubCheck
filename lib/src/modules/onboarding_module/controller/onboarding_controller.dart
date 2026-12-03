import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sub_check/src/core/common/main_app_controller/main_app_controller.dart';
import 'package:sub_check/src/core/routes/app_pages.dart';

class OnboardingController extends GetxController {
  final MainAppController _mainApp = Get.find<MainAppController>();

  final pageController = PageController();
  final currentPage = 0.obs;

  final int totalPages = 3;

  void onPageChanged(int index) {
    currentPage.value = index;
  }

  void nextPage() {
    if (currentPage.value < totalPages - 1) {
      pageController.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOutCubic,
      );
    } else {
      completeOnboarding();
    }
  }

  Future<void> completeOnboarding() async {
    await _mainApp.setHasSeenOnboarding(true);
    Get.offAllNamed(AppRoutes.dashboard);
  }

  @override
  void onClose() {
    pageController.dispose();
    super.onClose();
  }
}

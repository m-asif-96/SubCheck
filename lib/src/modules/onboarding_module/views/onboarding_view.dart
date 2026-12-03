import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sub_check/src/core/constants/app_colors.dart';
import 'package:sub_check/src/core/constants/app_constants.dart';
import 'package:sub_check/src/core/utils/custom_widgets/custom_button.dart';
import 'package:sub_check/src/modules/onboarding_module/controller/onboarding_controller.dart';
import 'package:sub_check/src/modules/onboarding_module/widgets/onboarding_dots_indicator.dart';
import 'package:sub_check/src/modules/onboarding_module/widgets/onboarding_page_item.dart';

class OnboardingView extends GetView<OnboardingController> {
  const OnboardingView({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          Obx(() {
            // Hide skip on the last page
            if (controller.currentPage.value == controller.totalPages - 1) {
              return const SizedBox.shrink();
            }
            return TextButton(
              onPressed: controller.completeOnboarding,
              style: TextButton.styleFrom(
                foregroundColor: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              child: const Text(
                AppConstants.onboardingSkip,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            );
          }),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Slide Pages
            Expanded(
              child: PageView(
                controller: controller.pageController,
                onPageChanged: controller.onPageChanged,
                physics: const BouncingScrollPhysics(),
                children: const [
                  OnboardingPageItem(
                    index: 0,
                    title: AppConstants.onboardingTitle1,
                    description: AppConstants.onboardingDesc1,
                    icon: Icons.credit_card_rounded,
                    gradient: AppColors.primaryGradient,
                    tags: ['Track Recurring Costs', 'Multi-Currency', 'Zero Clutter'],
                  ),
                  OnboardingPageItem(
                    index: 1,
                    title: AppConstants.onboardingTitle2,
                    description: AppConstants.onboardingDesc2,
                    icon: Icons.shield_rounded,
                    gradient: LinearGradient(
                      colors: [Color(0xFF0D9488), Color(0xFF0F766E)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    tags: ['No Login Required', 'Hardware AES-256', '100% Offline'],
                  ),
                  OnboardingPageItem(
                    index: 2,
                    title: AppConstants.onboardingTitle3,
                    description: AppConstants.onboardingDesc3,
                    icon: Icons.notifications_active_rounded,
                    gradient: LinearGradient(
                      colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    tags: ['Smart Reminders', 'Annual Forecasts', 'Category Breakdown'],
                  ),
                ],
              ),
            ),

            // Bottom Navigation & Action Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
              child: Obx(() {
                final isLastPage = controller.currentPage.value == controller.totalPages - 1;

                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Smooth Dots Indicator
                    OnboardingDotsIndicator(
                      count: controller.totalPages,
                      activeIndex: controller.currentPage.value,
                    ),

                    // Next / Get Started Button
                    CustomButton(
                      text: isLastPage ? AppConstants.onboardingGetStarted : AppConstants.onboardingNext,
                      onPressed: controller.nextPage,
                      width: isLastPage ? 150 : 120,
                      height: 48,
                      borderRadius: 16,
                      icon: isLastPage ? Icons.check_circle_outline_rounded : Icons.arrow_forward_rounded,
                    ),
                  ],
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

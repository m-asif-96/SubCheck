import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sub_check/src/core/common/main_app_controller/main_app_controller.dart';
import 'package:sub_check/src/core/constants/app_colors.dart';
import 'package:sub_check/src/core/routes/app_pages.dart';
import 'package:sub_check/src/core/utils/custom_widgets/custom_button.dart';

class PremiumUpgradeDialog {
  static void showLimitReached(BuildContext context) {
    show(
      context: context,
      title: 'Subscription Limit Reached',
      message: 'Free tier allows tracking up to ${MainAppController.freeSubscriptionLimit} subscriptions. Upgrade to SubCheck Pro to track unlimited subscriptions and unlock premium analytics.',
      featureHighlight: 'subscriptions',
    );
  }

  /// Shows an attractive upgrade dialog when a free user hits a paywall or premium feature.
  static void show({
    required BuildContext context,
    required String title,
    required String message,
    String? featureHighlight,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Drag handle
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 20),

                // Crown badge
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    gradient: AppColors.primaryGradient,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.35),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Icon(Icons.star_rounded, color: Colors.amber, size: 36),
                  ),
                ),
                const SizedBox(height: 16),

                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 8),

                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 20),

                // Comparison Box
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurfaceSecondary : AppColors.lightSurfaceSecondary,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                  ),
                  child: Column(
                    children: [
                      _buildFeatureRow(
                        isDark: isDark,
                        feature: 'Subscriptions',
                        freeValue: 'Max ${MainAppController.freeSubscriptionLimit}',
                        proValue: 'Unlimited',
                        highlight: featureHighlight == 'subscriptions',
                      ),
                      const Divider(height: 16),
                      _buildFeatureRow(
                        isDark: isDark,
                        feature: 'Renewal Reminders',
                        freeValue: '1 day before',
                        proValue: 'Custom multi-day',
                        highlight: featureHighlight == 'reminders',
                      ),
                      const Divider(height: 16),
                      _buildFeatureRow(
                        isDark: isDark,
                        feature: 'Currencies',
                        freeValue: 'Default currency',
                        proValue: 'Multi-currency conversion',
                        highlight: featureHighlight == 'currency',
                      ),
                      const Divider(height: 16),
                      _buildFeatureRow(
                        isDark: isDark,
                        feature: 'Cloud/File Backups',
                        freeValue: 'Standard JSON',
                        proValue: 'AES-256 Encrypted',
                        highlight: featureHighlight == 'backup',
                      ),
                      const Divider(height: 16),
                      _buildFeatureRow(
                        isDark: isDark,
                        feature: 'Ad-Free Experience',
                        freeValue: 'Includes Ads',
                        proValue: 'Zero Ads (100% Clean)',
                        highlight: featureHighlight == 'ads',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                CustomButton(
                  text: 'Upgrade to SubCheck Pro (\$1.99)',
                  icon: Icons.workspace_premium_rounded,
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    Get.toNamed(AppRoutes.settings);
                  },
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: Text(
                    'Maybe Later',
                    style: TextStyle(
                      color: isDark ? AppColors.darkTextTertiary : AppColors.lightTextTertiary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static Widget _buildFeatureRow({
    required bool isDark,
    required String feature,
    required String freeValue,
    required String proValue,
    bool highlight = false,
  }) {
    return Container(
      padding: highlight ? const EdgeInsets.symmetric(horizontal: 8, vertical: 4) : EdgeInsets.zero,
      decoration: highlight
          ? BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            )
          : null,
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(
              feature,
              style: TextStyle(
                fontSize: 12,
                fontWeight: highlight ? FontWeight.w700 : FontWeight.w500,
                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              freeValue,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: isDark ? AppColors.darkTextTertiary : AppColors.lightTextTertiary,
              ),
            ),
          ),
          Expanded(
            flex: 4,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                const Icon(Icons.check_circle_rounded, size: 14, color: AppColors.accent),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    proValue,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: highlight ? AppColors.primary : AppColors.accent,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

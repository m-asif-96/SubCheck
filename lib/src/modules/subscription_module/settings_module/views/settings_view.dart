import 'package:sub_check/src/core/services/admob/ad_consent.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sub_check/src/core/constants/app_colors.dart';
import 'package:sub_check/src/core/constants/app_constants.dart';
import 'package:sub_check/src/core/utils/custom_widgets/custom_card.dart';
import 'package:sub_check/src/modules/subscription_module/settings_module/controller/settings_controller.dart';
import 'package:sub_check/src/modules/subscription_module/settings_module/widgets/premium_banner_card.dart';
import 'package:sub_check/src/modules/subscription_module/settings_module/widgets/settings_tile.dart';

class SettingsView extends GetView<SettingsController> {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          AppConstants.settingsTitle,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
            letterSpacing: -0.5,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 100),
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Upgrade to Pro Banner
            Obx(() => PremiumBannerCard(
                  isPremium: controller.mainApp.isPremium.value,
                  onUpgrade: controller.upgradeToPremium,
                  onCancel: () => controller.confirmCancelPremium(context),
                )),

            const SizedBox(height: 24),

            // 2. Preferences Group
            Text(
              'PREFERENCES',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isDark ? AppColors.darkTextTertiary : AppColors.lightTextTertiary,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 10),

            CustomCard(
              padding: EdgeInsets.zero,
              borderRadius: 20,
              child: Column(
                children: [
                  // Currency Picker
                  Obx(() => SettingsTile(
                        icon: Icons.currency_exchange_rounded,
                        iconColor: AppColors.primary,
                        title: AppConstants.prefCurrency,
                        subtitle: '${controller.mainApp.currency.value} (${controller.mainApp.currencySymbol.value})',
                        onTap: () => _showCurrencyDialog(context),
                      )),

                  Divider(
                    height: 1,
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  ),

                  // Dark Mode Toggle
                  Obx(() => SettingsTile(
                        icon: Icons.dark_mode_rounded,
                        iconColor: AppColors.purple,
                        title: 'Dark Mode',
                        subtitle: controller.isDarkMode(isDark) ? 'Dark theme enabled' : 'Light theme enabled',
                        trailing: Switch.adaptive(
                          value: controller.isDarkMode(isDark),
                          activeTrackColor: AppColors.primary,
                          onChanged: controller.toggleTheme,
                        ),
                      )),

                  Divider(
                    height: 1,
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  ),

                  // Notification Toggle
                  Obx(() => Column(
                        children: [
                          SettingsTile(
                            icon: Icons.notifications_active_rounded,
                            iconColor: AppColors.accent,
                            title: 'Renewal Alerts',
                            subtitle: 'Offline reminders before each renewal',
                            trailing: Switch.adaptive(
                              value: controller.mainApp.notificationsEnabled.value,
                              activeTrackColor: AppColors.accent,
                              onChanged: controller.toggleNotifications,
                            ),
                          ),
                          if (controller.mainApp.notificationsEnabled.value) ...[
                            Divider(
                              height: 1,
                              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                            ),
                            SettingsTile(
                              icon: Icons.notification_important_rounded,
                              iconColor: AppColors.warning,
                              title: 'Test Offline Notification',
                              subtitle: 'Trigger instant sample alarm ("Netflix renews in 2 days")',
                              onTap: controller.triggerTestNotification,
                            ),
                          ],
                        ],
                      )),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // 3. Backup & Restore (Zero-Login Data Loss Prevention)
            Text(
              AppConstants.backupRestoreSection,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isDark ? AppColors.darkTextTertiary : AppColors.lightTextTertiary,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 10),

            CustomCard(
              padding: EdgeInsets.zero,
              borderRadius: 20,
              child: Column(
                children: [
                  SettingsTile(
                    icon: Icons.cloud_upload_rounded,
                    iconColor: AppColors.primary,
                    title: AppConstants.exportBackupTitle,
                    subtitle: AppConstants.exportBackupSubtitle,
                    onTap: () => controller.openExportBackup(context),
                  ),
                  Divider(
                    height: 1,
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  ),
                  SettingsTile(
                    icon: Icons.cloud_download_rounded,
                    iconColor: AppColors.accent,
                    title: AppConstants.importBackupTitle,
                    subtitle: AppConstants.importBackupSubtitle,
                    onTap: () => controller.openImportBackup(context),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // 4. Data & Onboarding
            Text(
              'DATA',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isDark ? AppColors.darkTextTertiary : AppColors.lightTextTertiary,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 10),

            CustomCard(
              padding: EdgeInsets.zero,
              borderRadius: 20,
              child: Column(
                children: [
                  SettingsTile(
                    icon: Icons.auto_stories_outlined,
                    iconColor: AppColors.primary,
                    title: 'Onboarding Tutorial',
                    subtitle: 'Replay feature walkthrough',
                    onTap: controller.replayOnboarding,
                  ),
                  if (kDebugMode) ...[
                    Divider(
                      height: 1,
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                    SettingsTile(
                      icon: Icons.science_outlined,
                      iconColor: AppColors.purple,
                      title: 'Load Sample Data',
                      subtitle: 'Populate 8 subscriptions for testing',
                      onTap: controller.loadSampleData,
                    ),
                    Divider(
                      height: 1,
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                    Obx(() => SettingsTile(
                          icon: Icons.workspace_premium_outlined,
                          iconColor: AppColors.warning,
                          title: 'Pro Mode (debug only)',
                          subtitle: 'Switch off to test ads',
                          trailing: Switch.adaptive(
                            value: controller.mainApp.isPremium.value,
                            onChanged: controller.mainApp.setPremium,
                          ),
                        )),
                  ],
                  Divider(
                    height: 1,
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  ),
                  SettingsTile(
                    icon: Icons.delete_sweep_outlined,
                    iconColor: AppColors.danger,
                    title: 'Clear All Subscriptions',
                    subtitle: 'Erase all data from encrypted storage',
                    onTap: controller.confirmClearAllData,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // 4. Information & About
            Text(
              'ABOUT',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isDark ? AppColors.darkTextTertiary : AppColors.lightTextTertiary,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 10),

            CustomCard(
              padding: EdgeInsets.zero,
              borderRadius: 20,
              child: Column(
                children: [
                  SettingsTile(
                    icon: Icons.info_outline_rounded,
                    iconColor: AppColors.cyan,
                    title: 'About SubCheck',
                    subtitle: 'Version ${AppConstants.appVersion}',
                    onTap: () => controller.showAboutDialog(),
                  ),
                  Divider(
                    height: 1,
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  ),
                  SettingsTile(
                    icon: Icons.shield_outlined,
                    iconColor: AppColors.accent,
                    title: 'Privacy Policy',
                    subtitle: 'Your data stays on your device',
                    onTap: () => controller.showAboutDialog(),
                  ),
                  // Shown only where users must be able to change consent.
                  Obx(() {
                    if (controller.mainApp.isPremium.value ||
                        !AdConsent.isPrivacyOptionsRequired.value) {
                      return const SizedBox.shrink();
                    }
                    return Column(
                      children: [
                        Divider(
                          height: 1,
                          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                        ),
                        const SettingsTile(
                          icon: Icons.tune_rounded,
                          iconColor: AppColors.primary,
                          title: 'Ad Privacy Choices',
                          subtitle: 'Review or change your ad consent',
                          onTap: AdConsent.showPrivacyOptions,
                        ),
                      ],
                    );
                  }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showCurrencyDialog(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.7,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Choose Default Currency',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    physics: const BouncingScrollPhysics(),
                    itemCount: controller.currencies.length,
                    itemBuilder: (context, index) {
                      final curr = controller.currencies[index];
                      final isSelected = controller.mainApp.currency.value == curr['code'];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Text(
                          curr['symbol']!,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        title: Text(
                          curr['name']!,
                          style: TextStyle(
                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                          ),
                        ),
                        trailing: isSelected
                            ? const Icon(Icons.check_rounded, color: AppColors.primary)
                            : Text(
                                curr['code']!,
                                style: TextStyle(
                                  color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                                ),
                              ),
                        onTap: () {
                          controller.setCurrency(curr['code']!, curr['symbol']!);
                          Navigator.pop(context);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

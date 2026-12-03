import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:sub_check/src/core/common/main_app_controller/main_app_controller.dart';
import 'package:sub_check/src/core/common/widgets/custom_snack_bar.dart';
import 'package:sub_check/src/core/routes/app_pages.dart';
import 'package:sub_check/src/core/services/backup/backup_service.dart';
import 'package:sub_check/src/core/services/local_notification/local_notification_service.dart';
import 'package:sub_check/src/core/utils/currency_converter.dart';
import 'package:sub_check/src/core/utils/custom_widgets/premium_upgrade_dialog.dart';
import 'package:sub_check/src/modules/subscription_module/settings_module/widgets/backup_restore_dialogs.dart';
import 'package:sub_check/src/modules/subscription_module/settings_module/widgets/settings_dialogs.dart';

class SettingsController extends GetxController {
  final MainAppController mainApp = Get.find<MainAppController>();
  final BackupService _backupService =
      Get.isRegistered<BackupService>() ? Get.find<BackupService>() : BackupService();

  final isExporting = false.obs;
  final isImporting = false.obs;

  final List<Map<String, String>> currencies = CurrencyConverter.supportedCurrencies;

  bool isDarkMode(bool systemIsDark) => mainApp.themeMode.value == ThemeMode.system
      ? systemIsDark
      : mainApp.themeMode.value == ThemeMode.dark;

  void toggleTheme(bool dark) {
    mainApp.setThemeMode(dark ? ThemeMode.dark : ThemeMode.light);
  }

  void setCurrency(String code, String symbol) {
    mainApp.setCurrency(code, symbol);
    CustomSnackBar.showSuccess('Default currency set to $code ($symbol)');
  }

  void toggleNotifications(bool val) {
    mainApp.toggleNotifications(val);
    if (val) {
      CustomSnackBar.showInfo('Renewal notifications enabled');
    } else {
      CustomSnackBar.showInfo('Renewal notifications disabled');
    }
  }

  Future<void> triggerTestNotification() async {
    final notifService = Get.isRegistered<LocalNotificationService>()
        ? Get.find<LocalNotificationService>()
        : LocalNotificationService();
    await notifService.showTestNotification();
    CustomSnackBar.showSuccess('Test reminder sent: "Netflix renews in 2 days"');
  }

  void upgradeToPremium() {
    mainApp.setPremium(true);
    CustomSnackBar.showSuccess('Welcome to SubCheck Pro! All premium features unlocked.');
  }

  Future<void> confirmCancelPremium(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel SubCheck Pro?'),
        content: const Text(
          'Ads will return and Pro features will be locked. '
          'Your saved subscriptions will not be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep Pro'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Cancel Subscription'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    mainApp.setPremium(false);
    CustomSnackBar.showSuccess('SubCheck Pro cancelled.');
  }

  // --- Backup & Restore Actions ---

  void openExportBackup(BuildContext context) {
    BackupRestoreDialogs.showExportSheet(
      context: context,
      subscriptionsCount: mainApp.subscriptions.length,
      isPremium: mainApp.isPremium.value,
      onUpgradePro: () {
        PremiumUpgradeDialog.show(
          context: context,
          title: 'Encrypted Backups (Pro)',
          message: 'Password-protected AES-256 backup encryption is an exclusive Pro feature. Free accounts can export standard JSON backups.',
          featureHighlight: 'backup',
        );
      },
      onExportFile: ({String? password}) => exportAndShareBackup(password: password, context: context),
      onCopyJson: ({String? password}) => copyBackupJson(password: password),
    );
  }

  Future<void> exportAndShareBackup({String? password, BuildContext? context}) async {
    isExporting.value = true;
    try {
      Rect? origin;
      if (context != null && context.mounted) {
        final box = context.findRenderObject() as RenderBox?;
        if (box != null && box.hasSize) {
          origin = box.localToGlobal(Offset.zero) & box.size;
        }
      }

      await _backupService.exportAndShareBackup(password: password, sharePositionOrigin: origin);
      CustomSnackBar.showSuccess(
        password != null ? 'Encrypted backup ready to save or share' : 'Backup file ready to save or share',
      );
    } catch (e) {
      CustomSnackBar.showError('Export failed: $e');
    } finally {
      isExporting.value = false;
    }
  }

  Future<void> copyBackupJson({String? password}) async {
    try {
      final json = _backupService.exportBackupJson(password: password);
      await Clipboard.setData(ClipboardData(text: json));
      CustomSnackBar.showSuccess(
        password != null ? 'Encrypted backup JSON copied to clipboard' : 'Backup JSON copied to clipboard',
      );
    } catch (e) {
      CustomSnackBar.showError('Failed to copy JSON: $e');
    }
  }

  void openImportBackup(BuildContext context) {
    BackupRestoreDialogs.showImportSourceSheet(
      context: context,
      onPickFile: () => pickAndRestoreFile(context),
      onPasteJson: () => openPasteJsonDialog(context),
    );
  }

  Future<void> pickAndRestoreFile(BuildContext context) async {
    try {
      final content = await _backupService.pickBackupFileContent();
      if (content == null || content.trim().isEmpty) {
        // User cancelled picker
        return;
      }
      if (context.mounted) {
        _processBackupContent(context, content);
      }
    } catch (e) {
      CustomSnackBar.showError('Error reading backup file: $e');
    }
  }

  void openPasteJsonDialog(BuildContext context) {
    BackupRestoreDialogs.showPasteJsonDialog(
      context: context,
      onProceed: (pastedText) {
        _processBackupContent(context, pastedText);
      },
    );
  }

  void _processBackupContent(BuildContext context, String rawJson) {
    final info = _backupService.inspectBackup(rawJson);
    if (!info.isValid) {
      CustomSnackBar.showError(info.errorMessage ?? 'Invalid backup file');
      return;
    }

    BackupRestoreDialogs.showRestoreConfirmDialog(
      context: context,
      info: info,
      rawContent: rawJson,
      onConfirmRestore: ({required String content, String? password, required bool overwrite}) async {
        await executeRestore(content: content, password: password, overwrite: overwrite);
      },
    );
  }

  Future<void> executeRestore({
    required String content,
    String? password,
    required bool overwrite,
  }) async {
    isImporting.value = true;
    try {
      final result = await _backupService.restoreBackup(content, password: password, overwrite: overwrite);
      if (result.success) {
        await mainApp.reloadAll();
        CustomSnackBar.showSuccess(result.message);
      } else {
        CustomSnackBar.showError(result.message);
      }
    } catch (e) {
      CustomSnackBar.showError('Failed to restore backup: $e');
    } finally {
      isImporting.value = false;
    }
  }

  Future<void> loadSampleData() async {
    await mainApp.loadSampleSubscriptions();
    CustomSnackBar.showSuccess('Sample subscriptions loaded');
  }

  Future<void> confirmClearAllData() async {
    final result = await SettingsDialogs.confirmClearAll();

    if (result == true) {
      await mainApp.clearAllSubscriptions();
      CustomSnackBar.showInfo('All subscriptions cleared');
    }
  }

  void replayOnboarding() {
    Get.toNamed(AppRoutes.onboarding);
  }

  void showAboutDialog() => SettingsDialogs.showAbout();
}

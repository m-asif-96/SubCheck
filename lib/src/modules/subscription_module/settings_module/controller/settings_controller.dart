import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../../core/common/main_app_controller/main_app_controller.dart';
import '../../../../core/common/widgets/custom_snack_bar.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/routes/app_pages.dart';
import '../../../../core/services/backup/backup_service.dart';
import '../../../../core/services/local_notification/local_notification_service.dart';
import '../../../../core/utils/custom_widgets/premium_upgrade_dialog.dart';
import '../widgets/backup_restore_dialogs.dart';

class SettingsController extends GetxController {
  final MainAppController mainApp = Get.find<MainAppController>();
  final BackupService _backupService =
      Get.isRegistered<BackupService>() ? Get.find<BackupService>() : BackupService();

  final isExporting = false.obs;
  final isImporting = false.obs;

  final List<Map<String, String>> currencies = [
    {'code': 'USD', 'symbol': '\$', 'name': 'US Dollar'},
    {'code': 'EUR', 'symbol': '€', 'name': 'Euro'},
    {'code': 'GBP', 'symbol': '£', 'name': 'British Pound'},
    {'code': 'CAD', 'symbol': 'C\$', 'name': 'Canadian Dollar'},
    {'code': 'AUD', 'symbol': 'A\$', 'name': 'Australian Dollar'},
    {'code': 'JPY', 'symbol': '¥', 'name': 'Japanese Yen'},
    {'code': 'INR', 'symbol': '₹', 'name': 'Indian Rupee'},
    {'code': 'PKR', 'symbol': '₨', 'name': 'Pakistani Rupee'},
  ];

  bool get isDarkMode => mainApp.themeMode.value == ThemeMode.dark;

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
    final result = await Get.dialog<bool>(
      AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Clear All Subscriptions?', style: TextStyle(fontWeight: FontWeight.w700)),
        content: const Text(
          'This will remove all saved subscriptions from your encrypted device storage. This action cannot be undone.',
          style: TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Get.back(result: true),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );

    if (result == true) {
      await mainApp.clearAllSubscriptions();
      CustomSnackBar.showInfo('All subscriptions cleared');
    }
  }

  void replayOnboarding() {
    Get.toNamed(AppRoutes.onboarding);
  }

  void showAboutDialog(BuildContext context) {
    Get.dialog(
      AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('SubCheck', style: TextStyle(fontWeight: FontWeight.w700)),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Version 1.0.0 (Build 1)'),
            SizedBox(height: 10),
            Text(
              'A minimal, elegant subscription tracker built with Flutter and GetX layered module architecture.',
              style: TextStyle(height: 1.4),
            ),
            SizedBox(height: 14),
            Text(
              'Privacy First: Your subscription data is stored securely on your device. We do not sell or track your private financial records.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

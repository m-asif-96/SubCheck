import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:sub_check/src/core/bindings/initial_binding.dart';
import 'package:sub_check/src/core/common/main_app_controller/main_app_controller.dart';
import 'package:sub_check/src/core/models/subscription_model.dart';
import 'package:sub_check/src/core/services/backup/backup_service.dart';
import 'package:sub_check/src/core/services/hive_storage/hive_storage_service.dart';
import 'package:sub_check/src/modules/subscription_module/settings_module/controller/settings_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late HiveStorageService storage;
  late MainAppController mainApp;
  late SettingsController settingsController;

  setUp(() async {
    Get.reset();

    storage = HiveStorageService();
    await storage.init(isTest: true);
    Get.put<HiveStorageService>(storage, permanent: true);

    InitialBinding().dependencies();

    mainApp = Get.find<MainAppController>();
    await mainApp.loadSubscriptions();
    await mainApp.loadPreferences();

    settingsController = Get.put(SettingsController());
  });

  tearDown(() async {
    await storage.clearAllSubscriptions();
    Get.reset();
  });

  test('SettingsController can export unencrypted and encrypted backup JSON', () async {
    final sub = SubscriptionModel(
      id: 'sub_export_test',
      name: 'GitHub Copilot',
      price: 10.0,
      billingCycle: BillingCycle.monthly,
      nextPaymentDate: DateTime(2026, 12, 1),
      category: SubscriptionCategory.productivity,
    );
    await mainApp.addSubscription(sub);

    final backupService = Get.find<BackupService>();
    final plainJson = backupService.exportBackupJson();
    expect(plainJson, contains('GitHub Copilot'));
    expect(plainJson, contains('"encrypted": false'));

    final encryptedJson = backupService.exportBackupJson(password: 'StrongKey123!');
    expect(encryptedJson.contains('GitHub Copilot'), isFalse);
    expect(encryptedJson, contains('"encrypted": true'));
    expect(encryptedJson, contains('"cipher": "AES-256-CBC"'));
  });

  test('SettingsController.executeRestore successfully updates MainAppController reactively', () async {
    expect(mainApp.subscriptions, isEmpty);

    final remoteSub = SubscriptionModel(
      id: 'sub_imported_gym',
      name: 'Anytime Fitness',
      price: 49.99,
      billingCycle: BillingCycle.monthly,
      nextPaymentDate: DateTime(2026, 12, 5),
      category: SubscriptionCategory.other,
    );

    final backupPayload = jsonEncode({
      'subcheck_backup': true,
      'version': 1,
      'encrypted': false,
      'subscriptions': [remoteSub.toJson()],
      'preferences': {'currency': 'PKR', 'currencySymbol': '₨'},
    });

    await settingsController.executeRestore(
      content: backupPayload,
      overwrite: true,
    );

    // Verify mainApp subscriptions were updated reactively
    expect(mainApp.subscriptions.length, 1);
    expect(mainApp.subscriptions.first.name, 'Anytime Fitness');
    expect(mainApp.currency.value, 'PKR');
    expect(mainApp.currencySymbol.value, '₨');
  });

  test('SettingsController.executeRestore with password decrypts and restores properly', () async {
    final sub = SubscriptionModel(
      id: 'sub_secret',
      name: 'Private Cloud Storage',
      price: 12.0,
      billingCycle: BillingCycle.monthly,
      nextPaymentDate: DateTime(2026, 12, 10),
      category: SubscriptionCategory.cloud,
    );
    await storage.saveSubscription(sub);

    final backupService = Get.find<BackupService>();
    final encryptedJson = backupService.exportBackupJson(password: 'MasterPassword#1');

    // Wipe storage
    await mainApp.clearAllSubscriptions();
    expect(mainApp.subscriptions, isEmpty);

    // Attempt restore with wrong password -> should not restore
    await settingsController.executeRestore(
      content: encryptedJson,
      password: 'WrongPassword',
      overwrite: true,
    );
    expect(mainApp.subscriptions, isEmpty);

    // Attempt restore with correct password -> should restore successfully
    await settingsController.executeRestore(
      content: encryptedJson,
      password: 'MasterPassword#1',
      overwrite: true,
    );
    expect(mainApp.subscriptions.length, 1);
    expect(mainApp.subscriptions.first.name, 'Private Cloud Storage');
  });
}

import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:sub_check/src/core/models/subscription_model.dart';
import 'package:sub_check/src/core/services/backup/backup_service.dart';
import 'package:sub_check/src/core/services/hive_storage/hive_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late HiveStorageService storage;
  late BackupService backupService;

  setUp(() async {
    storage = HiveStorageService();
    await storage.init(isTest: true);
    backupService = BackupService(storage);
  });

  tearDown(() async {
    await storage.clearAllSubscriptions();
  });

  SubscriptionModel createTestSubscription({required String id, required String name, double price = 9.99}) {
    return SubscriptionModel(
      id: id,
      name: name,
      price: price,
      currency: 'USD',
      currencySymbol: '\$',
      billingCycle: BillingCycle.monthly,
      nextPaymentDate: DateTime(2026, 12, 1),
      category: SubscriptionCategory.entertainment,
      notes: 'Test note',
      isActive: true,
      reminderEnabled: true,
      reminderDaysBefore: 2,
      brandColorHex: '#E50914',
    );
  }

  group('BackupService Unencrypted (Plain JSON) Export & Import', () {
    test('Exports plain JSON when no password is provided', () async {
      await storage.saveSubscription(createTestSubscription(id: 'sub_netflix', name: 'Netflix 4K'));
      await storage.saveSubscription(createTestSubscription(id: 'sub_spotify', name: 'Spotify Premium'));

      final jsonString = backupService.exportBackupJson();
      final decoded = jsonDecode(jsonString) as Map<String, dynamic>;

      expect(decoded['encrypted'], isFalse);
      expect(decoded['subscriptionsCount'], 2);
      expect(decoded['subscriptions'], isA<List>());

      final info = backupService.inspectBackup(jsonString);
      expect(info.isValid, isTrue);
      expect(info.isEncrypted, isFalse);
      expect(info.subscriptionsCount, 2);
      expect(info.previewSubscriptionNames, contains('Netflix 4K'));
    });

    test('Restores plain JSON and updates subscriptions in storage', () async {
      await storage.saveSubscription(createTestSubscription(id: 'sub_netflix', name: 'Netflix 4K'));
      final jsonString = backupService.exportBackupJson();

      // Clear storage
      await storage.clearAllSubscriptions();
      expect(storage.getAllSubscriptions(), isEmpty);

      // Restore
      final result = await backupService.restoreBackup(jsonString);
      expect(result.success, isTrue);
      expect(result.restoredSubscriptionsCount, 1);

      final restored = storage.getSubscriptionById('sub_netflix');
      expect(restored, isNotNull);
      expect(restored!.name, 'Netflix 4K');
    });

    test('Restores legacy Hive format (without subcheck_backup envelope)', () async {
      final legacySub = createTestSubscription(id: 'sub_legacy', name: 'Legacy Subscription');
      final legacyJson = jsonEncode({
        'version': 1,
        'exportedAt': DateTime.now().toIso8601String(),
        'subscriptions': [legacySub.toJson()],
        'preferences': {'currency': 'EUR', 'currencySymbol': '€'},
      });

      final result = await backupService.restoreBackup(legacyJson);
      expect(result.success, isTrue);
      expect(result.restoredSubscriptionsCount, 1);

      expect(storage.getSubscriptionById('sub_legacy'), isNotNull);
      expect(storage.getPreference('currency'), 'EUR');
    });
  });

  group('BackupService Encrypted Export & Decryption', () {
    test('Exports AES-256 encrypted JSON envelope when password is provided', () async {
      await storage.saveSubscription(createTestSubscription(id: 'sub_chatgpt', name: 'ChatGPT Plus'));

      const password = 'SecretPassword123!';
      final encryptedJson = backupService.exportBackupJson(password: password);
      final envelope = jsonDecode(encryptedJson) as Map<String, dynamic>;

      expect(envelope['encrypted'], isTrue);
      expect(envelope['cipher'], 'AES-256-CBC');
      expect(envelope['salt'], isNotNull);
      expect(envelope['iv'], isNotNull);
      expect(envelope['checksum'], isNotNull);
      expect(envelope['payload'], isNotNull);
      // Raw subscription names should NOT be visible in plaintext anywhere in the string
      expect(encryptedJson.contains('ChatGPT Plus'), isFalse);

      final info = backupService.inspectBackup(encryptedJson);
      expect(info.isValid, isTrue);
      expect(info.isEncrypted, isTrue);
      expect(info.subscriptionsCount, 1);
    });

    test('Successfully decrypts and restores with correct password', () async {
      await storage.saveSubscription(createTestSubscription(id: 'sub_chatgpt', name: 'ChatGPT Plus'));
      await storage.saveSubscription(createTestSubscription(id: 'sub_figma', name: 'Figma Pro'));

      const password = 'MySecureMasterPassword@2026';
      final encryptedJson = backupService.exportBackupJson(password: password);

      // Clear storage to simulate fresh device or app reinstall
      await storage.clearAllSubscriptions();
      expect(storage.getAllSubscriptions(), isEmpty);

      // Restore with correct password
      final result = await backupService.restoreBackup(encryptedJson, password: password);
      expect(result.success, isTrue);
      expect(result.restoredSubscriptionsCount, 2);

      expect(storage.getSubscriptionById('sub_chatgpt')?.name, 'ChatGPT Plus');
      expect(storage.getSubscriptionById('sub_figma')?.name, 'Figma Pro');
    });

    test('Fails to decrypt with incorrect password', () async {
      await storage.saveSubscription(createTestSubscription(id: 'sub_chatgpt', name: 'ChatGPT Plus'));

      const password = 'CorrectPassword123';
      final encryptedJson = backupService.exportBackupJson(password: password);

      final result = await backupService.restoreBackup(encryptedJson, password: 'WrongPassword456');
      expect(result.success, isFalse);
      expect(result.error, 'INVALID_PASSWORD');
    });

    test('Requires password when attempting to restore encrypted backup without password', () async {
      await storage.saveSubscription(createTestSubscription(id: 'sub_chatgpt', name: 'ChatGPT Plus'));

      final encryptedJson = backupService.exportBackupJson(password: 'Key123');

      final result = await backupService.restoreBackup(encryptedJson, password: '');
      expect(result.success, isFalse);
      expect(result.error, 'PASSWORD_REQUIRED');
    });
  });

  group('BackupService Merge vs Overwrite Modes', () {
    test('Merge mode preserves existing subscriptions not present in the backup', () async {
      // Existing in app: Local sub
      await storage.saveSubscription(createTestSubscription(id: 'sub_local', name: 'Local Gym'));

      // Backup containing Remote sub
      final remoteSub = createTestSubscription(id: 'sub_remote', name: 'Remote Server');
      final jsonBackup = jsonEncode({
        'subcheck_backup': true,
        'version': 1,
        'encrypted': false,
        'subscriptions': [remoteSub.toJson()],
        'preferences': {},
      });

      // Restore with overwrite = false (merge)
      final result = await backupService.restoreBackup(jsonBackup, overwrite: false);
      expect(result.success, isTrue);

      final all = storage.getAllSubscriptions();
      expect(all.length, 2);
      expect(storage.getSubscriptionById('sub_local'), isNotNull);
      expect(storage.getSubscriptionById('sub_remote'), isNotNull);
    });

    test('Overwrite mode wipes old data and replaces completely with backup', () async {
      await storage.saveSubscription(createTestSubscription(id: 'sub_old', name: 'Old Subscription'));

      final newSub = createTestSubscription(id: 'sub_new', name: 'New Subscription');
      final jsonBackup = jsonEncode({
        'subcheck_backup': true,
        'version': 1,
        'encrypted': false,
        'subscriptions': [newSub.toJson()],
        'preferences': {},
      });

      // Restore with overwrite = true
      final result = await backupService.restoreBackup(jsonBackup, overwrite: true);
      expect(result.success, isTrue);

      final all = storage.getAllSubscriptions();
      expect(all.length, 1);
      expect(storage.getSubscriptionById('sub_old'), isNull);
      expect(storage.getSubscriptionById('sub_new'), isNotNull);
    });
  });
}

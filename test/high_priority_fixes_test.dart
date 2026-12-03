import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:sub_check/src/core/common/main_app_controller/main_app_controller.dart';
import 'package:sub_check/src/core/models/subscription_model.dart';
import 'package:sub_check/src/core/repository/i_subscription_repository.dart';
import 'package:sub_check/src/core/repository/subscription_repository.dart';
import 'package:sub_check/src/core/services/backup/backup_service.dart';
import 'package:sub_check/src/core/services/hive_storage/hive_storage_service.dart';
import 'package:sub_check/src/modules/subscription_module/add_edit_subscription_module/controller/add_edit_subscription_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Encryption key resolution', () {
    final written = <String>[];
    setUp(written.clear);

    Future<List<int>> resolve({
      Future<String?> Function()? readKey,
      bool hasData = false,
    }) {
      return HiveStorageService.resolveEncryptionKey(
        readKey: readKey ?? () async => null,
        writeKey: (value) async => written.add(value),
        hasExistingData: () async => hasData,
      );
    }

    test('returns the stored key', () async {
      final key = List<int>.generate(32, (i) => i);
      expect(await resolve(readKey: () async => base64UrlEncode(key), hasData: true), key);
      expect(written, isEmpty);
    });

    test('creates a key on first launch', () async {
      expect(await resolve(), hasLength(32));
      expect(written, hasLength(1));
    });

    test('throws when reading fails', () async {
      await expectLater(
        resolve(readKey: () async => throw Exception('keystore')),
        throwsA(isA<StorageKeyUnavailableException>()),
      );
      expect(written, isEmpty);
    });

    test('throws when the key is missing but data exists', () async {
      await expectLater(resolve(hasData: true), throwsA(isA<StorageKeyUnavailableException>()));
      expect(written, isEmpty);
    });
  });

  group('With storage', () {
    late HiveStorageService storage;

    setUp(() async {
      Get.testMode = true;
      storage = HiveStorageService();
      await storage.init(isTest: true);
      await storage.clearAllSubscriptions();
    });

    tearDown(Get.reset);

    test('backups neither export nor restore premium status', () async {
      await storage.setPreference('isPremium', false);
      final backup = BackupService(storage);
      final exported = jsonDecode(backup.exportBackupJson()) as Map<String, dynamic>;
      expect(exported['preferences'], isNot(contains('isPremium')));

      final tampered = jsonEncode({
        'subscriptions': [],
        'preferences': {'isPremium': true},
      });
      expect((await backup.restoreBackup(tampered)).success, isTrue);
      expect(storage.getPreference<bool>('isPremium'), isFalse);

      await storage.importBackupJson(tampered);
      expect(storage.getPreference<bool>('isPremium'), isFalse);
    });

    test('editing keeps a cancelled subscription cancelled', () async {
      Get.put<ISubscriptionRepository>(SubscriptionRepository(storage));
      final cancelled = SubscriptionModel(
        id: 'sub_cancelled',
        name: 'Old Service',
        price: 5,
        billingCycle: BillingCycle.monthly,
        nextPaymentDate: DateTime(2030),
        category: SubscriptionCategory.other,
        isActive: false,
      );
      await storage.saveSubscription(cancelled);
      Get.put<MainAppController>(MainAppController());

      Get.routing.args = cancelled;
      final controller = Get.put(AddEditSubscriptionController());
      controller.nameController.text = 'Renamed';
      try {
        await controller.saveSubscription(_FakeContext());
      } catch (_) {
        // Snackbars need an overlay, which a plain unit test does not have.
      }

      final saved = storage.getSubscriptionById('sub_cancelled')!;
      expect(saved.name, 'Renamed');
      expect(saved.isActive, isFalse);
    });
  });
}

class _FakeContext extends Fake implements BuildContext {}

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:sub_check/src/core/common/main_app_controller/main_app_controller.dart';
import 'package:sub_check/src/core/models/subscription_model.dart';
import 'package:sub_check/src/core/repository/i_subscription_repository.dart';
import 'package:sub_check/src/core/repository/subscription_repository.dart';
import 'package:sub_check/src/core/services/backup/backup_service.dart';
import 'package:sub_check/src/core/services/hive_storage/hive_storage_service.dart';
import 'package:sub_check/src/modules/subscription_module/add_edit_subscription_module/controller/add_edit_subscription_controller.dart';
import 'package:sub_check/src/modules/subscription_module/subscription_list_module/controller/subscription_list_controller.dart';

SubscriptionModel _sub(String id, double price, String currency, {DateTime? date}) {
  return SubscriptionModel(
    id: id,
    name: id,
    price: price,
    currency: currency,
    billingCycle: BillingCycle.monthly,
    nextPaymentDate: date ?? DateTime(2030),
    category: SubscriptionCategory.other,
  );
}

/// Builds a backup the way version 1 of the app did (iterated HMAC + AES-CBC).
String _version1Backup(String password) {
  final salt = List<int>.generate(16, (i) => i);
  final iv = List<int>.generate(16, (i) => 16 - i);
  final hmac = Hmac(sha256, utf8.encode(password));
  var key = hmac.convert(salt).bytes;
  for (var i = 1; i < 1000; i++) {
    key = hmac.convert(key).bytes;
  }
  final plain = jsonEncode({'subscriptions': [_sub('old', 1, 'USD').toJson()]});
  final encrypter = enc.Encrypter(
    enc.AES(enc.Key(Uint8List.fromList(key)), mode: enc.AESMode.cbc),
  );
  return jsonEncode({
    'version': 1,
    'encrypted': true,
    'salt': base64UrlEncode(salt),
    'iv': base64UrlEncode(iv),
    'checksum': sha256.convert(utf8.encode(plain)).toString(),
    'payload': encrypter.encrypt(plain, iv: enc.IV(Uint8List.fromList(iv))).base64,
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late HiveStorageService storage;

  setUp(() async {
    Get.testMode = true;
    storage = HiveStorageService();
    await storage.init(isTest: true);
    await storage.clearAllSubscriptions();
    Get.put<ISubscriptionRepository>(SubscriptionRepository(storage));
  });

  tearDown(Get.reset);

  test('price sorting compares in the default currency', () async {
    await storage.saveSubscription(_sub('yen', 1000, 'JPY')); // about 6 USD
    await storage.saveSubscription(_sub('usd', 20, 'USD'));
    final main = Get.put(MainAppController());
    await main.loadSubscriptions();
    final controller = Get.put(SubscriptionListController())..setSort('price_desc');
    expect(controller.filteredSubscriptions.map((s) => s.id), ['usd', 'yen']);
  });

  test('deleting removes the item before the first await completes', () async {
    await storage.saveSubscription(_sub('a', 1, 'USD'));
    final main = Get.put(MainAppController());
    await main.loadSubscriptions();
    final pending = main.deleteSubscription('a');
    expect(main.subscriptions, isEmpty);
    await pending;
    expect(storage.getSubscriptionById('a'), isNull);
  });

  test('date picker range always contains the selected date', () {
    Get.put(MainAppController());
    final controller = Get.put(AddEditSubscriptionController());
    for (final date in [DateTime(2000), DateTime(2100)]) {
      controller.setPaymentDate(date);
      expect(date.isBefore(controller.firstSelectableDate), isFalse);
      expect(date.isAfter(controller.lastSelectableDate), isFalse);
    }
  });

  test('version 1 encrypted backups still restore', () async {
    final result = await BackupService(storage).restoreBackup(_version1Backup('pass'), password: 'pass');
    expect(result.success, isTrue);
    expect(storage.getSubscriptionById('old'), isNotNull);
  });

  test('encrypted backups use authenticated encryption', () async {
    await storage.saveSubscription(_sub('secret', 1, 'USD'));
    final service = BackupService(storage);
    final text = service.exportBackupJson(password: 'pass');
    final envelope = jsonDecode(text) as Map<String, dynamic>;
    expect(envelope['version'], 2);
    expect(envelope, isNot(contains('checksum')));
    expect(service.decryptPayload(text, 'pass')['subscriptions'], hasLength(1));

    final bytes = base64.decode(envelope['payload'] as String);
    bytes[0] ^= 1;
    envelope['payload'] = base64.encode(bytes);
    expect(
      () => service.decryptPayload(jsonEncode(envelope), 'pass'),
      throwsA(isA<InvalidPasswordException>()),
    );
  });
}

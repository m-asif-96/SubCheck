import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:sub_check/src/core/models/subscription_model.dart';
import 'package:sub_check/src/core/services/local_notification/local_notification_service.dart';
import 'package:sub_check/src/core/services/push_notification/push_notification_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LocalNotificationService notificationService;

  setUp(() {
    Get.reset();
    notificationService = LocalNotificationService();
  });

  group('LocalNotificationService Notification IDs', () {
    test('generateNotificationId produces deterministic 31-bit positive integers', () {
      final id1 = notificationService.generateNotificationId('sub_netflix_123');
      final id2 = notificationService.generateNotificationId('sub_netflix_123');
      final id3 = notificationService.generateNotificationId('sub_spotify_456');

      expect(id1, equals(id2));
      expect(id1, isNot(equals(id3)));
      expect(id1, isNonNegative);
      expect(id1, lessThanOrEqualTo(2147483647));
      expect(id3, isNonNegative);
      expect(id3, lessThanOrEqualTo(2147483647));
    });

    test('generateNotificationId handles various string formats safely', () {
      final ids = [
        'sub_1',
        'sub_99999999999',
        'uuid-1234-abcd-ef01',
        '',
        'special_#@!_characters',
      ].map(notificationService.generateNotificationId).toList();

      for (final id in ids) {
        expect(id, isNonNegative);
        expect(id, lessThanOrEqualTo(2147483647));
      }
    });
  });

  group('LocalNotificationService Message Formatting', () {
    test('buildReminderBody formats 2-day reminder correctly', () {
      final body = notificationService.buildReminderBody(
        name: 'Netflix',
        price: 15.49,
        currencySymbol: '\$',
        daysBeforePayment: 2,
      );

      expect(body, equals('Netflix renews in 2 days (\$15.49).'));
    });

    test('buildReminderBody formats tomorrow reminder correctly', () {
      final body = notificationService.buildReminderBody(
        name: 'Spotify',
        price: 10.99,
        currencySymbol: '\$',
        daysBeforePayment: 1,
      );

      expect(body, equals('Spotify renews tomorrow (\$10.99).'));
    });

    test('buildReminderBody formats due today reminder correctly', () {
      final body = notificationService.buildReminderBody(
        name: 'iCloud+',
        price: 9.99,
        currencySymbol: '\$',
        daysBeforePayment: 0,
      );

      expect(body, equals('iCloud+ is due for renewal today (\$9.99).'));
    });
  });

  group('LocalNotificationService Reminder Time Calculation', () {
    test('calculateReminderTime schedules 2 days before nextPaymentDate at 9:00 AM', () {
      final now = DateTime.now();
      // 10 days in the future
      final futureDate = DateTime(now.year, now.month, now.day + 10, 14, 0);

      final scheduled = notificationService.calculateReminderTime(
        paymentDate: futureDate,
        reminderDaysBefore: 2,
      );

      expect(scheduled, isNotNull);
      final expectedDate = DateTime(futureDate.year, futureDate.month, futureDate.day - 2, 9, 0);
      expect(scheduled!.year, equals(expectedDate.year));
      expect(scheduled.month, equals(expectedDate.month));
      expect(scheduled.day, equals(expectedDate.day));
      expect(scheduled.hour, equals(9));
      expect(scheduled.minute, equals(0));
    });

    test('calculateReminderTime returns null for overdue past subscriptions', () {
      final now = DateTime.now();
      final overdueDate = DateTime(now.year, now.month, now.day - 5);

      final scheduled = notificationService.calculateReminderTime(
        paymentDate: overdueDate,
        reminderDaysBefore: 2,
      );

      expect(scheduled, isNull);
    });

    test('calculateReminderTime schedules actionable time for subscriptions due today', () {
      final now = DateTime.now();
      final todayDate = DateTime(now.year, now.month, now.day, 23, 59);

      final scheduled = notificationService.calculateReminderTime(
        paymentDate: todayDate,
        reminderDaysBefore: 2,
      );

      expect(scheduled, isNotNull);
      expect(scheduled!.isAfter(now.subtract(const Duration(seconds: 1))), isTrue);
    });
  });

  group('PushNotificationService Facade Compatibility', () {
    test('PushNotificationService is a LocalNotificationService instance', () {
      final pushService = PushNotificationService();
      expect(pushService, isA<LocalNotificationService>());

      Get.put<LocalNotificationService>(pushService);
      expect(Get.find<LocalNotificationService>(), isNotNull);

      final id = pushService.generateNotificationId('sub_test');
      expect(id, isNonNegative);
    });
  });

  group('Offline Synchronization Logic', () {
    test('syncAllReminders processes active reminderEnabled subscriptions safely', () async {
      final subs = [
        SubscriptionModel(
          id: 'sub_1',
          name: 'Netflix',
          price: 15.49,
          billingCycle: BillingCycle.monthly,
          nextPaymentDate: DateTime.now().add(const Duration(days: 10)),
          category: SubscriptionCategory.entertainment,
          isActive: true,
          reminderEnabled: true,
        ),
        SubscriptionModel(
          id: 'sub_2',
          name: 'Gym',
          price: 50.00,
          billingCycle: BillingCycle.monthly,
          nextPaymentDate: DateTime.now().add(const Duration(days: 10)),
          category: SubscriptionCategory.other,
          isActive: false, // inactive
          reminderEnabled: true,
        ),
        SubscriptionModel(
          id: 'sub_3',
          name: 'Newsletter',
          price: 5.00,
          billingCycle: BillingCycle.monthly,
          nextPaymentDate: DateTime.now().add(const Duration(days: 10)),
          category: SubscriptionCategory.productivity,
          isActive: true,
          reminderEnabled: false, // disabled
        ),
      ];

      // Should not throw even in test environment without mocking
      await notificationService.syncAllReminders(subs, notificationsEnabled: true);
      await notificationService.syncAllReminders(subs, notificationsEnabled: false);
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:sub_check/src/core/models/subscription_model.dart';
import 'package:sub_check/src/core/services/local_notification/local_notification_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BillingCycle.advance', () {
    test('weekly advances by exactly 7 days', () {
      final start = DateTime(2026, 4, 1, 10, 30);
      final next = BillingCycle.weekly.advance(start);

      expect(next, equals(DateTime(2026, 4, 8, 10, 30)));
    });

    test('monthly advances mid-month by 1 month', () {
      final start = DateTime(2026, 3, 15, 9, 0);
      final next = BillingCycle.monthly.advance(start);

      expect(next, equals(DateTime(2026, 4, 15, 9, 0)));
    });

    test('monthly clamps Jan 31 to Feb 28 on a non-leap year', () {
      final start = DateTime(2023, 1, 31, 12, 0);
      final next = BillingCycle.monthly.advance(start);

      expect(next, equals(DateTime(2023, 2, 28, 12, 0)));
    });

    test('monthly clamps Jan 31 to Feb 29 on a leap year', () {
      final start = DateTime(2024, 1, 31, 12, 0);
      final next = BillingCycle.monthly.advance(start);

      expect(next, equals(DateTime(2024, 2, 29, 12, 0)));
    });

    test('monthly clamps March 31 to April 30', () {
      final start = DateTime(2026, 3, 31, 8, 0);
      final next = BillingCycle.monthly.advance(start);

      expect(next, equals(DateTime(2026, 4, 30, 8, 0)));
    });

    test('monthly rolls over December to January of next year', () {
      final start = DateTime(2026, 12, 25, 14, 0);
      final next = BillingCycle.monthly.advance(start);

      expect(next, equals(DateTime(2027, 1, 25, 14, 0)));
    });

    test('yearly advances by 1 year', () {
      final start = DateTime(2025, 6, 15, 11, 0);
      final next = BillingCycle.yearly.advance(start);

      expect(next, equals(DateTime(2026, 6, 15, 11, 0)));
    });

    test('yearly clamps Feb 29 leap day to Feb 28 on non-leap year', () {
      final start = DateTime(2024, 2, 29, 10, 0);
      final next = BillingCycle.yearly.advance(start);

      expect(next, equals(DateTime(2025, 2, 28, 10, 0)));
    });

    test('custom advances by 30 days', () {
      final start = DateTime(2026, 1, 1);
      final next = BillingCycle.custom.advance(start);

      expect(next, equals(DateTime(2026, 1, 31)));
    });
  });

  group('SubscriptionModel Auto-Renewal Rollover', () {
    final fixedToday = DateTime(2026, 5, 20);

    test('needsRollover returns true when payment date is in past', () {
      final sub = SubscriptionModel(
        id: 'sub_netflix',
        name: 'Netflix',
        price: 15.49,
        billingCycle: BillingCycle.monthly,
        nextPaymentDate: DateTime(2026, 5, 10),
        category: SubscriptionCategory.entertainment,
      );

      expect(sub.needsRollover(targetDate: fixedToday), isTrue);
    });

    test('needsRollover returns false when payment date is today or future', () {
      final subToday = SubscriptionModel(
        id: 'sub_spotify',
        name: 'Spotify',
        price: 10.99,
        billingCycle: BillingCycle.monthly,
        nextPaymentDate: DateTime(2026, 5, 20),
        category: SubscriptionCategory.music,
      );
      final subFuture = SubscriptionModel(
        id: 'sub_icloud',
        name: 'iCloud',
        price: 2.99,
        billingCycle: BillingCycle.monthly,
        nextPaymentDate: DateTime(2026, 5, 25),
        category: SubscriptionCategory.cloud,
      );

      expect(subToday.needsRollover(targetDate: fixedToday), isFalse);
      expect(subFuture.needsRollover(targetDate: fixedToday), isFalse);
    });

    test('needsRollover returns false if subscription is inactive', () {
      final sub = SubscriptionModel(
        id: 'sub_inactive',
        name: 'Gym',
        price: 50.0,
        billingCycle: BillingCycle.monthly,
        nextPaymentDate: DateTime(2026, 4, 1),
        category: SubscriptionCategory.other,
        isActive: false,
      );

      expect(sub.needsRollover(targetDate: fixedToday), isFalse);
    });

    test('calculateRolledOverDate rolls over 1 cycle when overdue by days', () {
      final sub = SubscriptionModel(
        id: 'sub_netflix',
        name: 'Netflix',
        price: 15.49,
        billingCycle: BillingCycle.monthly,
        nextPaymentDate: DateTime(2026, 5, 10),
        category: SubscriptionCategory.entertainment,
      );

      final rolled = sub.calculateRolledOverDate(targetDate: fixedToday);
      expect(rolled, equals(DateTime(2026, 6, 10)));
    });

    test('calculateRolledOverDate handles multi-cycle backlog correctly', () {
      // 3 months overdue: was Feb 15, today is May 20
      final sub = SubscriptionModel(
        id: 'sub_old',
        name: 'Old Service',
        price: 9.99,
        billingCycle: BillingCycle.monthly,
        nextPaymentDate: DateTime(2026, 2, 15),
        category: SubscriptionCategory.productivity,
      );

      final rolled = sub.calculateRolledOverDate(targetDate: fixedToday);
      // Feb 15 -> Mar 15 -> Apr 15 -> May 15 (< May 20) -> June 15 (>= May 20)
      expect(rolled, equals(DateTime(2026, 6, 15)));
    });

    test('calculateRolledOverDate handles weekly multi-cycle backlog correctly', () {
      // Due 16 days ago (May 4), today is May 20
      final sub = SubscriptionModel(
        id: 'sub_weekly',
        name: 'Weekly Meal Prep',
        price: 25.0,
        billingCycle: BillingCycle.weekly,
        nextPaymentDate: DateTime(2026, 5, 4),
        category: SubscriptionCategory.shopping,
      );

      final rolled = sub.calculateRolledOverDate(targetDate: fixedToday);
      // May 4 + 7 = May 11
      // May 11 + 7 = May 18
      // May 18 + 7 = May 25 (>= May 20)
      expect(rolled, equals(DateTime(2026, 5, 25)));
    });

    test('withRolledOverDate produces updated SubscriptionModel', () {
      final sub = SubscriptionModel(
        id: 'sub_netflix',
        name: 'Netflix',
        price: 15.49,
        billingCycle: BillingCycle.monthly,
        nextPaymentDate: DateTime(2026, 5, 10),
        category: SubscriptionCategory.entertainment,
      );

      final updated = sub.withRolledOverDate(targetDate: fixedToday);
      expect(updated.nextPaymentDate, equals(DateTime(2026, 6, 10)));
      expect(updated.id, equals(sub.id));
      expect(updated.price, equals(sub.price));
    });

    test('advanceCycle manually advances next cycle even if not overdue', () {
      final sub = SubscriptionModel(
        id: 'sub_spotify',
        name: 'Spotify',
        price: 10.99,
        billingCycle: BillingCycle.monthly,
        nextPaymentDate: DateTime(2026, 6, 1),
        category: SubscriptionCategory.music,
      );

      final paid = sub.advanceCycle(targetDate: fixedToday);
      expect(paid.nextPaymentDate, equals(DateTime(2026, 7, 1)));
    });
  });

  group('LocalNotificationService reminder handling for rolled over subscriptions', () {
    test('calculateReminderTime works correctly on future rolled over dates', () {
      final notificationService = LocalNotificationService();
      final now = DateTime.now();
      final rolledDate = DateTime(now.year, now.month, now.day + 10, 0, 0);

      final reminder = notificationService.calculateReminderTime(
        paymentDate: rolledDate,
        reminderDaysBefore: 2,
      );

      expect(reminder, isNotNull);
      final expectedDate = rolledDate.subtract(const Duration(days: 2));
      expect(reminder!.year, equals(expectedDate.year));
      expect(reminder.month, equals(expectedDate.month));
      expect(reminder.day, equals(expectedDate.day));
      expect(reminder.hour, equals(9));
      expect(reminder.minute, equals(0));
    });
  });
}

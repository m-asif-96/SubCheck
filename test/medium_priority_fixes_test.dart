import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sub_check/main.dart';
import 'package:sub_check/src/core/models/subscription_model.dart';
import 'package:sub_check/src/core/services/local_notification/local_notification_service.dart';
import 'package:get/get.dart';

SubscriptionModel _sub(DateTime date, {int daysBefore = 2, int? billingDay}) {
  return SubscriptionModel(
    id: 'sub_a',
    name: 'Netflix',
    price: 10,
    billingCycle: BillingCycle.monthly,
    nextPaymentDate: date,
    billingDay: billingDay,
    category: SubscriptionCategory.other,
    reminderDaysBefore: daysBefore,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Month-end billing', () {
    test('returns to the anchor day after a short month', () {
      final today = DateTime(2026, 1, 1);
      final feb = _sub(DateTime(2026, 1, 31)).advanceCycle(targetDate: today);
      expect(feb.nextPaymentDate, DateTime(2026, 2, 28));
      final restored = SubscriptionModel.fromJson(feb.toJson());
      expect(restored.advanceCycle(targetDate: today).nextPaymentDate, DateTime(2026, 3, 31));
    });

    test('keeps the anchor over a multi-month rollover', () {
      final sub = _sub(DateTime(2026, 1, 31));
      expect(sub.calculateRolledOverDate(targetDate: DateTime(2026, 5, 1)), DateTime(2026, 5, 31));
    });
  });

  group('Reminder planning', () {
    final service = LocalNotificationService();

    test('schedules several cycles ahead with correct wording', () {
      final plan = service.planReminders(_sub(DateTime(2026, 1, 31)), now: DateTime(2026, 1, 1));
      expect(plan.map((r) => r.time), [
        DateTime(2026, 1, 29, 9),
        DateTime(2026, 2, 26, 9),
        DateTime(2026, 3, 29, 9),
      ]);
      expect(plan.map((r) => r.id).toSet(), hasLength(3));
      expect(plan.first.body, contains('in 2 days'));
    });

    test('does not repeat a reminder whose time has passed', () {
      final now = DateTime(2026, 1, 31, 12);
      final plan = service.planReminders(_sub(DateTime(2026, 1, 31)), now: now);
      expect(plan, hasLength(3));
      expect(plan.every((r) => r.time.isAfter(now)), isTrue);
      expect(plan.first.time, DateTime(2026, 2, 26, 9));
    });
  });

  testWidgets('app starts with the given theme mode', (tester) async {
    await tester.pumpWidget(const SubCheckApp(initialRoute: '/none', themeMode: ThemeMode.dark));
    expect(tester.widget<GetMaterialApp>(find.byType(GetMaterialApp)).themeMode, ThemeMode.dark);
  });
}

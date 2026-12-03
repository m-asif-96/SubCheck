import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:sub_check/src/core/models/subscription_model.dart';

/// A reminder to be scheduled on the device.
class PlannedReminder {
  final int id;
  final String subscriptionId;
  final DateTime time;
  final String body;

  const PlannedReminder({
    required this.id,
    required this.subscriptionId,
    required this.time,
    required this.body,
  });
}

/// Offline Local Notification Service for SubCheck.
///
/// Schedules offline local alarms and reminders on device using
/// [flutter_local_notifications] and [timezone].
/// Operates 100% offline with zero internet data usage and total privacy.
class LocalNotificationService {
  final FlutterLocalNotificationsPlugin _notificationsPlugin;
  bool _isInitialized = false;
  Future<void> _pendingSync = Future.value();

  /// Upcoming billing cycles scheduled ahead, so reminders continue while the
  /// app stays closed.
  static const int cyclesAhead = 3;

  /// iOS keeps at most 64 pending notifications.
  static const int maxPendingReminders = 60;

  static const String channelId = 'sub_check_reminders';
  static const String channelName = 'Subscription Renewal Reminders';
  static const String channelDescription =
      'Offline notifications for upcoming subscription billings and renewals';

  LocalNotificationService({FlutterLocalNotificationsPlugin? notificationsPlugin})
      : _notificationsPlugin = notificationsPlugin ?? FlutterLocalNotificationsPlugin();

  bool get isInitialized => _isInitialized;

  /// Whether platform implementation is available (false in headless unit test runners)
  bool get isPlatformAvailable {
    try {
      FlutterLocalNotificationsPlatform.instance;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Initializes timezone database and native platform notification channels
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // 1. Initialize Timezone database
      tz_data.initializeTimeZones();

      // If in mockless headless test environment, finish gracefully
      if (!isPlatformAvailable) {
        _isInitialized = true;
        return;
      }

      // 2. Initialize Platform Settings
      const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      const linuxSettings = LinuxInitializationSettings(
        defaultActionName: 'Open notification',
      );

      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
        linux: linuxSettings,
      );

      await _notificationsPlugin.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: _onNotificationTapped,
      );

      // 3. Create Android Notification Channel
      final androidImplementation = _notificationsPlugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidImplementation != null) {
        const androidChannel = AndroidNotificationChannel(
          channelId,
          channelName,
          description: channelDescription,
          importance: Importance.max,
          enableVibration: true,
          showBadge: true,
        );
        await androidImplementation.createNotificationChannel(androidChannel);
      }

      // 4. Request OS permissions
      await requestPermissions();

      _isInitialized = true;
      debugPrint('[LocalNotificationService] Successfully initialized offline notification engine.');
    } catch (e, stack) {
      debugPrint('[LocalNotificationService] Initialization error (safe fallback): $e\n$stack');
      _isInitialized = true; // Mark initialized to prevent repeated crashes in headless/test
    }
  }

  /// Request permissions for Android 13+ and iOS
  Future<bool> requestPermissions() async {
    if (!isPlatformAvailable) return true;
    try {
      final androidImplementation = _notificationsPlugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidImplementation != null) {
        final notifGranted = await androidImplementation.requestNotificationsPermission() ?? false;
        await androidImplementation.requestExactAlarmsPermission();
        return notifGranted;
      }

      final iosImplementation = _notificationsPlugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (iosImplementation != null) {
        final granted = await iosImplementation.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? false;
      }

      final macImplementation = _notificationsPlugin
          .resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>();
      if (macImplementation != null) {
        final granted = await macImplementation.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? false;
      }
    } catch (e) {
      debugPrint('[LocalNotificationService] requestPermissions error: $e');
    }
    return true;
  }

  /// Generate deterministic positive 31-bit integer ID for notification from string ID
  int generateNotificationId(String subscriptionId) {
    var hash = 0;
    for (final codeUnit in subscriptionId.codeUnits) {
      hash = (hash * 31 + codeUnit) & 0x7fffffff;
    }
    return hash;
  }

  /// Calculates target offline notification time.
  /// Schedules for [reminderDaysBefore] before [paymentDate] at [reminderHour]:[reminderMinute] (default 9:00 AM).
  DateTime? calculateReminderTime({
    required DateTime paymentDate,
    int reminderDaysBefore = 2,
    int reminderHour = 9,
    int reminderMinute = 0,
  }) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final targetDate = DateTime(paymentDate.year, paymentDate.month, paymentDate.day);

    // If payment date is already overdue (strictly in the past), do not schedule
    if (targetDate.isBefore(today)) {
      return null;
    }

    // Preferred scheduled time: X days before paymentDate at 9:00 AM
    var scheduled = DateTime(
      paymentDate.year,
      paymentDate.month,
      paymentDate.day - reminderDaysBefore,
      reminderHour,
      reminderMinute,
    );

    // If scheduled time has already passed:
    if (scheduled.isBefore(now)) {
      // If payment is today or in the future, determine closest actionable time
      if (targetDate.isAtSameMomentAs(today)) {
        // Due today: if 9 AM passed, schedule in 15 seconds so user is notified today
        scheduled = now.add(const Duration(seconds: 15));
      } else {
        // Due in future (e.g. tomorrow), but reminderDaysBefore was 2+ days:
        // Schedule for today if before 9 AM, otherwise tomorrow morning
        final todayAtReminderTime = DateTime(
          now.year,
          now.month,
          now.day,
          reminderHour,
          reminderMinute,
        );
        if (todayAtReminderTime.isAfter(now)) {
          scheduled = todayAtReminderTime;
        } else {
          final tomorrowMorning = DateTime(
            now.year,
            now.month,
            now.day + 1,
            reminderHour,
            reminderMinute,
          );
          if (tomorrowMorning.isBefore(targetDate) ||
              DateTime(tomorrowMorning.year, tomorrowMorning.month, tomorrowMorning.day)
                  .isAtSameMomentAs(targetDate)) {
            scheduled = tomorrowMorning;
          } else {
            scheduled = now.add(const Duration(seconds: 15));
          }
        }
      }
    }

    return scheduled;
  }

  /// Builds human-readable notification message (e.g. "Netflix renews in 2 days ($15.49)")
  String buildReminderBody({
    required String name,
    required double price,
    required String currencySymbol,
    required int daysBeforePayment,
  }) {
    final formattedPrice = '$currencySymbol${price.toStringAsFixed(2)}';
    if (daysBeforePayment > 1) {
      return '$name renews in $daysBeforePayment days ($formattedPrice).';
    } else if (daysBeforePayment == 1) {
      return '$name renews tomorrow ($formattedPrice).';
    } else {
      return '$name is due for renewal today ($formattedPrice).';
    }
  }

  /// Reminders at their preferred time (9:00 AM, the chosen days before payment)
  /// for the next [cyclesAhead] billing cycles. Times already passed are omitted,
  /// so repeated syncs never re-send a reminder.
  List<PlannedReminder> planReminders(SubscriptionModel subscription, {DateTime? now}) {
    if (!subscription.isActive || !subscription.reminderEnabled) return [];

    final current = now ?? DateTime.now();
    final daysBefore = subscription.reminderDaysBefore ?? 2;
    var paymentDate = subscription.calculateRolledOverDate(targetDate: current);
    final planned = <PlannedReminder>[];

    // One extra pass covers a current cycle whose reminder time has passed.
    for (var i = 0; i <= cyclesAhead && planned.length < cyclesAhead; i++) {
      final time = DateTime(paymentDate.year, paymentDate.month, paymentDate.day - daysBefore, 9);
      if (time.isAfter(current)) {
        planned.add(_reminder(
          subscription,
          key: planned.isEmpty ? subscription.id : '${subscription.id}#${planned.length}',
          time: time,
          paymentDate: paymentDate,
        ));
      }
      paymentDate = subscription.billingCycle.advance(paymentDate, anchorDay: subscription.anchorDay);
    }
    return planned;
  }

  /// Key of the one-off reminder used when the preferred time of the current
  /// cycle had already passed at the moment the user saved the subscription.
  String _catchUpKey(SubscriptionModel subscription, DateTime paymentDate) =>
      '${subscription.id}#catchup#${paymentDate.year}-${paymentDate.month}-${paymentDate.day}';

  PlannedReminder? planCatchUp(SubscriptionModel subscription) {
    if (!subscription.isActive || !subscription.reminderEnabled) return null;

    final paymentDate = subscription.calculateRolledOverDate();
    final daysBefore = subscription.reminderDaysBefore ?? 2;
    final preferred = DateTime(paymentDate.year, paymentDate.month, paymentDate.day - daysBefore, 9);
    if (preferred.isAfter(DateTime.now())) return null;

    final time = calculateReminderTime(paymentDate: paymentDate, reminderDaysBefore: daysBefore);
    if (time == null) return null;
    return _reminder(
      subscription,
      key: _catchUpKey(subscription, paymentDate),
      time: time,
      paymentDate: paymentDate,
    );
  }

  PlannedReminder _reminder(
    SubscriptionModel subscription, {
    required String key,
    required DateTime time,
    required DateTime paymentDate,
  }) {
    return PlannedReminder(
      id: generateNotificationId(key),
      subscriptionId: subscription.id,
      time: time,
      body: buildReminderBody(
        name: subscription.name,
        price: subscription.price,
        currencySymbol: subscription.currencySymbol,
        daysBeforePayment: SubscriptionModel.calendarDaysBetween(time, paymentDate),
      ),
    );
  }

  /// Internal helper to dispatch zoned offline notification
  Future<void> _scheduleNotificationAt({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDateTime,
    String? payload,
  }) async {
    try {
      if (!_isInitialized) {
        await initialize();
      }
      if (!isPlatformAvailable) return;

      final androidDetails = AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDescription,
        importance: Importance.max,
        priority: Priority.high,
        styleInformation: BigTextStyleInformation(body),
        icon: '@mipmap/ic_launcher',
      );

      const darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      final details = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
        macOS: darwinDetails,
      );

      // [scheduledDateTime] is device-local, so it already identifies the exact
      // instant (DST included). Passing it as UTC avoids guessing a zone name.
      final tzDateTime = tz.TZDateTime.from(scheduledDateTime, tz.UTC);

      // Determine AndroidScheduleMode based on exact alarm permission
      var scheduleMode = AndroidScheduleMode.exactAllowWhileIdle;
      if (Platform.isAndroid) {
        final androidImplementation = _notificationsPlugin
            .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
        if (androidImplementation != null) {
          final canScheduleExact = await androidImplementation.canScheduleExactNotifications() ?? false;
          if (!canScheduleExact) {
            scheduleMode = AndroidScheduleMode.inexactAllowWhileIdle;
            debugPrint(
              '[LocalNotificationService] Exact alarm permission not granted. Falling back to inexactAllowWhileIdle.',
            );
          }
        }
      }

      try {
        await _notificationsPlugin.zonedSchedule(
          id: id,
          scheduledDate: tzDateTime,
          notificationDetails: details,
          androidScheduleMode: scheduleMode,
          title: title,
          body: body,
          payload: payload,
        );
      } catch (scheduleErr) {
        // If exact scheduling fails (e.g. SecurityException on Android 12+), gracefully retry with inexact
        if (scheduleMode == AndroidScheduleMode.exactAllowWhileIdle) {
          debugPrint(
            '[LocalNotificationService] Exact alarm scheduling failed ($scheduleErr). Retrying with inexactAllowWhileIdle.',
          );
          await _notificationsPlugin.zonedSchedule(
            id: id,
            scheduledDate: tzDateTime,
            notificationDetails: details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            title: title,
            body: body,
            payload: payload,
          );
        } else {
          rethrow;
        }
      }

      debugPrint(
        '[LocalNotificationService] Scheduled offline reminder (id: $id, mode: $scheduleMode) for $tzDateTime: "$body"',
      );
    } catch (e, stack) {
      debugPrint('[LocalNotificationService] Error scheduling notification: $e\n$stack');
    }
  }

  /// Cancel all reminders for a specific subscription ID
  Future<void> cancelReminder(String subscriptionId) async {
    try {
      if (!_isInitialized) {
        await initialize();
      }
      if (!isPlatformAvailable) return;
      await _notificationsPlugin.cancel(id: generateNotificationId(subscriptionId));
      for (final request in await getPendingReminders()) {
        if (request.payload == subscriptionId) {
          await _notificationsPlugin.cancel(id: request.id);
        }
      }
    } catch (e) {
      debugPrint('[LocalNotificationService] Error cancelling reminder: $e');
    }
  }

  /// Cancel all scheduled local notifications
  Future<void> cancelAllReminders() async {
    try {
      if (!_isInitialized) {
        await initialize();
      }
      if (!isPlatformAvailable) return;
      await _notificationsPlugin.cancelAll();
      debugPrint('[LocalNotificationService] Cancelled all pending reminders');
    } catch (e) {
      debugPrint('[LocalNotificationService] Error cancelling all reminders: $e');
    }
  }

  /// Synchronize all subscriptions with local notification engine.
  /// If notifications are disabled globally, cancels all.
  /// [changedSubscriptionId] names a subscription the user just saved, which may
  /// get a catch-up reminder if its preferred time has already passed.
  /// Calls run one after another so overlapping syncs cannot interleave.
  Future<void> syncAllReminders(
    List<SubscriptionModel> subscriptions, {
    bool notificationsEnabled = true,
    String? changedSubscriptionId,
  }) {
    final snapshot = List<SubscriptionModel>.of(subscriptions);
    return _pendingSync = _pendingSync
        .catchError((_) {})
        .then((_) => _sync(snapshot, notificationsEnabled, changedSubscriptionId));
  }

  Future<void> _sync(
    List<SubscriptionModel> subscriptions,
    bool notificationsEnabled,
    String? changedId,
  ) async {
    if (!notificationsEnabled) {
      await cancelAllReminders();
      return;
    }

    if (changedId != null) await cancelReminder(changedId);

    // Pending catch-up reminders of unchanged cycles survive the resync
    final catchUpIds = {
      for (final sub in subscriptions)
        if (sub.isActive && sub.reminderEnabled)
          generateNotificationId(_catchUpKey(sub, sub.calculateRolledOverDate())),
    };
    for (final request in await getPendingReminders()) {
      if (!catchUpIds.contains(request.id)) {
        await _notificationsPlugin.cancel(id: request.id);
      }
    }

    final planned = <PlannedReminder>[
      for (final sub in subscriptions) ...planReminders(sub),
      for (final sub in subscriptions)
        if (sub.id == changedId) ?planCatchUp(sub),
    ]..sort((a, b) => a.time.compareTo(b.time));

    for (final reminder in planned.take(maxPendingReminders)) {
      await _scheduleNotificationAt(
        id: reminder.id,
        title: 'Renewal Reminder',
        body: reminder.body,
        scheduledDateTime: reminder.time,
        payload: reminder.subscriptionId,
      );
    }
    debugPrint(
      '[LocalNotificationService] Synced reminders for ${subscriptions.length} subscriptions (global: enabled)',
    );
  }

  /// Show an immediate test notification to verify notification permissions and display
  Future<void> showTestNotification({
    String title = 'SubCheck Test Reminder',
    String body = 'Netflix renews in 2 days (\$15.49). Offline notifications active!',
  }) async {
    if (!isPlatformAvailable) return;
    try {
      const androidDetails = AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDescription,
        importance: Importance.max,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      );
      const darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );
      const details = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
        macOS: darwinDetails,
      );

      await _notificationsPlugin.show(
        id: 999999,
        title: title,
        body: body,
        notificationDetails: details,
      );
    } catch (e) {
      debugPrint('[LocalNotificationService] Error showing test notification: $e');
    }
  }

  /// Returns list of all pending scheduled notification requests
  Future<List<PendingNotificationRequest>> getPendingReminders() async {
    if (!isPlatformAvailable) return [];
    try {
      return await _notificationsPlugin.pendingNotificationRequests();
    } catch (e) {
      debugPrint('[LocalNotificationService] Error getting pending requests: $e');
      return [];
    }
  }

  void _onNotificationTapped(NotificationResponse response) {
    debugPrint('[LocalNotificationService] Notification tapped: payload=${response.payload}');
  }
}

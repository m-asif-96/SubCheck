import '../local_notification/local_notification_service.dart';

/// Legacy facade for [PushNotificationService].
///
/// Since SubCheck is 100% serverless, private, and offline with no user login,
/// cloud push notifications (FCM) cannot operate. This service extends [LocalNotificationService]
/// to schedule device alarms and reminders completely offline using `flutter_local_notifications`
/// and `timezone` with zero cellular/Wi-Fi data and guaranteed privacy.
class PushNotificationService extends LocalNotificationService {
  PushNotificationService({super.notificationsPlugin});
}

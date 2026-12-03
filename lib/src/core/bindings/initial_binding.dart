import 'package:get/get.dart';
import 'package:sub_check/src/core/common/main_app_controller/main_app_controller.dart';
import 'package:sub_check/src/core/repository/i_subscription_repository.dart';
import 'package:sub_check/src/core/repository/subscription_repository.dart';
import 'package:sub_check/src/core/services/backup/backup_service.dart';
import 'package:sub_check/src/core/services/hive_storage/hive_storage_service.dart';
import 'package:sub_check/src/core/services/local_notification/local_notification_service.dart';

class InitialBinding extends Bindings {
  @override
  void dependencies() {
    // Offline notifications
    if (!Get.isRegistered<LocalNotificationService>()) {
      Get.put<LocalNotificationService>(LocalNotificationService(), permanent: true);
    }

    // Hive Storage (in case not already initialized in main/test)
    if (!Get.isRegistered<HiveStorageService>()) {
      Get.put<HiveStorageService>(HiveStorageService(), permanent: true);
    }

    // Repository
    Get.lazyPut<ISubscriptionRepository>(
      () => SubscriptionRepository(Get.find<HiveStorageService>()),
      fenix: true,
    );

    // Backup Service
    Get.lazyPut<BackupService>(
      () => BackupService(Get.find<HiveStorageService>()),
      fenix: true,
    );

    // Global Controller (permanent)
    Get.put<MainAppController>(MainAppController(), permanent: true);
  }
}

import 'package:get/get.dart';
import 'package:sub_check/src/modules/subscription_module/dashboard_module/controller/dashboard_controller.dart';
import 'package:sub_check/src/modules/subscription_module/home_module/controller/home_controller.dart';
import 'package:sub_check/src/modules/subscription_module/subscription_list_module/controller/subscription_list_controller.dart';
import 'package:sub_check/src/modules/subscription_module/insights_module/controller/insights_controller.dart';
import 'package:sub_check/src/modules/subscription_module/settings_module/controller/settings_controller.dart';

class DashboardBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<DashboardController>(() => DashboardController());
    Get.lazyPut<HomeController>(() => HomeController());
    Get.lazyPut<SubscriptionListController>(() => SubscriptionListController());
    Get.lazyPut<InsightsController>(() => InsightsController());
    Get.lazyPut<SettingsController>(() => SettingsController());
  }
}

import 'package:get/get.dart';
import 'package:sub_check/src/modules/subscription_module/settings_module/controller/settings_controller.dart';

class SettingsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<SettingsController>(() => SettingsController());
  }
}

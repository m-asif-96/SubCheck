import 'package:get/get.dart';
import 'package:sub_check/src/modules/subscription_module/home_module/controller/home_controller.dart';

class HomeBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<HomeController>(() => HomeController());
  }
}

import 'package:get/get.dart';
import 'package:sub_check/src/modules/subscription_module/insights_module/controller/insights_controller.dart';

class InsightsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<InsightsController>(() => InsightsController());
  }
}

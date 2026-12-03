import 'package:get/get.dart';
import 'package:sub_check/src/modules/subscription_module/subscription_list_module/controller/subscription_list_controller.dart';

class SubscriptionListBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<SubscriptionListController>(() => SubscriptionListController());
  }
}

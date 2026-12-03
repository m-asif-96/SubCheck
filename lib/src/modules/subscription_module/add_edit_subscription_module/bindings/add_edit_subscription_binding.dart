import 'package:get/get.dart';
import 'package:sub_check/src/modules/subscription_module/add_edit_subscription_module/controller/add_edit_subscription_controller.dart';

class AddEditSubscriptionBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<AddEditSubscriptionController>(() => AddEditSubscriptionController());
  }
}

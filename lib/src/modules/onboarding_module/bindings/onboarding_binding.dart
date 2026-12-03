import 'package:get/get.dart';
import 'package:sub_check/src/modules/onboarding_module/controller/onboarding_controller.dart';

class OnboardingBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<OnboardingController>(() => OnboardingController());
  }
}

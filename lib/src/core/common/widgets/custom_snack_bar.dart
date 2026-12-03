import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sub_check/src/core/constants/app_colors.dart';

class CustomSnackBar {
  static void showSuccess(String message, {String title = 'Success'}) {
    if (Get.overlayContext == null) return;
    try {
      Get.snackbar(
        title,
        message,
        snackPosition: SnackPosition.TOP,
        backgroundColor: AppColors.accent.withValues(alpha: 0.95),
        colorText: Colors.white,
        margin: const EdgeInsets.all(16),
        borderRadius: 16,
        icon: const Icon(Icons.check_circle_rounded, color: Colors.white),
        duration: const Duration(seconds: 3),
      );
    } catch (_) {}
  }

  static void showError(String message, {String title = 'Error'}) {
    if (Get.overlayContext == null) return;
    try {
      Get.snackbar(
        title,
        message,
        snackPosition: SnackPosition.TOP,
        backgroundColor: AppColors.danger.withValues(alpha: 0.95),
        colorText: Colors.white,
        margin: const EdgeInsets.all(16),
        borderRadius: 16,
        icon: const Icon(Icons.error_outline_rounded, color: Colors.white),
        duration: const Duration(seconds: 3),
      );
    } catch (_) {}
  }

  static void showInfo(String message, {String title = 'SubCheck'}) {
    if (Get.overlayContext == null) return;
    try {
      Get.snackbar(
        title,
        message,
        snackPosition: SnackPosition.TOP,
        backgroundColor: AppColors.primary.withValues(alpha: 0.95),
        colorText: Colors.white,
        margin: const EdgeInsets.all(16),
        borderRadius: 16,
        icon: const Icon(Icons.info_outline_rounded, color: Colors.white),
        duration: const Duration(seconds: 3),
      );
    } catch (_) {}
  }
}

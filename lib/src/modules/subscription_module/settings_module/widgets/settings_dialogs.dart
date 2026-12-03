import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:sub_check/src/core/constants/app_colors.dart';
import 'package:sub_check/src/core/constants/app_constants.dart';

class SettingsDialogs {
  static Future<bool?> confirmClearAll() {
    return Get.dialog<bool>(
      AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Clear All Subscriptions?', style: TextStyle(fontWeight: FontWeight.w700)),
        content: const Text(
          'This will remove all saved subscriptions from your encrypted device storage. This action cannot be undone.',
          style: TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Get.back(result: true),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
  }

  static void showAbout() {
    Get.dialog(
      AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(AppConstants.appName, style: TextStyle(fontWeight: FontWeight.w700)),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Version ${AppConstants.appVersion}'),
            SizedBox(height: 10),
            Text('A minimal, offline subscription tracker.', style: TextStyle(height: 1.4)),
            SizedBox(height: 14),
            Text(
              'Privacy First: Your subscription data is stored securely on your device. We do not sell or track your private financial records.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Close')),
        ],
      ),
    );
  }
}

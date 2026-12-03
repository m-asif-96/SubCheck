import 'package:flutter/material.dart';

import 'package:sub_check/src/core/constants/app_colors.dart';
import 'package:sub_check/src/core/constants/app_constants.dart';

/// Shown instead of the app when the encrypted storage cannot be opened.
class StorageErrorApp extends StatelessWidget {
  final VoidCallback onRetry;

  const StorageErrorApp({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: AppColors.primary),
      darkTheme: ThemeData(colorSchemeSeed: AppColors.primary, brightness: Brightness.dark),
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline_rounded, size: 48),
                const SizedBox(height: 16),
                const Text(
                  AppConstants.storageErrorTitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                const Text(AppConstants.storageErrorDesc, textAlign: TextAlign.center),
                const SizedBox(height: 24),
                FilledButton(onPressed: onRetry, child: const Text(AppConstants.retry)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

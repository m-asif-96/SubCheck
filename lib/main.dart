import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:responsive_sizer/responsive_sizer.dart';

import 'package:sub_check/src/core/bindings/initial_binding.dart';
import 'package:sub_check/src/core/common/widgets/storage_error_app.dart';
import 'package:sub_check/src/core/constants/app_colors.dart';
import 'package:sub_check/src/core/constants/app_constants.dart';
import 'package:sub_check/src/core/routes/app_pages.dart';
import 'package:sub_check/src/core/services/admob/admob_service.dart';
import 'package:sub_check/src/core/services/hive_storage/hive_storage_service.dart';
import 'package:sub_check/src/core/services/local_notification/local_notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Encrypted Hive Storage
  final hiveStorageService = HiveStorageService();
  try {
    await hiveStorageService.init();
  } catch (e) {
    // Never continue with unreadable storage: existing data must stay untouched.
    debugPrint('Storage initialization failed: $e');
    runApp(const StorageErrorApp(onRetry: main));
    return;
  }
  Get.put<HiveStorageService>(hiveStorageService, permanent: true);

  // Initialize Offline Local Notifications Engine
  final localNotificationService = LocalNotificationService();
  await localNotificationService.initialize();
  Get.put<LocalNotificationService>(localNotificationService, permanent: true);

  // Set system UI overlay style
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
    ),
  );

  final hasSeenOnboarding = hiveStorageService.hasSeenOnboarding;
  final initialRoute = hasSeenOnboarding ? AppRoutes.dashboard : AppRoutes.onboarding;

  final themeName = hiveStorageService.getPreference<String>('themeMode');
  final themeMode = ThemeMode.values.asNameMap()[themeName] ?? ThemeMode.system;

  runApp(SubCheckApp(initialRoute: initialRoute, themeMode: themeMode));

  // Ads start only after the first frame, so they never delay a cold launch.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    AdMobService.init();
  });
}

class SubCheckApp extends StatelessWidget {
  final String initialRoute;
  final ThemeMode themeMode;
  const SubCheckApp({
    super.key,
    this.initialRoute = AppRoutes.dashboard,
    this.themeMode = ThemeMode.system,
  });

  @override
  Widget build(BuildContext context) {
    return ResponsiveSizer(
      builder: (context, orientation, screenType) {
        return GetMaterialApp(
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,

          // Dependency Injection
          initialBinding: InitialBinding(),

          // Routing
          initialRoute: initialRoute,
          getPages: AppPages.pages,

          // Theme Configuration
          themeMode: themeMode,
          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.light,
            primaryColor: AppColors.primary,
            scaffoldBackgroundColor: AppColors.lightBackground,
            colorScheme: ColorScheme.fromSeed(
              seedColor: AppColors.primary,
              primary: AppColors.primary,
              secondary: AppColors.accent,
              surface: AppColors.lightSurface,
              brightness: Brightness.light,
            ),
            fontFamily: 'Inter',
            appBarTheme: const AppBarTheme(
              backgroundColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              iconTheme: IconThemeData(color: AppColors.lightTextPrimary),
            ),
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            primaryColor: AppColors.primary,
            scaffoldBackgroundColor: AppColors.darkBackground,
            colorScheme: ColorScheme.fromSeed(
              seedColor: AppColors.primary,
              primary: AppColors.primary,
              secondary: AppColors.accent,
              surface: AppColors.darkSurface,
              brightness: Brightness.dark,
            ),
            fontFamily: 'Inter',
            appBarTheme: const AppBarTheme(
              backgroundColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              iconTheme: IconThemeData(color: AppColors.darkTextPrimary),
            ),
          ),
        );
      },
    );
  }
}

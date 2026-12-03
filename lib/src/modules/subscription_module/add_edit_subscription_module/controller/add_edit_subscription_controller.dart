import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sub_check/src/core/common/main_app_controller/main_app_controller.dart';
import 'package:sub_check/src/core/common/widgets/custom_snack_bar.dart';
import 'package:sub_check/src/core/models/subscription_model.dart';
import 'package:sub_check/src/core/services/admob/admob_service.dart';
import 'package:sub_check/src/core/utils/currency_converter.dart';
import 'package:sub_check/src/core/utils/custom_widgets/premium_upgrade_dialog.dart';

class ServicePreset {
  final String name;
  final double defaultPrice;
  final SubscriptionCategory category;
  final BillingCycle cycle;
  final String colorHex;

  const ServicePreset({
    required this.name,
    required this.defaultPrice,
    required this.category,
    required this.cycle,
    required this.colorHex,
  });
}

class AddEditSubscriptionController extends GetxController {
  final MainAppController _mainApp = Get.find<MainAppController>();

  // Text Controllers
  final nameController = TextEditingController();
  final priceController = TextEditingController();
  final notesController = TextEditingController();

  // Reactive State
  final selectedCurrency = 'USD'.obs;
  final selectedCurrencySymbol = '\$'.obs;
  final selectedCycle = BillingCycle.monthly.obs;
  final nextPaymentDate = DateTime.now().add(const Duration(days: 30)).obs;
  final selectedCategory = SubscriptionCategory.entertainment.obs;
  final reminderEnabled = true.obs;
  final reminderDaysBefore = 1.obs;
  final brandColorHex = RxnString('#4F46E5');
  final isEditing = false.obs;
  final editingId = RxnString();
  final isLoading = false.obs;

  final isActive = true.obs;
  SubscriptionModel? _original;

  /// Keeps the billing day anchor unless the user picked another date.
  int? get _billingDay {
    final original = _original;
    if (original == null ||
        !DateUtils.isSameDay(original.nextPaymentDate, nextPaymentDate.value)) {
      return null;
    }
    return original.billingDay;
  }

  bool get isPro => _mainApp.isPremium.value;

  final formKey = GlobalKey<FormState>();

  // Currencies available
  final List<Map<String, String>> currencyOptions = CurrencyConverter.supportedCurrencies;

  // Presets for quick selection
  static const List<ServicePreset> popularPresets = [
    ServicePreset(name: 'Netflix', defaultPrice: 15.49, category: SubscriptionCategory.entertainment, cycle: BillingCycle.monthly, colorHex: '#E50914'),
    ServicePreset(name: 'Spotify', defaultPrice: 10.99, category: SubscriptionCategory.music, cycle: BillingCycle.monthly, colorHex: '#1DB954'),
    ServicePreset(name: 'iCloud+', defaultPrice: 9.99, category: SubscriptionCategory.cloud, cycle: BillingCycle.monthly, colorHex: '#0070C9'),
    ServicePreset(name: 'ChatGPT', defaultPrice: 20.00, category: SubscriptionCategory.productivity, cycle: BillingCycle.monthly, colorHex: '#10A37F'),
    ServicePreset(name: 'YouTube', defaultPrice: 13.99, category: SubscriptionCategory.entertainment, cycle: BillingCycle.monthly, colorHex: '#FF0000'),
    ServicePreset(name: 'Figma', defaultPrice: 12.00, category: SubscriptionCategory.productivity, cycle: BillingCycle.monthly, colorHex: '#F24E1E'),
    ServicePreset(name: 'GitHub', defaultPrice: 10.00, category: SubscriptionCategory.productivity, cycle: BillingCycle.monthly, colorHex: '#6E40C9'),
    ServicePreset(name: 'Prime', defaultPrice: 14.99, category: SubscriptionCategory.shopping, cycle: BillingCycle.monthly, colorHex: '#FF9900'),
  ];

  List<ServicePreset> get presets => popularPresets;

  @override
  void onInit() {
    super.onInit();
    selectedCurrency.value = _mainApp.currency.value;
    selectedCurrencySymbol.value = _mainApp.currencySymbol.value;

    final dynamic args = Get.arguments;
    if (args is SubscriptionModel) {
      isEditing.value = true;
      editingId.value = args.id;
      isActive.value = args.isActive;
      _original = args;
      nameController.text = args.name;
      priceController.text = args.price.toStringAsFixed(2);
      notesController.text = args.notes ?? '';
      selectedCurrency.value = args.currency;
      selectedCurrencySymbol.value = args.currencySymbol;
      selectedCycle.value = args.billingCycle;
      nextPaymentDate.value = args.nextPaymentDate;
      selectedCategory.value = args.category;
      reminderEnabled.value = args.reminderEnabled;
      reminderDaysBefore.value = args.reminderDaysBefore ?? (isPro ? 2 : 1);
      brandColorHex.value = args.brandColorHex ?? '#4F46E5';
    } else if (args is ServicePreset) {
      selectPreset(args);
    } else {
      reminderDaysBefore.value = isPro ? 2 : 1;
    }
  }

  void selectPreset(ServicePreset preset) {
    nameController.text = preset.name;
    priceController.text = CurrencyConverter.convert(
      amount: preset.defaultPrice,
      from: 'USD',
      to: selectedCurrency.value,
    ).toStringAsFixed(2);
    selectedCategory.value = preset.category;
    selectedCycle.value = preset.cycle;
    brandColorHex.value = preset.colorHex;
  }

  /// The picker requires its range to contain the selected date, which may be
  /// far in the past (paused subscription) or future (restored backup).
  DateTime get firstSelectableDate {
    final yearAgo = DateTime.now().subtract(const Duration(days: 365));
    return nextPaymentDate.value.isBefore(yearAgo) ? nextPaymentDate.value : yearAgo;
  }

  DateTime get lastSelectableDate {
    final ahead = DateTime.now().add(const Duration(days: 365 * 5));
    return nextPaymentDate.value.isAfter(ahead) ? nextPaymentDate.value : ahead;
  }

  int get daysUntilSelectedDate =>
      SubscriptionModel.calendarDaysBetween(DateTime.now(), nextPaymentDate.value);

  void setActive(bool value) => isActive.value = value;

  void setCategory(SubscriptionCategory cat) {
    selectedCategory.value = cat;
  }

  void setCycle(BillingCycle cycle) {
    selectedCycle.value = cycle;
  }

  void setPaymentDate(DateTime date) {
    nextPaymentDate.value = date;
  }

  void setReminderDays(int days, BuildContext context) {
    if (days != 1 && !isPro) {
      PremiumUpgradeDialog.show(
        context: context,
        title: 'Custom Multi-Day Reminders (Pro)',
        message: 'Free tier includes standard 1-day advance reminders. Upgrade to Pro for custom 2, 3, or 7-day advance alerts.',
        featureHighlight: 'reminders',
      );
      return;
    }
    reminderDaysBefore.value = days;
  }

  void selectCurrency(String code, String symbol, BuildContext context) {
    if (code != _mainApp.currency.value && !isPro) {
      PremiumUpgradeDialog.show(
        context: context,
        title: 'Multi-Currency Conversion (Pro)',
        message: 'Free tier supports your default currency (${_mainApp.currency.value}). Upgrade to Pro to track subscriptions in any world currency with automatic conversion.',
        featureHighlight: 'currency',
      );
      return;
    }
    selectedCurrency.value = code;
    selectedCurrencySymbol.value = symbol;
  }

  Future<void> saveSubscription(BuildContext context) async {
    // Check free subscription limit for new subscriptions
    if (!isEditing.value && !_mainApp.canAddSubscription) {
      PremiumUpgradeDialog.showLimitReached(context);
      return;
    }

    final name = nameController.text.trim();
    final priceStr = priceController.text.trim().replaceAll(',', '.');

    if (name.isEmpty) {
      CustomSnackBar.showError('Please enter a subscription name');
      return;
    }

    final price = double.tryParse(priceStr);
    if (price == null || !price.isFinite || price <= 0) {
      CustomSnackBar.showError('Please enter a valid price greater than 0');
      return;
    }

    isLoading.value = true;
    try {
      if (isEditing.value && editingId.value != null) {
        final updated = SubscriptionModel(
          id: editingId.value!,
          name: name,
          price: price,
          currency: selectedCurrency.value,
          currencySymbol: selectedCurrencySymbol.value,
          billingCycle: selectedCycle.value,
          nextPaymentDate: nextPaymentDate.value,
          category: selectedCategory.value,
          notes: notesController.text.trim().isEmpty ? null : notesController.text.trim(),
          billingDay: _billingDay,
          isActive: isActive.value,
          reminderEnabled: reminderEnabled.value,
          reminderDaysBefore: reminderEnabled.value ? reminderDaysBefore.value : null,
          brandColorHex: brandColorHex.value,
        );
        await _mainApp.updateSubscription(updated);
        CustomSnackBar.showSuccess('Subscription updated successfully');
      } else {
        final newSub = SubscriptionModel(
          id: 'sub_${DateTime.now().millisecondsSinceEpoch}',
          name: name,
          price: price,
          currency: selectedCurrency.value,
          currencySymbol: selectedCurrencySymbol.value,
          billingCycle: selectedCycle.value,
          nextPaymentDate: nextPaymentDate.value,
          category: selectedCategory.value,
          notes: notesController.text.trim().isEmpty ? null : notesController.text.trim(),
          isActive: true,
          reminderEnabled: reminderEnabled.value,
          reminderDaysBefore: reminderEnabled.value ? reminderDaysBefore.value : null,
          brandColorHex: brandColorHex.value,
        );
        await _mainApp.addSubscription(newSub);
        CustomSnackBar.showSuccess('Subscription added successfully');
      }
      Get.back();
      // Only new entries count toward an interstitial, never edits.
      if (!isEditing.value) unawaited(AdMobService.recordInterstitialAction());
    } catch (e) {
      CustomSnackBar.showError('Failed to save subscription: $e');
    } finally {
      isLoading.value = false;
    }
  }

  @override
  void onClose() {
    nameController.dispose();
    priceController.dispose();
    notesController.dispose();
    super.onClose();
  }
}

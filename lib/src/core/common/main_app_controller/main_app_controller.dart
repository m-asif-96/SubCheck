import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../models/subscription_model.dart';
import '../../services/api_client/repository/i_api_repository.dart';
import '../../services/local_notification/local_notification_service.dart';

class MainAppController extends GetxController with WidgetsBindingObserver {
  final IApiRepository _apiRepository = Get.find<IApiRepository>();

  LocalNotificationService get _notificationService =>
      Get.isRegistered<LocalNotificationService>()
          ? Get.find<LocalNotificationService>()
          : LocalNotificationService();

  final themeMode = ThemeMode.system.obs;
  final currency = 'USD'.obs;
  final currencySymbol = '\$'.obs;
  final isPremium = false.obs;
  final notificationsEnabled = true.obs;

  final subscriptions = <SubscriptionModel>[].obs;
  final isLoading = false.obs;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    loadPreferences();
    loadSubscriptions();
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      checkAndAutoRolloverSubscriptions();
    }
  }

  Future<void> reloadAll() async {
    await loadPreferences();
    await loadSubscriptions();
  }

  Future<void> loadPreferences() async {
    try {
      final prefs = await _apiRepository.getUserPreferences();
      currency.value = prefs['currency'] as String? ?? 'USD';
      currencySymbol.value = prefs['currencySymbol'] as String? ?? '\$';
      isPremium.value = prefs['isPremium'] as bool? ?? false;
      notificationsEnabled.value = prefs['notificationsEnabled'] as bool? ?? true;

      final themeStr = prefs['themeMode'] as String? ?? 'system';
      if (themeStr == 'dark') {
        themeMode.value = ThemeMode.dark;
      } else if (themeStr == 'light') {
        themeMode.value = ThemeMode.light;
      } else {
        themeMode.value = ThemeMode.system;
      }
    } catch (_) {}
  }

  Future<void> loadSubscriptions() async {
    isLoading.value = true;
    try {
      final list = await _apiRepository.getSubscriptions();
      subscriptions.assignAll(list);
      await checkAndAutoRolloverSubscriptions();
      await _syncNotifications();
    } finally {
      isLoading.value = false;
    }
  }

  /// Checks all active subscriptions and rolls over any overdue billing dates
  /// to their next upcoming cycle on startup and app resume.
  Future<int> checkAndAutoRolloverSubscriptions() async {
    int rolledCount = 0;
    final now = DateTime.now();
    for (int i = 0; i < subscriptions.length; i++) {
      final sub = subscriptions[i];
      if (sub.isActive && sub.needsRollover(targetDate: now)) {
        final rolledSub = sub.withRolledOverDate(targetDate: now);
        await _apiRepository.updateSubscription(rolledSub);
        subscriptions[i] = rolledSub;
        rolledCount++;
      }
    }
    if (rolledCount > 0) {
      subscriptions.refresh();
      await _syncNotifications();
      debugPrint('[MainAppController] Auto-rolled over $rolledCount overdue subscription(s) to current cycle.');
    }
    return rolledCount;
  }

  /// Manually advances the subscription by 1 billing cycle (Mark as Paid action)
  Future<SubscriptionModel?> markSubscriptionPaid(String id) async {
    final index = subscriptions.indexWhere((s) => s.id == id);
    if (index == -1) return null;

    final sub = subscriptions[index];
    final updated = sub.advanceCycle();

    await _apiRepository.updateSubscription(updated);
    subscriptions[index] = updated;
    subscriptions.refresh();

    // Targeted delta notification reschedule for this specific subscription
    if (notificationsEnabled.value && updated.isActive && updated.reminderEnabled) {
      await _notificationService.scheduleSubscriptionReminder(updated);
    } else {
      await _notificationService.cancelReminder(updated.id);
    }

    return updated;
  }

  Future<void> _syncNotifications() async {
    try {
      await _notificationService.syncAllReminders(
        subscriptions,
        notificationsEnabled: notificationsEnabled.value,
      );
    } catch (e) {
      debugPrint('[MainAppController] Error syncing offline reminders: $e');
    }
  }

  void setThemeMode(ThemeMode mode) {
    themeMode.value = mode;
    Get.changeThemeMode(mode);
    _saveCurrentPreferences();
  }

  void toggleTheme() {
    if (themeMode.value == ThemeMode.dark) {
      setThemeMode(ThemeMode.light);
    } else {
      setThemeMode(ThemeMode.dark);
    }
  }

  void setCurrency(String code, String symbol) {
    currency.value = code;
    currencySymbol.value = symbol;
    _saveCurrentPreferences();
  }

  void toggleNotifications(bool enabled) {
    notificationsEnabled.value = enabled;
    _saveCurrentPreferences();
    _syncNotifications();
  }

  void setPremium(bool premium) {
    isPremium.value = premium;
    _saveCurrentPreferences();
  }

  Future<void> _saveCurrentPreferences() async {
    String themeStr = 'system';
    if (themeMode.value == ThemeMode.dark) themeStr = 'dark';
    if (themeMode.value == ThemeMode.light) themeStr = 'light';

    await _apiRepository.saveUserPreferences({
      'currency': currency.value,
      'currencySymbol': currencySymbol.value,
      'themeMode': themeStr,
      'notificationsEnabled': notificationsEnabled.value,
      'isPremium': isPremium.value,
    });
  }

  // Reactive calculations
  double get totalMonthlySpend {
    final targetCurrency = currency.value;
    return subscriptions
        .where((s) => s.isActive)
        .fold(0.0, (sum, item) => sum + item.monthlyEquivalentIn(targetCurrency));
  }

  double get totalYearlySpend => totalMonthlySpend * 12;

  List<SubscriptionModel> get activeSubscriptions {
    return subscriptions.where((s) => s.isActive).toList();
  }

  List<SubscriptionModel> get upcomingPayments {
    final active = activeSubscriptions;
    active.sort((a, b) => a.daysUntilPayment.compareTo(b.daysUntilPayment));
    // Include overdue payments and payments due in next 30 days
    return active.where((s) => s.daysUntilPayment <= 30).toList();
  }

  Map<SubscriptionCategory, double> get categoryBreakdown {
    final targetCurrency = currency.value;
    final Map<SubscriptionCategory, double> map = {};
    for (final sub in activeSubscriptions) {
      map[sub.category] = (map[sub.category] ?? 0.0) + sub.monthlyEquivalentIn(targetCurrency);
    }
    return map;
  }

  SubscriptionCategory? get highestSpendingCategory {
    final breakdown = categoryBreakdown;
    if (breakdown.isEmpty) return null;
    var highestEntry = breakdown.entries.first;
    for (final entry in breakdown.entries) {
      if (entry.value > highestEntry.value) {
        highestEntry = entry;
      }
    }
    return highestEntry.key;
  }

  static const int freeSubscriptionLimit = 5;

  /// Returns whether the user is eligible to add another subscription under current tier.
  bool get canAddSubscription {
    if (isPremium.value) return true;
    return subscriptions.length < freeSubscriptionLimit;
  }

  Future<void> addSubscription(SubscriptionModel sub) async {
    await _apiRepository.createSubscription(sub);
    subscriptions.add(sub);
    subscriptions.refresh();

    // Targeted delta notification schedule
    if (notificationsEnabled.value && sub.isActive && sub.reminderEnabled) {
      await _notificationService.scheduleSubscriptionReminder(sub);
    }
  }

  Future<void> updateSubscription(SubscriptionModel sub) async {
    await _apiRepository.updateSubscription(sub);
    final index = subscriptions.indexWhere((s) => s.id == sub.id);
    if (index != -1) {
      subscriptions[index] = sub;
      subscriptions.refresh();
    } else {
      subscriptions.add(sub);
      subscriptions.refresh();
    }

    // Targeted delta notification reschedule
    if (notificationsEnabled.value && sub.isActive && sub.reminderEnabled) {
      await _notificationService.scheduleSubscriptionReminder(sub);
    } else {
      await _notificationService.cancelReminder(sub.id);
    }
  }

  Future<void> deleteSubscription(String id) async {
    await _notificationService.cancelReminder(id);
    await _apiRepository.deleteSubscription(id);
    subscriptions.removeWhere((s) => s.id == id);
    subscriptions.refresh();
  }

  Future<void> toggleSubscriptionActive(String id) async {
    final updated = await _apiRepository.toggleSubscriptionStatus(id);
    final index = subscriptions.indexWhere((s) => s.id == id);
    if (index != -1) {
      subscriptions[index] = updated;
      subscriptions.refresh();
    }
    if (notificationsEnabled.value && updated.isActive && updated.reminderEnabled) {
      await _notificationService.scheduleSubscriptionReminder(updated);
    } else {
      await _notificationService.cancelReminder(updated.id);
    }
  }

  Future<void> loadSampleSubscriptions() async {
    await _apiRepository.seedDemoSubscriptions();
    await loadSubscriptions();
  }

  Future<void> clearAllSubscriptions() async {
    await _notificationService.cancelAllReminders();
    await _apiRepository.clearAllSubscriptions();
    await loadSubscriptions();
  }

  bool get hasSeenOnboarding => _apiRepository.getHasSeenOnboarding();

  Future<void> setHasSeenOnboarding(bool seen) async {
    await _apiRepository.setHasSeenOnboarding(seen);
  }
}

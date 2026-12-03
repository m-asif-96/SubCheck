import 'package:sub_check/src/core/models/subscription_model.dart';

abstract class ISubscriptionRepository {
  Future<List<SubscriptionModel>> getSubscriptions();
  Future<SubscriptionModel> getSubscriptionById(String id);
  Future<SubscriptionModel> createSubscription(SubscriptionModel subscription);
  Future<SubscriptionModel> updateSubscription(SubscriptionModel subscription);
  Future<bool> deleteSubscription(String id);
  Future<SubscriptionModel> toggleSubscriptionStatus(String id);
  Future<void> clearAllSubscriptions();
  Future<void> seedDemoSubscriptions();
  Future<Map<String, dynamic>> getUserPreferences();
  Future<void> saveUserPreferences(Map<String, dynamic> prefs);
  bool getHasSeenOnboarding();
  Future<void> setHasSeenOnboarding(bool seen);
}

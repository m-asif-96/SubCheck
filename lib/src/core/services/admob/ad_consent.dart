import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Google's User Messaging Platform: the consent form required for users in the
/// EEA, UK and Switzerland, including for non-personalized ads.
class AdConsent {
  AdConsent._();

  /// True when the user must be able to reopen their consent choices.
  static final isPrivacyOptionsRequired = false.obs;

  /// Refreshes consent, shows the form if one is due, and reports whether ads
  /// may be requested. Offline, the answer from an earlier session applies.
  static Future<bool> gather() async {
    final done = Completer<void>();
    void finish([FormError? error]) {
      if (error != null) debugPrint('[AdConsent] ${error.message}');
      if (!done.isCompleted) done.complete();
    }

    try {
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () async {
          try {
            await ConsentForm.loadAndShowConsentFormIfRequired(finish);
          } catch (e) {
            debugPrint('[AdConsent] Form failed: $e');
            finish();
          }
        },
        finish,
      );
      await done.future;
      await _refreshPrivacyOptions();
      return await ConsentInformation.instance.canRequestAds();
    } catch (e) {
      debugPrint('[AdConsent] Unavailable: $e');
      return false;
    }
  }

  static Future<void> _refreshPrivacyOptions() async {
    final status = await ConsentInformation.instance.getPrivacyOptionsRequirementStatus();
    isPrivacyOptionsRequired.value = status == PrivacyOptionsRequirementStatus.required;
  }

  static Future<void> showPrivacyOptions() async {
    try {
      await ConsentForm.showPrivacyOptionsForm((error) {
        if (error != null) debugPrint('[AdConsent] ${error.message}');
      });
      await _refreshPrivacyOptions();
    } catch (e) {
      debugPrint('[AdConsent] Privacy options failed: $e');
    }
  }
}

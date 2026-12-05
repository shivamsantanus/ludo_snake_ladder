import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// The calls [AdConsent] needs from Google's User Messaging Platform (UMP).
/// Split out so the flow can be unit-tested with a fake. The real one is
/// [UmpConsentPlatform].
abstract class ConsentPlatform {
  /// Refreshes the consent requirements for this user (region, prior choice).
  /// Throws on failure (for example when offline).
  Future<void> requestUpdate();

  /// Shows the consent form if this user still has to answer it (EEA/UK
  /// users, first launch or after the message changes). Completes when the
  /// form is dismissed or wasn't needed. Throws on a form error.
  Future<void> loadAndShowFormIfRequired();

  /// Whether ads may be requested now: consent was given, or isn't required.
  Future<bool> canRequestAds();

  /// Whether the app must offer a way to change the consent choice later
  /// (true for EEA/UK users).
  Future<bool> privacyOptionsRequired();

  /// Shows the form that lets the user change their choice.
  Future<void> showPrivacyOptionsForm();
}

/// Gathers ad consent before any ad is requested, as AdMob requires for users
/// in the EEA and the UK. Everyone else gets no form and can see ads at once.
///
/// Every method swallows platform errors: a consent failure must never crash
/// the app. It only means "no ads this session" when consent can't be
/// confirmed.
class AdConsent {
  final ConsentPlatform platform;

  AdConsent(this.platform);

  /// Whether the "Privacy choices" entry should be shown in Settings. Updated
  /// by [gather].
  final ValueNotifier<bool> privacyOptionsRequired = ValueNotifier(false);

  /// Whether ads may be requested right now, based on what UMP has stored
  /// (including a choice made in an earlier session). Doesn't show anything.
  Future<bool> canRequestAds() async {
    try {
      return await platform.canRequestAds();
    } catch (e) {
      debugPrint('AdConsent.canRequestAds failed: $e');
      return false;
    }
  }

  /// Runs Google's recommended start-up flow: refresh the consent info, show
  /// the form if it's required, then report whether ads may be requested.
  Future<bool> gather() async {
    try {
      await platform.requestUpdate();
    } catch (e) {
      // Offline or misconfigured. The stored status from an earlier session
      // still decides below.
      debugPrint('AdConsent: consent info update failed: $e');
    }
    try {
      await platform.loadAndShowFormIfRequired();
    } catch (e) {
      debugPrint('AdConsent: consent form failed: $e');
    }
    try {
      privacyOptionsRequired.value = await platform.privacyOptionsRequired();
    } catch (e) {
      debugPrint('AdConsent: privacy options status failed: $e');
    }
    return canRequestAds();
  }

  /// Opens the form that lets the user change their consent choice. Returns
  /// whether ads may be requested afterwards.
  Future<bool> showPrivacyOptions() async {
    try {
      await platform.showPrivacyOptionsForm();
    } catch (e) {
      debugPrint('AdConsent: privacy options form failed: $e');
    }
    return canRequestAds();
  }
}

/// [ConsentPlatform] backed by the UMP SDK bundled in `google_mobile_ads`.
///
/// The consent form only appears once a GDPR message is published for this
/// app in the AdMob console (Privacy & messaging). Until then UMP reports that
/// consent isn't required.
class UmpConsentPlatform implements ConsentPlatform {
  /// Optional debug settings, for example to pretend the device is in the EEA
  /// while testing. Never set in release builds.
  final ConsentDebugSettings? debugSettings;

  UmpConsentPlatform({this.debugSettings});

  @override
  Future<void> requestUpdate() {
    final done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(consentDebugSettings: debugSettings),
      () => done.complete(),
      (FormError error) =>
          done.completeError(StateError('${error.errorCode}: ${error.message}')),
    );
    return done.future;
  }

  @override
  Future<void> loadAndShowFormIfRequired() {
    final done = Completer<void>();
    ConsentForm.loadAndShowConsentFormIfRequired((FormError? error) {
      if (error == null) {
        done.complete();
      } else {
        done.completeError(StateError('${error.errorCode}: ${error.message}'));
      }
    });
    return done.future;
  }

  @override
  Future<bool> canRequestAds() => ConsentInformation.instance.canRequestAds();

  @override
  Future<bool> privacyOptionsRequired() async =>
      await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() ==
      PrivacyOptionsRequirementStatus.required;

  @override
  Future<void> showPrivacyOptionsForm() {
    final done = Completer<void>();
    ConsentForm.showPrivacyOptionsForm((FormError? error) {
      if (error == null) {
        done.complete();
      } else {
        done.completeError(StateError('${error.errorCode}: ${error.message}'));
      }
    });
    return done.future;
  }
}

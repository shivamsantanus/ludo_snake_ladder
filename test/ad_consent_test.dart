import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/ad_consent.dart';
import 'package:ludo_snake_ladder/core/ads_service.dart';
import 'package:ludo_snake_ladder/core/settings_controller.dart';
import 'package:ludo_snake_ladder/screens/settings_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';

/// Scriptable stand-in for Google's UMP SDK.
class FakeConsentPlatform implements ConsentPlatform {
  /// What canRequestAds() reports before the form runs (an earlier session).
  bool storedCanRequest;

  /// What canRequestAds() reports after the form (the user's answer).
  bool answerCanRequest;

  bool updateFails;
  bool formFails;
  bool optionsRequired;
  bool _formShown = false;
  final List<String> calls = [];

  FakeConsentPlatform({
    this.storedCanRequest = false,
    this.answerCanRequest = true,
    this.updateFails = false,
    this.formFails = false,
    this.optionsRequired = false,
  });

  @override
  Future<void> requestUpdate() async {
    calls.add('update');
    if (updateFails) throw StateError('offline');
  }

  @override
  Future<void> loadAndShowFormIfRequired() async {
    calls.add('form');
    if (formFails) throw StateError('form error');
    _formShown = true;
  }

  @override
  Future<bool> canRequestAds() async =>
      _formShown ? answerCanRequest : storedCanRequest;

  @override
  Future<bool> privacyOptionsRequired() async => optionsRequired;

  @override
  Future<void> showPrivacyOptionsForm() async {
    calls.add('options');
  }
}

void main() {
  group('AdConsent.gather', () {
    test('refreshes, shows the form, then reports the answer', () async {
      final platform = FakeConsentPlatform(answerCanRequest: true);
      final consent = AdConsent(platform);
      expect(await consent.gather(), isTrue);
      expect(platform.calls, ['update', 'form']);
    });

    test('a refused consent means no ads', () async {
      final consent = AdConsent(FakeConsentPlatform(answerCanRequest: false));
      expect(await consent.gather(), isFalse);
    });

    test('an update failure still shows the form and never throws', () async {
      final platform = FakeConsentPlatform(updateFails: true);
      expect(await AdConsent(platform).gather(), isTrue);
      expect(platform.calls, ['update', 'form']);
    });

    test('a form failure falls back to the stored status', () async {
      final consent = AdConsent(
          FakeConsentPlatform(formFails: true, storedCanRequest: false));
      expect(await consent.gather(), isFalse);
    });

    test('publishes whether privacy options are required', () async {
      final consent = AdConsent(FakeConsentPlatform(optionsRequired: true));
      expect(consent.privacyOptionsRequired.value, isFalse);
      await consent.gather();
      expect(consent.privacyOptionsRequired.value, isTrue);
    });
  });

  group('AdsService consent gating', () {
    final ads = AdsService.instance;
    late int sdkStarts;

    setUp(() {
      ads.resetForTest();
      ads.preloadOnStart = false;
      sdkStarts = 0;
      ads.startSdk = () async => sdkStarts++;
    });

    tearDown(() {
      ads.preloadOnStart = true;
      ads.consent = AdConsent(FakeConsentPlatform());
      ads.resetForTest();
    });

    test('no SDK start and no ads when consent is refused', () async {
      ads.consent = AdConsent(FakeConsentPlatform(answerCanRequest: false));
      await ads.initialize();
      expect(sdkStarts, 0);
      expect(ads.adsReady.value, isFalse);
    });

    test('starts the SDK once consent allows ads', () async {
      ads.consent = AdConsent(FakeConsentPlatform(answerCanRequest: true));
      await ads.initialize();
      expect(sdkStarts, 1);
      expect(ads.adsReady.value, isTrue);
    });

    test('earlier consent starts the SDK once, not twice', () async {
      ads.consent = AdConsent(FakeConsentPlatform(
          storedCanRequest: true, answerCanRequest: true));
      await ads.initialize();
      await ads.initialize(); // second call is a no-op
      expect(sdkStarts, 1);
    });

    test('changing the choice in privacy options can enable ads', () async {
      final platform = FakeConsentPlatform(answerCanRequest: false);
      ads.consent = AdConsent(platform);
      await ads.initialize();
      expect(ads.adsReady.value, isFalse);

      platform.answerCanRequest = true;
      await ads.showPrivacyOptions();
      expect(platform.calls.last, 'options');
      expect(ads.adsReady.value, isTrue);
    });

    test('an SDK start failure leaves ads off without throwing', () async {
      ads.consent = AdConsent(FakeConsentPlatform(answerCanRequest: true));
      ads.startSdk = () async => throw StateError('boom');
      await ads.initialize();
      expect(ads.adsReady.value, isFalse);
    });
  });

  group('Settings privacy row', () {
    tearDown(() {
      AdsService.instance.consent = AdConsent(FakeConsentPlatform());
    });

    Future<void> pumpSettings(WidgetTester tester) => tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: SettingsScreen(settings: SettingsController()),
          ),
        );

    testWidgets('hidden when privacy options are not required',
        (tester) async {
      AdsService.instance.consent = AdConsent(FakeConsentPlatform());
      await pumpSettings(tester);
      // Scroll to the end (About, below where Privacy would be) so the row
      // is really absent, not just off screen.
      await tester.scrollUntilVisible(find.text('Board Games'), 200);
      expect(find.text('Privacy choices (ads)'), findsNothing);
    });

    testWidgets('shown for users who must be offered it', (tester) async {
      final consent = AdConsent(FakeConsentPlatform());
      consent.privacyOptionsRequired.value = true;
      AdsService.instance.consent = consent;
      await pumpSettings(tester);
      await tester.scrollUntilVisible(find.text('Privacy choices (ads)'), 200);
      expect(find.text('Privacy choices (ads)'), findsOneWidget);
    });
  });
}

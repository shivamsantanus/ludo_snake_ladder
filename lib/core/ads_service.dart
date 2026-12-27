import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_consent.dart';
import 'rewarded_ads.dart';

/// Central home for AdMob configuration and one-time initialization.
///
/// Exposes platform-/build-aware ad unit IDs and initializes the Mobile Ads SDK
/// once. Two formats:
///  - **Banner** — an inline slot; the widget lives in
///    `lib/widgets/banner_ad_slot.dart` and reads [bannerAdUnitId].
///  - **Interstitial** — one full-screen ad shown at a natural break (when a
///    match ends), managed imperatively here via [loadInterstitial] /
///    [maybeShowInterstitial], rate-limited by [minInterstitialGap].
///  - **Rewarded** (F7) — opt-in videos that pay a reward ("2×" coins, an
///    item unlock); [rewarded], loaded after the SDK starts and after each
///    show.
///
/// Ads are only supported on Android/iOS. On web and Windows the
/// `google_mobile_ads` plugin channel doesn't exist, so [isSupported] gates
/// every plugin call. Under `flutter test` the platform reports as Android, so
/// what keeps tests off the plugin is [adsReady] staying false (nothing calls
/// [initialize] there). Callers degrade to the "Advertisement" placeholder.
///
/// **Consent first:** [initialize] runs the UMP consent flow ([AdConsent])
/// before starting the SDK, and no ad is requested until [adsReady] is true.
/// EEA/UK users see Google's consent form once; elsewhere it's skipped.
class AdsService {
  AdsService._();
  static final AdsService instance = AdsService._();

  /// Ads run only on Android/iOS devices. Guards against MissingPluginException
  /// on web/desktop.
  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  bool _initializeStarted = false;
  bool _sdkStarted = false;

  /// The consent flow. Replaceable in tests with a fake [ConsentPlatform].
  @visibleForTesting
  AdConsent consent = AdConsent(UmpConsentPlatform());

  /// Starts the Mobile Ads SDK. Replaceable in tests, where the plugin channel
  /// doesn't exist.
  @visibleForTesting
  Future<void> Function() startSdk = () => MobileAds.instance.initialize();

  /// Whether starting the SDK also preloads the first interstitial. Tests
  /// turn it off: `flutter test` reports Android as the platform, so
  /// [isSupported] is true there, but the ad plugin channel doesn't exist.
  @visibleForTesting
  bool preloadOnStart = true;

  /// True once consent allows ads AND the SDK has started. Banners wait on
  /// this before loading; the interstitial checks it before every load.
  final ValueNotifier<bool> adsReady = ValueNotifier(false);

  /// Whether Settings should offer "Privacy choices" (EEA/UK users).
  ValueListenable<bool> get privacyOptionsRequired =>
      consent.privacyOptionsRequired;

  /// Gathers consent, then starts the Mobile Ads SDK if ads are allowed.
  /// Safe to call unconditionally and more than once: it no-ops on
  /// unsupported platforms and after the first call. Never throws.
  Future<void> initialize() async {
    if (!isSupported || _initializeStarted) return;
    _initializeStarted = true;
    // Fast path: consent given in an earlier session lets ads start while the
    // consent info refreshes in the background.
    if (await consent.canRequestAds()) await _startSdkOnce();
    if (await consent.gather()) await _startSdkOnce();
  }

  /// Opens the UMP privacy options form (Settings → Privacy choices), then
  /// starts ads if the new choice allows them. An ad that already loaded
  /// stays until the next launch; the SDK applies the new choice to every
  /// later request.
  Future<void> showPrivacyOptions() async {
    if (!isSupported) return;
    if (await consent.showPrivacyOptions()) await _startSdkOnce();
  }

  Future<void> _startSdkOnce() async {
    if (_sdkStarted) return;
    _sdkStarted = true;
    try {
      await startSdk();
    } catch (e) {
      debugPrint('AdsService: Mobile Ads SDK failed to start: $e');
      _sdkStarted = false;
      return;
    }
    adsReady.value = true;
    // Warm up the first post-match interstitial so it's ready by the time the
    // earliest match could end.
    if (preloadOnStart) {
      loadInterstitial();
      rewarded.load();
    }
  }

  /// Restores the initial state. Tests only.
  @visibleForTesting
  void resetForTest() {
    _initializeStarted = false;
    _sdkStarted = false;
    adsReady.value = false;
    _interstitial = null;
    _loadingInterstitial = false;
    _lastInterstitialShownAt = null;
    rewarded = _defaultRewarded();
  }

  // --- Ad unit IDs -----------------------------------------------------------
  // Google's official TEST unit IDs. Showing REAL ads to yourself is an AdMob
  // policy violation, so debug always uses these. Swap the *release* constants
  // below for your own AdMob banner unit IDs when you have an account — see the
  // "Real ads via AdMob" chunk in PROJECT_PLAN.md.
  static const _testBannerAndroid = 'ca-app-pub-3940256099942544/6300978111';
  static const _testBannerIos = 'ca-app-pub-3940256099942544/2934735716';

  // Real AdMob banner unit for the "Board Games" Android app — used in release
  // builds only (debug always serves test ads above). iOS has no registered app
  // yet, so it stays on the test unit until one exists.
  static const _releaseBannerAndroid = 'ca-app-pub-6089854441357564/4938707302';
  static const _releaseBannerIos = _testBannerIos;

  /// The banner ad unit ID for the current platform and build mode.
  String get bannerAdUnitId {
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    if (kReleaseMode) {
      return isIos ? _releaseBannerIos : _releaseBannerAndroid;
    }
    return isIos ? _testBannerIos : _testBannerAndroid;
  }

  // Google's official TEST interstitial unit IDs (used in debug — showing real
  // interstitials to yourself is a policy violation).
  static const _testInterstitialAndroid = 'ca-app-pub-3940256099942544/1033173712';
  static const _testInterstitialIos = 'ca-app-pub-3940256099942544/4411468910';

  // Real interstitial unit for the "Board Games" Android app — used in release
  // builds only (debug always serves the test interstitial above). iOS has no
  // registered app yet, so it stays on the test unit until one exists.
  static const _releaseInterstitialAndroid = 'ca-app-pub-6089854441357564/3245796779';
  static const _releaseInterstitialIos = _testInterstitialIos;

  /// The interstitial ad unit ID for the current platform and build mode.
  String get interstitialAdUnitId {
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    if (kReleaseMode) {
      return isIos ? _releaseInterstitialIos : _releaseInterstitialAndroid;
    }
    return isIos ? _testInterstitialIos : _testInterstitialAndroid;
  }

  // Google's official TEST rewarded unit IDs (debug always uses these).
  static const _testRewardedAndroid = 'ca-app-pub-3940256099942544/5224354917';
  static const _testRewardedIos = 'ca-app-pub-3940256099942544/1712485313';

  // Real rewarded unit for the "Board Games" Android app (created 2026-12-20)
  // — used in release builds only (debug always serves the test unit above).
  // iOS has no registered app yet, so it stays on the test unit.
  static const _releaseRewardedAndroid = 'ca-app-pub-6089854441357564/9183990219';
  static const _releaseRewardedIos = _testRewardedIos;

  /// The rewarded ad unit ID for the current platform and build mode.
  String get rewardedAdUnitId {
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    if (kReleaseMode) {
      return isIos ? _releaseRewardedIos : _releaseRewardedAndroid;
    }
    return isIos ? _testRewardedIos : _testRewardedAndroid;
  }

  // --- Rewarded (F7) ---------------------------------------------------------

  /// The rewarded videos. Tests replace it with a fake [RewardedSource]
  /// ([resetForTest] puts the real one back).
  late RewardedSource rewarded = _defaultRewarded();

  RewardedSource _defaultRewarded() => AdMobRewarded(
        supported: () => isSupported,
        ready: adsReady,
        unitId: () => rewardedAdUnitId,
      );

  // --- Interstitial (post-match) ---------------------------------------------
  // ONE full-screen ad shown at a natural break — when a match ends, over the
  // results screen — never mid-game. Rate-limited so back-to-back rematches
  // don't spam ads. Interstitials must be loaded before they can be shown, so
  // we preload one and reload after each show/failure.

  InterstitialAd? _interstitial;
  bool _loadingInterstitial = false;
  DateTime? _lastInterstitialShownAt;

  /// Minimum gap between two interstitials. A single quick S&L rematch inside
  /// this window won't trigger a second ad. Mutable so tests can tune it.
  Duration minInterstitialGap = const Duration(minutes: 2);

  /// Preloads an interstitial if one isn't already loaded or in flight. Safe to
  /// call repeatedly; no-ops on unsupported platforms and until [adsReady].
  void loadInterstitial() {
    if (!isSupported || !adsReady.value) return;
    if (_interstitial != null || _loadingInterstitial) return;
    _loadingInterstitial = true;
    InterstitialAd.load(
      adUnitId: interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitial = ad;
          _loadingInterstitial = false;
        },
        onAdFailedToLoad: (error) {
          _interstitial = null;
          _loadingInterstitial = false;
        },
      ),
    );
  }

  /// Shows the post-match interstitial IF one is loaded and the rate-limit gap
  /// has elapsed; otherwise no-ops. Either way it kicks off loading the next
  /// one. Always safe to call — the game flow never depends on it, so a missing
  /// ad, an unsupported platform, or a show failure just means "no ad this time".
  void maybeShowInterstitial() {
    if (!isSupported) return;
    final ad = _interstitial;
    final now = DateTime.now();
    final onCooldown = _lastInterstitialShownAt != null &&
        now.difference(_lastInterstitialShownAt!) < minInterstitialGap;
    if (ad == null || onCooldown) {
      loadInterstitial(); // ready for next time
      return;
    }
    _interstitial = null;
    _lastInterstitialShownAt = now;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        loadInterstitial();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        loadInterstitial();
      },
    );
    ad.show();
  }
}

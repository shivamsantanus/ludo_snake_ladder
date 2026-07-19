import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Central home for AdMob configuration and one-time initialization.
///
/// Exposes platform-/build-aware ad unit IDs and initializes the Mobile Ads SDK
/// once. Two formats:
///  - **Banner** — an inline slot; the widget lives in
///    `lib/widgets/banner_ad_slot.dart` and reads [bannerAdUnitId].
///  - **Interstitial** — one full-screen ad shown at a natural break (when a
///    match ends), managed imperatively here via [loadInterstitial] /
///    [maybeShowInterstitial], rate-limited by [minInterstitialGap].
///
/// Ads are only supported on Android/iOS. On web, Windows, and under
/// `flutter test` the `google_mobile_ads` plugin channel doesn't exist, so
/// [isSupported] gates every plugin call — callers that respect it degrade to
/// the "Advertisement" placeholder instead of throwing `MissingPluginException`.
class AdsService {
  AdsService._();
  static final AdsService instance = AdsService._();

  /// Ads run only on Android/iOS devices. Guards against MissingPluginException
  /// on web/desktop and in the widget tests that pump the game screens.
  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  bool _initialized = false;

  /// Initializes the Mobile Ads SDK. Safe to call unconditionally and more than
  /// once — it no-ops on unsupported platforms and after the first call.
  Future<void> initialize() async {
    if (!isSupported || _initialized) return;
    _initialized = true;
    await MobileAds.instance.initialize();
    // Warm up the first post-match interstitial so it's ready by the time the
    // earliest match could end.
    loadInterstitial();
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
  /// call repeatedly; no-ops on unsupported platforms.
  void loadInterstitial() {
    if (!isSupported || _interstitial != null || _loadingInterstitial) return;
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

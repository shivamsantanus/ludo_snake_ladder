import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_snake_ladder/core/ads_service.dart';

// The interstitial (post-match) ad is driven imperatively from the game screens
// (preload on open via `loadInterstitial`, show on win via
// `maybeShowInterstitial`). That imperative path is exercised by the game-screen
// widget tests, which mount a screen and so run `loadInterstitial()` in initState
// without crashing.
//
// This unit test locks in the policy-critical bit that IS pure Dart: the unit-id
// selection. Debug/test builds (`kReleaseMode == false`) must ALWAYS resolve to a
// Google TEST interstitial unit, never the real one — otherwise we'd risk serving
// ourselves a real ad while developing (an AdMob policy violation). Release swaps
// in the real unit.
void main() {
  test('interstitial uses a Google TEST unit id in debug/test builds', () {
    expect(kReleaseMode, isFalse,
        reason: 'flutter test runs in a non-release build');

    // Google reserves the publisher id 3940256099942544 for its sample/test ad
    // units; every debug interstitial request must go through it.
    expect(
      AdsService.instance.interstitialAdUnitId,
      startsWith('ca-app-pub-3940256099942544/'),
    );
  });
}

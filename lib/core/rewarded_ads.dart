import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// How a rewarded video ended (F7).
enum RewardedResult {
  /// Watched to the end: the reward callback has run.
  rewarded,

  /// Closed before the reward was earned.
  dismissed,

  /// No video was loaded (or it failed to show). The caller says "try later".
  unavailable,
}

/// Opt-in rewarded videos (F7). The app uses one source,
/// [AdsService.rewarded]; tests swap in a fake.
abstract class RewardedSource {
  /// False where rewarded videos can never play (web, desktop). The UI
  /// hides its offers then, rather than showing a button that always fails.
  bool get available;

  /// Starts loading a video if none is loaded or loading. Safe to call often.
  void load();

  /// Plays the loaded video. [onReward] runs only from the SDK's
  /// `onUserEarnedReward`, never on load or tap; the future completes when
  /// the video closes. With nothing loaded it completes at once with
  /// [RewardedResult.unavailable] and starts a load for next time.
  Future<RewardedResult> show({required VoidCallback onReward});
}

/// [RewardedSource] on AdMob's `RewardedAd`.
class AdMobRewarded implements RewardedSource {
  /// Whether the platform has the ads plugin at all.
  final bool Function() supported;

  /// True once consent allows ads and the SDK has started.
  final ValueListenable<bool> ready;

  /// The unit id for this platform and build mode.
  final String Function() unitId;

  AdMobRewarded({
    required this.supported,
    required this.ready,
    required this.unitId,
  });

  RewardedAd? _ad;
  bool _loading = false;

  @override
  bool get available => supported();

  @override
  void load() {
    if (!supported() || !ready.value) return;
    if (_ad != null || _loading) return;
    _loading = true;
    RewardedAd.load(
      adUnitId: unitId(),
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _ad = ad;
          _loading = false;
        },
        onAdFailedToLoad: (error) {
          debugPrint('Rewarded ad failed to load: $error');
          _ad = null;
          _loading = false;
        },
      ),
    );
  }

  @override
  Future<RewardedResult> show({required VoidCallback onReward}) {
    final ad = _ad;
    if (ad == null) {
      load();
      return Future.value(RewardedResult.unavailable);
    }
    _ad = null;
    final done = Completer<RewardedResult>();
    var earned = false;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        if (!done.isCompleted) {
          done.complete(
              earned ? RewardedResult.rewarded : RewardedResult.dismissed);
        }
        load(); // the next one, ready for the next offer
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        if (!done.isCompleted) done.complete(RewardedResult.unavailable);
        load();
      },
    );
    ad.show(onUserEarnedReward: (_, __) {
      if (earned) return;
      earned = true;
      onReward();
    });
    return done.future;
  }
}

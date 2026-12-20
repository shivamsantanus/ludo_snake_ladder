import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/ads_service.dart';
import '../core/rewarded_ads.dart';
import '../theme/app_theme.dart';
import 'coin_widgets.dart';
import 'wallet_controller.dart';

/// Rewarded-video offers (F7): "Get 2×" on the results view and the daily
/// bonus, and the watch-to-unlock items in the shop. Each pays only from the
/// video's reward callback, counts toward [RewardRules.dailyAdCap], and with
/// no video loaded says so instead of failing silently.
///
/// User (2026-12-20): the buttons say what you get ("Get 2×"), not "watch an
/// ad"; the play icon marks them as a video.

/// Said when no video could be played.
const rewardedUnavailableText = 'Not available right now. Try again later.';

/// Whether rewarded offers are shown at all on this platform.
bool get rewardedOffersAvailable => AdsService.instance.rewarded.available;

bool _playing = false;

/// Plays a rewarded video that pays [coins] more coins for [reason]. Returns
/// how it went: [RewardedResult.rewarded] only when the coins were paid.
/// Ignores a second tap while a video is up, and returns
/// [RewardedResult.unavailable] when today's cap is already used up.
Future<RewardedResult> watchForCoins(
  WalletController wallet, {
  required int coins,
  required String reason,
}) async {
  if (_playing) return RewardedResult.dismissed;
  if (!wallet.canWatchAd(DateTime.now())) return RewardedResult.unavailable;
  _playing = true;
  var paid = 0;
  try {
    final result = await AdsService.instance.rewarded.show(
      onReward: () => paid = wallet.earnRewarded(coins, reason, DateTime.now()),
    );
    if (result == RewardedResult.rewarded && paid == 0) {
      return RewardedResult.dismissed; // the cap filled meanwhile
    }
    return paid > 0 ? RewardedResult.rewarded : result;
  } finally {
    _playing = false;
  }
}

/// Plays a rewarded video toward the ad-unlocked item [id]. Returns what the
/// wallet did with it, or null when no video paid out (closed early, or none
/// loaded, which also calls [unavailable]).
Future<AdUnlockResult?> watchForItem(
  WalletController wallet,
  String id, {
  void Function()? unavailable,
}) async {
  if (_playing) return null;
  _playing = true;
  AdUnlockResult? outcome;
  try {
    final result = await AdsService.instance.rewarded.show(
      onReward: () => outcome = wallet.watchedForItem(id, DateTime.now()),
    );
    if (result == RewardedResult.unavailable) unavailable?.call();
    return outcome;
  } finally {
    _playing = false;
  }
}

/// Shows [rewardedUnavailableText] in the nearest scaffold.
void showRewardedUnavailable(BuildContext context) {
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(content: Text(rewardedUnavailableText)));
}

/// The "▶ Get 2× · +N" button. [total] is what the player ends up with.
/// [soft] draws it as a gold outline (under the daily bonus's Collect);
/// [capReached] greys it out with "back tomorrow".
class DoubleCoinsButton extends StatelessWidget {
  final int total;
  final VoidCallback? onTap;
  final bool soft;
  final bool capReached;
  final double height;

  const DoubleCoinsButton({
    super.key,
    required this.total,
    required this.onTap,
    this.soft = false,
    this.capReached = false,
    this.height = 52,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final off = capReached;
    final fg = off
        ? p.inkSoft
        : soft
            ? p.ink
            : CoinColors.onGold;
    final label = off ? '2× is back tomorrow' : 'Get 2× · +$total';
    return Semantics(
      button: true,
      enabled: !off,
      label: off ? label : 'Get 2 times: $total coins, plays a short video',
      excludeSemantics: true,
      child: Material(
        color: off
            ? p.paperDeep
            : soft
                ? CoinColors.gold.withValues(alpha: 0.18)
                : CoinColors.gold,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.buttonRadius,
          side: soft && !off
              ? const BorderSide(color: CoinColors.gold, width: 1.6)
              : BorderSide.none,
        ),
        child: InkWell(
          key: const ValueKey('rewarded-double'),
          borderRadius: AppRadii.buttonRadius,
          onTap: off
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap?.call();
                },
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(off ? Icons.schedule_rounded : Icons.smart_display_rounded,
                      color: fg, size: 22),
                  const SizedBox(width: 7),
                  Text(label,
                      style: TextStyle(
                        fontFamily: AppTextStyles.fontFamily,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: fg,
                      )),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The "✓ Doubled" tag beside a doubled amount.
class DoubledTag extends StatelessWidget {
  const DoubledTag({super.key});

  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('coins-doubled'),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.check_rounded, size: 15, color: Colors.white),
          SizedBox(width: 3),
          Text('Doubled',
              style: TextStyle(
                fontFamily: AppTextStyles.fontFamily,
                fontSize: 12.5,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              )),
        ]),
      );
}

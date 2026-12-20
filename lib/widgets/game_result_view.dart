import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../economy/coin_widgets.dart';
import '../economy/rewarded_offers.dart';
import '../economy/wallet_controller.dart';
import '../theme/app_theme.dart';

/// One player's final placing, shown in the end-of-game standings list.
class ResultStanding {
  final int rank;
  final String name;
  final Color color;

  /// Short status line, e.g. "4 / 4 home" or "Square 87".
  final String detail;
  final bool isWinner;

  const ResultStanding({
    required this.rank,
    required this.name,
    required this.color,
    required this.detail,
    required this.isWinner,
  });
}

/// Celebratory end-of-game screen: a trophy spotlight in the winner's colour,
/// the final standings, and Rematch / Back-to-menu actions. Shared by every
/// game so wins feel consistent. The caller supplies the ranked [standings]
/// (most-advanced first) and the two callbacks.
class GameResultView extends StatefulWidget {
  final String winnerName;
  final Color accent;
  final List<ResultStanding> standings;

  /// Null hides the Rematch button. Online, only the host gets one (F5): it
  /// takes every phone back to the room for the next round.
  final VoidCallback? onRematch;
  final VoidCallback onBackToMenu;

  /// A small line under the Rematch button (online: where it takes everyone).
  final String? rematchNote;

  /// Shown in place of the Rematch button with a spinner, e.g. a guest's
  /// "Waiting for Hana to call a rematch…". Without [waitingSpinner], a plain
  /// notice (the host closed the room).
  final String? waitingText;
  final bool waitingSpinner;

  /// The bottom button's wording; online it leaves or closes the room.
  final String backLabel;
  final IconData backIcon;

  /// Coins this match paid this device (F11), shown as one big line above
  /// the buttons, counting up. Null or 0 hides it.
  final int? coinsEarned;

  /// The match's coins were paid a second time by a rewarded video (F7):
  /// the line shows twice [coinsEarned] with a "Doubled" tag.
  final bool coinsDoubled;

  /// Plays the "Get 2×" video (F7). Null hides the offer; so does a match
  /// that paid nothing, or one already doubled. With today's videos used up
  /// the button greys out instead.
  final VoidCallback? onDoubleCoins;

  const GameResultView({
    super.key,
    required this.winnerName,
    required this.accent,
    required this.standings,
    this.onRematch,
    required this.onBackToMenu,
    this.rematchNote,
    this.waitingText,
    this.waitingSpinner = true,
    this.backLabel = 'Back to menu',
    this.backIcon = Icons.home_rounded,
    this.coinsEarned,
    this.coinsDoubled = false,
    this.onDoubleCoins,
  });

  @override
  State<GameResultView> createState() => _GameResultViewState();
}

class _GameResultViewState extends State<GameResultView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    _Trophy(accent: widget.accent, controller: _controller),
                    const SizedBox(height: 20),
                    _FadeUp(
                      controller: _controller,
                      start: 0.35,
                      child: Column(
                        children: [
                          Text(
                            '${widget.winnerName} wins!',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.display.copyWith(
                                fontSize: 32, color: context.palette.ink),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Well played 🎉',
                            style: AppTextStyles.body.copyWith(
                                fontSize: 16, color: context.palette.inkSoft),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),
                    _FadeUp(
                      controller: _controller,
                      start: 0.5,
                      child: _StandingsCard(standings: widget.standings),
                    ),
                  ],
                ),
              ),
            ),
            _FadeUp(
              controller: _controller,
              start: 0.65,
              child: Column(
                children: [
                  if (widget.coinsEarned case final coins? when coins > 0) ...[
                    Stack(clipBehavior: Clip.none, children: [
                      _CoinsLine(
                          coins: widget.coinsDoubled ? coins * 2 : coins),
                      if (widget.coinsDoubled)
                        const Positioned(
                            right: -14, top: -12, child: DoubledTag()),
                    ]),
                    const SizedBox(height: 12),
                    if (!widget.coinsDoubled &&
                        widget.onDoubleCoins != null &&
                        rewardedOffersAvailable) ...[
                      DoubleCoinsButton(
                        total: coins * 2,
                        onTap: widget.onDoubleCoins,
                        capReached: !(WalletScope.of(context)
                                ?.canWatchAd(DateTime.now()) ??
                            false),
                      ),
                      const SizedBox(height: 14),
                    ] else
                      const SizedBox(height: 2),
                  ],
                  if (widget.onRematch != null) ...[
                    SizedBox(
                      height: 56,
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        key: const ValueKey('result-rematch'),
                        onPressed: widget.onRematch,
                        style: ElevatedButton.styleFrom(
                            backgroundColor: widget.accent),
                        icon: const Icon(Icons.refresh_rounded, size: 24),
                        label: const Text('Rematch'),
                      ),
                    ),
                    if (widget.rematchNote case final note?) ...[
                      const SizedBox(height: 6),
                      Text(
                        note,
                        key: const ValueKey('result-rematch-note'),
                        textAlign: TextAlign.center,
                        style: AppTextStyles.body.copyWith(
                            fontSize: 12.5, color: context.palette.inkSoft),
                      ),
                      const SizedBox(height: 4),
                    ] else
                      const SizedBox(height: 10),
                  ] else if (widget.waitingText case final waiting?) ...[
                    _WaitingLine(text: waiting, spinner: widget.waitingSpinner),
                    const SizedBox(height: 10),
                  ],
                  SizedBox(
                    height: 52,
                    width: double.infinity,
                    child: TextButton.icon(
                      onPressed: widget.onBackToMenu,
                      style: TextButton.styleFrom(
                        foregroundColor: context.palette.inkSoft,
                        textStyle: const TextStyle(
                          fontFamily: AppTextStyles.fontFamily,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      icon: Icon(widget.backIcon, size: 22),
                      label: Text(widget.backLabel),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "+45 coins" in one big gold pill (user, F11: just the amount, no
/// breakdown). The number counts up from 0 as the buttons fade in.
class _CoinsLine extends StatelessWidget {
  final int coins;
  const _CoinsLine({required this.coins});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return TweenAnimationBuilder<double>(
      key: const ValueKey('result-coins'),
      tween: Tween(begin: 0, end: coins.toDouble()),
      duration: const Duration(milliseconds: 1100),
      curve: const Interval(0.3, 1, curve: Curves.easeOutCubic),
      builder: (context, value, _) => Container(
        padding: const EdgeInsets.fromLTRB(8, 7, 20, 7),
        decoration: BoxDecoration(
          color: CoinColors.gold.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
              color: CoinColors.gold.withValues(alpha: 0.55), width: 1.5),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const CoinIcon(size: 38),
          const SizedBox(width: 10),
          Text(
            '+${value.round()} coins',
            style: AppTextStyles.display
                .copyWith(fontSize: 24, color: palette.ink),
          ),
        ]),
      ),
    );
  }
}

/// A guest's "Waiting for the host…" line where the Rematch button would be.
class _WaitingLine extends StatelessWidget {
  final String text;
  final bool spinner;

  const _WaitingLine({required this.text, required this.spinner});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      key: const ValueKey('result-waiting'),
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: AppRadii.buttonRadius,
        border: Border.all(color: palette.surfaceLine),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (spinner) ...[
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                  strokeWidth: 2.4, color: palette.inkSoft),
            ),
            const SizedBox(width: 10),
          ],
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: AppTextStyles.body.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: palette.inkSoft),
            ),
          ),
        ],
      ),
    );
  }
}

/// A trophy medallion that pops in with an elastic scale and a soft glow ring.
class _Trophy extends StatelessWidget {
  final Color accent;
  final AnimationController controller;

  const _Trophy({required this.accent, required this.controller});

  @override
  Widget build(BuildContext context) {
    final scale = CurvedAnimation(
      parent: controller,
      curve: const Interval(0, 0.6, curve: Curves.elasticOut),
    );
    return ScaleTransition(
      scale: scale,
      child: Container(
        width: 132,
        height: 132,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              accent.withValues(alpha: 0.22),
              accent.withValues(alpha: 0.0),
            ],
          ),
        ),
        child: Center(
          child: Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.lerp(accent, Colors.white, 0.28)!,
                  accent,
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.45),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: const Icon(
              Icons.emoji_events_rounded,
              color: Colors.white,
              size: 52,
            ),
          ),
        ),
      ),
    );
  }
}

class _StandingsCard extends StatelessWidget {
  final List<ResultStanding> standings;

  const _StandingsCard({required this.standings});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: context.palette.surfaceLine),
        boxShadow: kSoftShadow,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      child: Column(
        children: [
          for (int i = 0; i < standings.length; i++) ...[
            if (i > 0) Divider(height: 1, color: context.palette.surfaceLine),
            _StandingRow(standing: standings[i]),
          ],
        ],
      ),
    );
  }
}

class _StandingRow extends StatelessWidget {
  final ResultStanding standing;

  const _StandingRow({required this.standing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          SizedBox(
            width: 26,
            child: Text(
              '${standing.rank}',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: standing.isWinner
                    ? standing.color
                    : context.palette.inkSoft,
              ),
            ),
          ),
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: standing.color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              standing.name,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                fontWeight:
                    standing.isWinner ? FontWeight.w800 : FontWeight.w600,
                color: context.palette.ink,
              ),
            ),
          ),
          Text(
            standing.detail,
            style: AppTextStyles.body.copyWith(fontSize: 13),
          ),
          if (standing.isWinner) ...[
            const SizedBox(width: 8),
            Icon(Icons.emoji_events_rounded, size: 18, color: standing.color),
          ],
        ],
      ),
    );
  }
}

/// Fades + slides its child upward, starting at [start] (0–1) through the
/// parent [controller], so the result elements stagger in after the trophy.
class _FadeUp extends StatelessWidget {
  final AnimationController controller;
  final double start;
  final Widget child;

  const _FadeUp({
    required this.controller,
    required this.start,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final anim = CurvedAnimation(
      parent: controller,
      curve: Interval(start, math.min(1.0, start + 0.4),
          curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: anim,
      builder: (context, child) {
        return Opacity(
          opacity: anim.value,
          child: Transform.translate(
            offset: Offset(0, 16 * (1 - anim.value)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

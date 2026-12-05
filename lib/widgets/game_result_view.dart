import 'dart:math' as math;

import 'package:flutter/material.dart';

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
  /// Null hides the Rematch button — an online match can't rematch locally
  /// without every other device diverging (rematch-in-room is Phase E).
  final VoidCallback? onRematch;
  final VoidCallback onBackToMenu;

  const GameResultView({
    super.key,
    required this.winnerName,
    required this.accent,
    required this.standings,
    this.onRematch,
    required this.onBackToMenu,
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
                            style: AppTextStyles.display
                                .copyWith(fontSize: 32, color: context.palette.ink),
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
                  if (widget.onRematch != null) ...[
                    SizedBox(
                      height: 56,
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: widget.onRematch,
                        style: ElevatedButton.styleFrom(
                            backgroundColor: widget.accent),
                        icon: const Icon(Icons.refresh_rounded, size: 24),
                        label: const Text('Rematch'),
                      ),
                    ),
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
                      icon: const Icon(Icons.home_rounded, size: 22),
                      label: const Text('Back to menu'),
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
            if (i > 0)
              Divider(height: 1, color: context.palette.surfaceLine),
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
            Icon(Icons.emoji_events_rounded,
                size: 18, color: standing.color),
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

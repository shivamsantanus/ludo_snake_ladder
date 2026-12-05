import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A tappable dice face, reused by every game screen.
///
/// Tapping the die itself plays a brief cycling-faces animation before settling
/// on [value]. Because the animation is driven by the tap (not by a change in
/// [value]), rolling the same number twice in a row still animates. Pass
/// [onRoll] as null to disable rolling (e.g. while a move is pending); the die
/// is also inert for the duration of the animation.
///
/// Pass [autoRollAfter] to auto-roll when the player leaves the die untouched:
/// while the die is armed (rollable and not animating) a countdown runs and, on
/// expiry, rolls exactly as a tap would. A circular progress ring around the die
/// — a visible round track with a coloured arc that depletes — shows the time
/// remaining so the player can see it coming (and tap first if they want). Any
/// change that disarms the die (a tap, a pending move, the turn ending) resets
/// the countdown, so it only fires on genuine inactivity. Leave it null to
/// disable auto-roll (no countdown ring).
class DiceWidget extends StatefulWidget {
  final int value;
  final VoidCallback? onRoll;

  /// Colours the die face (e.g. the current player's colour). When null the
  /// die is plain white with dark pips.
  final Color? accent;

  /// How long the die may sit rollable-but-untouched before it rolls itself.
  /// Null disables auto-roll.
  final Duration? autoRollAfter;

  /// Edge length of the die face in logical pixels. The countdown ring and
  /// internal padding scale from this, so a larger die stays proportional.
  final double size;

  /// Online play: bumps each time ANY device's roll is applied. A change plays
  /// the roll animation even though nobody tapped this die — so you see the
  /// other players roll. A roll this die was tapped for already spun, so its
  /// own signal is swallowed rather than spinning twice. Null (hotseat) keeps
  /// the purely tap-driven behaviour.
  final int? rollSignal;

  const DiceWidget({
    super.key,
    required this.value,
    required this.onRoll,
    this.accent,
    this.autoRollAfter,
    this.size = 64,
    this.rollSignal,
  });

  @override
  State<DiceWidget> createState() => _DiceWidgetState();
}

class _DiceWidgetState extends State<DiceWidget> with TickerProviderStateMixin {
  static const int _faceSwaps = 8;

  late final AnimationController _controller;

  /// Drives the auto-roll countdown (duration == [DiceWidget.autoRollAfter]).
  /// Its 0→1 value both paints the depleting countdown ring and, on completion,
  /// triggers the auto-roll. Only ever runs while the die is armed.
  late final AnimationController _autoRollController;

  /// Gentle "breathing" pulse while the die is armed and waiting to be rolled,
  /// so it invites a tap and quietly signals whose turn it is. Repeats
  /// (reversing) only while armed.
  late final AnimationController _idle;

  final math.Random _rng = math.Random();

  /// The face currently shown: [widget.value] at rest, a random 1-6 mid-roll.
  int _face = 0;
  int _lastSwap = -1;
  bool _rolling = false;

  @override
  void initState() {
    super.initState();
    // Before the first roll (and after a turn is handed over) [value] is 0,
    // which draws as a blank "not rolled yet" face — clearer than carrying the
    // previous player's number into the new player's coloured die.
    _face = widget.value;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )
      ..addListener(_onTick)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          setState(() {
            _rolling = false;
            _face = widget.value; // settle on the real result
          });
        }
      });
    _autoRollController = AnimationController(
      vsync: this,
      // Fallback duration is irrelevant when auto-roll is off (never started).
      duration: widget.autoRollAfter ?? const Duration(seconds: 1),
    )..addStatusListener((status) {
        // Countdown elapsed with no tap → roll for the player.
        if (status == AnimationStatus.completed && mounted) _handleRoll();
      });
    _idle = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
  }

  @override
  void didUpdateWidget(DiceWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.rollSignal != null && widget.rollSignal != oldWidget.rollSignal) {
      if (_tapPending) {
        _tapPending = false; // our own tap's roll — it already spun
      } else if (!_rolling) {
        _spin(); // someone else rolled
        return;
      }
    } else if (_tapPending &&
        oldWidget.onRoll == null &&
        widget.onRoll != null) {
      // Rollable again with no roll applied: the request was dropped or timed
      // out, so stop waiting to swallow a signal that will never come.
      _tapPending = false;
    }
    // Reflect an external value change while at rest (e.g. a rematch resets
    // [value] to 0, or a resumed game supplies a saved roll). Mid-roll the
    // animation owns the face and settles itself, so leave it alone then.
    if (!_rolling && widget.value != oldWidget.value) {
      setState(() => _face = widget.value);
    }
  }

  @override
  void dispose() {
    _idle.dispose();
    _autoRollController.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// True when a manual tap would be accepted: auto-roll is on, a roll is legal
  /// ([DiceWidget.onRoll] set) and we're not mid-animation.
  bool get _armed =>
      widget.autoRollAfter != null && widget.onRoll != null && !_rolling;

  /// Run the countdown exactly while the die is armed. Called from [build], so
  /// every state change that flips the armed status re-syncs it. Idempotent: an
  /// already-running countdown is left alone (repeated rebuilds don't reset it),
  /// and a disarmed countdown is stopped and wound back to full.
  void _syncAutoRoll() {
    if (_armed) {
      if (_autoRollController.duration != widget.autoRollAfter) {
        _autoRollController.duration = widget.autoRollAfter;
      }
      if (!_autoRollController.isAnimating && !_autoRollController.isCompleted) {
        _autoRollController.forward();
      }
      if (!_idle.isAnimating) _idle.repeat(reverse: true);
    } else {
      if (_autoRollController.isAnimating) _autoRollController.stop();
      if (_autoRollController.value != 0) _autoRollController.value = 0;
      if (_idle.isAnimating) {
        _idle.stop();
        _idle.value = 0;
      }
    }
  }

  void _onTick() {
    final swap = (_controller.value * _faceSwaps).floor();
    if (swap != _lastSwap) {
      _lastSwap = swap;
      setState(() => _face = _rng.nextInt(6) + 1);
    }
  }

  /// Set when this die was tapped in online mode, until that roll's
  /// [DiceWidget.rollSignal] arrives (see there).
  bool _tapPending = false;

  void _handleRoll() {
    if (_rolling || widget.onRoll == null) return;
    _tapPending = widget.rollSignal != null;
    _rolling = true; // block re-entry before handing control to onRoll
    // Fire the actual roll now; [value] updates synchronously and we reveal it
    // when the animation completes.
    widget.onRoll!.call();
    _spin();
  }

  void _spin() {
    _rolling = true;
    _lastSwap = -1;
    _controller.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    _syncAutoRoll();
    final enabled = widget.onRoll != null && !_rolling;
    final accent = widget.accent;
    // Coloured die: a strong accent face with legible pips (dark on light
    // colours like amber, white on darker ones).
    final faceColor = accent ?? Colors.white;
    final pipColor = accent == null
        ? Colors.black87
        : (faceColor.computeLuminance() > 0.5 ? Colors.black87 : Colors.white);
    final borderColor = accent == null ? Colors.black26 : Color.lerp(accent, Colors.black, 0.2)!;
    final ringColor = accent ?? Colors.black54;
    final dieSize = widget.size;
    // The ring sits around the die with a little breathing room, so the round
    // "empty" track is clearly visible.
    final ringSize = dieSize + 18;
    final die = AnimatedBuilder(
      // Rebuilds on the roll wobble AND the idle breathing pulse.
      animation: Listenable.merge([_controller, _idle]),
      builder: (context, child) {
        final t = _controller.value;
        // Wobble that peaks mid-roll and returns upright at rest.
        final rollScale = 1 + 0.18 * math.sin(math.pi * t);
        final angle = 0.5 * math.pi * math.sin(math.pi * t);
        // Gentle breathing while armed and idle (adds life; disabled mid-roll).
        final idleScale =
            _armed ? 1 + 0.05 * Curves.easeInOut.transform(_idle.value) : 1.0;
        return Transform.rotate(
          angle: angle,
          child: Transform.scale(scale: rollScale * idleScale, child: child),
        );
      },
      child: Container(
        width: dieSize,
        height: dieSize,
        padding: EdgeInsets.all(dieSize * 0.15),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(faceColor, Colors.white, 0.3)!, faceColor],
          ),
          border: Border.all(color: borderColor, width: 1.5),
          borderRadius: BorderRadius.circular(dieSize * 0.19),
          boxShadow: const [
            BoxShadow(color: Colors.black26, blurRadius: 5, offset: Offset(0, 2)),
          ],
        ),
        // Pips (blank when [_face] is 0 — a "roll me" state).
        child: _DiceFace(value: _face, pipColor: pipColor),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          key: const ValueKey('dice-tap'),
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? _handleRoll : null,
          child: SizedBox(
            width: ringSize,
            height: ringSize,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Circular countdown: a visible round track with a coloured arc
                // that depletes as the inactivity timer runs down. Only while
                // armed; disarming hides it.
                if (_armed)
                  Positioned.fill(
                    child: AnimatedBuilder(
                      key: const ValueKey('dice-timer-ring'),
                      animation: _autoRollController,
                      builder: (context, _) => CustomPaint(
                        painter: _CountdownRingPainter(
                          progress: 1 - _autoRollController.value,
                          color: ringColor,
                        ),
                      ),
                    ),
                  ),
                die,
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        AnimatedOpacity(
          opacity: enabled ? 1 : 0,
          duration: const Duration(milliseconds: 150),
          child: Text(
            'Tap to roll',
            // Theme ink, not a fixed black: black54 vanished on the dark dock.
            style: TextStyle(
              color: Theme.of(context).extension<AppPalette>()?.inkSoft ??
                  Colors.black54,
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }
}

/// A circular countdown: a faint full-circle track (the visible "empty" round
/// space) with a coloured arc on top that depletes from a full circle to
/// nothing as [progress] runs 1 → 0. Starts at 12 o'clock and unwinds clockwise.
class _CountdownRingPainter extends CustomPainter {
  /// 1 = full time left (whole ring), 0 = time's up (no arc).
  final double progress;
  final Color color;

  _CountdownRingPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.shortestSide * 0.055;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide - stroke) / 2;

    // Track — the round empty space, always visible while the ring shows.
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = color.withValues(alpha: 0.2),
    );

    // Depleting arc.
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _CountdownRingPainter old) =>
      old.progress != progress || old.color != color;
}

/// Renders a classic die face for [value] (1-6) as pips on a 3x3 grid.
/// A [value] of 0 (no roll yet) renders a blank face.
class _DiceFace extends StatelessWidget {
  final int value;
  final Color pipColor;

  const _DiceFace({required this.value, this.pipColor = Colors.black87});

  /// Which of the nine 3x3 slots hold a pip, per face value.
  static const Map<int, List<int>> _pips = {
    1: [4],
    2: [0, 8],
    3: [0, 4, 8],
    4: [0, 2, 6, 8],
    5: [0, 2, 4, 6, 8],
    6: [0, 2, 3, 5, 6, 8],
  };

  @override
  Widget build(BuildContext context) {
    final slots = _pips[value] ?? const <int>[];
    return Column(
      children: List.generate(3, (row) {
        return Expanded(
          child: Row(
            children: List.generate(3, (col) {
              final index = row * 3 + col;
              final filled = slots.contains(index);
              return Expanded(
                child: Center(
                  child: filled
                      ? FractionallySizedBox(
                          widthFactor: 0.6,
                          heightFactor: 0.6,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: pipColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              );
            }),
          ),
        );
      }),
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';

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
/// expiry, rolls exactly as a tap would. A shrinking ring around the die shows
/// the time remaining so the player can see it coming (and tap first if they
/// want). Any change that disarms the die (a tap, a pending move, the turn
/// ending) resets the countdown, so it only fires on genuine inactivity. Leave
/// it null to disable auto-roll (no countdown, no ring).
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

  const DiceWidget({
    super.key,
    required this.value,
    required this.onRoll,
    this.accent,
    this.autoRollAfter,
    this.size = 64,
  });

  @override
  State<DiceWidget> createState() => _DiceWidgetState();
}

class _DiceWidgetState extends State<DiceWidget> with TickerProviderStateMixin {
  static const int _faceSwaps = 8;

  late final AnimationController _controller;

  /// Drives the auto-roll countdown (duration == [DiceWidget.autoRollAfter]).
  /// Its 0→1 value both paints the shrinking ring and, on completion, triggers
  /// the auto-roll. Only ever runs while the die is armed.
  late final AnimationController _autoRollController;

  final math.Random _rng = math.Random();

  /// The face currently shown: [widget.value] at rest, a random 1-6 mid-roll.
  int _face = 0;
  int _lastSwap = -1;
  bool _rolling = false;

  @override
  void initState() {
    super.initState();
    // Before the first roll [value] is 0, which draws as a blank face. Show a
    // resting "1" instead so a fresh game never shows an empty die.
    _face = widget.value == 0 ? 1 : widget.value;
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
  }

  @override
  void didUpdateWidget(DiceWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Reflect an external value change while at rest (e.g. a rematch resets
    // [value] to 0, or a resumed game supplies a saved roll). Mid-roll the
    // animation owns the face and settles itself, so leave it alone then.
    if (!_rolling && widget.value != oldWidget.value) {
      setState(() => _face = widget.value == 0 ? 1 : widget.value);
    }
  }

  @override
  void dispose() {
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
    } else {
      if (_autoRollController.isAnimating) _autoRollController.stop();
      if (_autoRollController.value != 0) _autoRollController.value = 0;
    }
  }

  void _onTick() {
    final swap = (_controller.value * _faceSwaps).floor();
    if (swap != _lastSwap) {
      _lastSwap = swap;
      setState(() => _face = _rng.nextInt(6) + 1);
    }
  }

  void _handleRoll() {
    if (_rolling || widget.onRoll == null) return;
    _rolling = true;
    _lastSwap = -1;
    // Fire the actual roll now; [value] updates synchronously and we reveal it
    // when the animation completes.
    widget.onRoll!.call();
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
    // The countdown ring hugs the die with a little breathing room; everything
    // scales from [widget.size] so the die can grow without looking off.
    final ringColor = accent ?? Colors.black54;
    final dieSize = widget.size;
    final ringSize = dieSize + 20;
    final die = AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = _controller.value;
        // Wobble that peaks mid-roll and returns upright at rest.
        final scale = 1 + 0.18 * math.sin(math.pi * t);
        final angle = 0.5 * math.pi * math.sin(math.pi * t);
        return Transform.rotate(
          angle: angle,
          child: Transform.scale(scale: scale, child: child),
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
          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 5, offset: Offset(0, 2))],
        ),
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
                // Auto-roll countdown: a ring that empties as the timer runs
                // down. Only while the die is armed (see [_armed]); disarming
                // winds it back to full and hides it.
                if (_armed)
                  Positioned.fill(
                    child: AnimatedBuilder(
                      animation: _autoRollController,
                      builder: (context, _) => CircularProgressIndicator(
                        // 1 → 0 as time elapses, so the arc shrinks away.
                        value: 1 - _autoRollController.value,
                        strokeWidth: 3.5,
                        valueColor: AlwaysStoppedAnimation(ringColor),
                        backgroundColor: ringColor.withValues(alpha: 0.15),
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
          child: const Text(
            'Tap to roll',
            style: TextStyle(color: Colors.black54, fontSize: 12),
          ),
        ),
      ],
    );
  }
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

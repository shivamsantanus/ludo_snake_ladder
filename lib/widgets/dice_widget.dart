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
///
/// The Ludo screen uses a compact variant inside the active player's card:
/// [rollStyle] [DiceRollStyle.toss], no ring ([showTimerRing] false; the
/// card's edge shows the time instead, fed by [countdown]), no hint
/// ([showHint] false), and a gold burst on a 6 ([celebrateSix]).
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
  /// other players roll. A tap on this die only shakes it while the result
  /// travels; its own signal then plays the toss, so the die never lands on a
  /// face it doesn't know yet. Null (hotseat) keeps the purely tap-driven
  /// behaviour.
  final int? rollSignal;

  /// How the die moves when it rolls. Defaults to the original wobble.
  final DiceRollStyle rollStyle;

  /// Draw the circular countdown ring round the die while auto-roll runs.
  /// Off when the countdown is shown somewhere else (see [countdown]).
  final bool showTimerRing;

  /// Show the "Tap to roll" hint under the die.
  final bool showHint;

  /// Receives the auto-roll countdown: the fraction of time left (1 → 0)
  /// while it runs, null while the die is not armed. Lets a parent draw the
  /// timer itself (the Ludo player card's edge).
  final ValueNotifier<double?>? countdown;

  /// Play a gold burst when the die settles on a 6 (Ludo: roll again).
  final bool celebrateSix;

  /// Called with the face the die settled on, each time a roll animation
  /// ends (a tap, an auto-roll, or another device's roll).
  final ValueChanged<int>? onSettled;

  const DiceWidget({
    super.key,
    required this.value,
    required this.onRoll,
    this.accent,
    this.autoRollAfter,
    this.size = 64,
    this.rollSignal,
    this.rollStyle = DiceRollStyle.wobble,
    this.showTimerRing = true,
    this.showHint = true,
    this.countdown,
    this.celebrateSix = false,
    this.onSettled,
  });

  @override
  State<DiceWidget> createState() => _DiceWidgetState();
}

/// The roll animation.
enum DiceRollStyle {
  /// ~600 ms: tips 90°, grows, faces flick, settles (the original).
  wobble,

  /// ~800 ms: flips up off its card while spinning, then lands with two small
  /// bounces. The result shows from the moment it lands.
  toss,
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

  /// The gold "rolled a 6" burst ([DiceWidget.celebrateSix]): pops in once
  /// when the die settles on a 6, then holds until the face changes.
  late final AnimationController _six;

  /// Online only: this die was tapped and the result is still on its way
  /// (every online roll goes through the room's log, even the host's own).
  /// The die shakes in place with its faces flicking until the roll's
  /// [DiceWidget.rollSignal] arrives, then tosses and lands on the real
  /// number. Tossing straight away landed before the number was known and
  /// showed a blank face for the whole round trip.
  late final AnimationController _shake;
  bool _waiting = false;
  int _lastShakeSwap = -1;

  /// Share of the toss spent in the air; the rest is the landing bounces.
  static const double _airborne = 0.7;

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
      duration: _rollDuration,
    )
      ..addListener(_onTick)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          setState(() {
            _rolling = false;
            _face = widget.value; // settle on the real result
          });
          if (widget.celebrateSix && _face == 6) _six.forward(from: 0);
          widget.onSettled?.call(_face);
        }
      });
    _autoRollController = AnimationController(
      vsync: this,
      // Fallback duration is irrelevant when auto-roll is off (never started).
      duration: widget.autoRollAfter ?? const Duration(seconds: 1),
    )
      ..addListener(_reportCountdown)
      ..addStatusListener((status) {
        // Countdown elapsed with no tap → roll for the player.
        if (status == AnimationStatus.completed && mounted) _handleRoll();
      });
    _idle = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _six = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    if (widget.celebrateSix && _face == 6) _six.value = 1;
    _shake = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
    )..addListener(_onShakeTick);
  }

  /// Flicks a random face every ~90 ms while [_waiting].
  void _onShakeTick() {
    final ms = _shake.lastElapsedDuration?.inMilliseconds ?? 0;
    final swap = ms ~/ 90;
    if (swap != _lastShakeSwap) {
      _lastShakeSwap = swap;
      setState(() => _face = _rng.nextInt(6) + 1);
    }
  }

  void _startWaiting() {
    _waiting = true;
    _rolling = true;
    _lastShakeSwap = -1;
    _six.value = 0;
    _shake.repeat(reverse: true);
  }

  void _stopWaiting() {
    _waiting = false;
    _shake.stop();
    _shake.value = 0;
  }

  Duration get _rollDuration => widget.rollStyle == DiceRollStyle.toss
      ? const Duration(milliseconds: 800)
      : const Duration(milliseconds: 600);

  /// Publishes the time left to [DiceWidget.countdown] while armed.
  void _reportCountdown() {
    if (_armed) widget.countdown?.value = 1 - _autoRollController.value;
  }

  @override
  void didUpdateWidget(DiceWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.rollSignal != null &&
        widget.rollSignal != oldWidget.rollSignal) {
      if (_waiting) {
        // Our own tap's result is here: toss now, landing on the real face.
        _tapPending = false;
        _stopWaiting();
        _spin();
        return;
      } else if (_tapPending) {
        _tapPending = false;
      } else if (!_rolling) {
        _spin(); // someone else rolled
        return;
      }
    } else if (_tapPending &&
        oldWidget.onRoll == null &&
        widget.onRoll != null) {
      // Rollable again with no roll applied: the request was dropped or timed
      // out. Stop shaking and go back to the face we had.
      _tapPending = false;
      if (_waiting) {
        _stopWaiting();
        _rolling = false;
        setState(() => _face = widget.value);
      }
    }
    // Reflect an external value change while at rest (e.g. a rematch resets
    // [value] to 0, or a resumed game supplies a saved roll). Mid-roll the
    // animation owns the face and settles itself, so leave it alone then.
    if (!_rolling && widget.value != oldWidget.value) {
      setState(() => _face = widget.value);
    }
    if (widget.rollStyle != oldWidget.rollStyle && !_rolling) {
      _controller.duration = _rollDuration;
    }
    // The burst belongs to a settled 6 only: drop it when the face moves on.
    if (_face != 6 && _six.value != 0) _six.value = 0;
    if (oldWidget.countdown != widget.countdown) {
      oldWidget.countdown?.value = null;
    }
  }

  @override
  void dispose() {
    _shake.dispose();
    _six.dispose();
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
      if (!_autoRollController.isAnimating &&
          !_autoRollController.isCompleted) {
        _autoRollController.forward();
      }
      if (!_idle.isAnimating) _idle.repeat(reverse: true);
      _reportCountdown();
    } else {
      if (_autoRollController.isAnimating) _autoRollController.stop();
      if (_autoRollController.value != 0) _autoRollController.value = 0;
      if (widget.countdown?.value != null) widget.countdown!.value = null;
      if (_idle.isAnimating) {
        _idle.stop();
        _idle.value = 0;
      }
    }
  }

  void _onTick() {
    // A toss shows the real result from the moment it lands.
    if (widget.rollStyle == DiceRollStyle.toss &&
        _controller.value >= _airborne) {
      if (_face != widget.value) setState(() => _face = widget.value);
      return;
    }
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
    if (_tapPending) {
      // Online: the result comes back through the room; shake until it does.
      _startWaiting();
      widget.onRoll!.call();
      return;
    }
    // Hotseat: [value] updates synchronously and we reveal it when the
    // animation completes.
    widget.onRoll!.call();
    _spin();
  }

  void _spin() {
    _rolling = true;
    _lastSwap = -1;
    _six.value = 0;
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
    final borderColor = accent == null
        ? Colors.black26
        : Color.lerp(accent, Colors.black, 0.2)!;
    final ringColor = accent ?? Colors.black54;
    final dieSize = widget.size;
    // The ring sits around the die with a little breathing room, so the round
    // "empty" track is clearly visible. Without a ring the box is just a
    // comfortable tap target round the die.
    final ringSize = dieSize + (widget.showTimerRing ? 18 : 14);
    final die = AnimatedBuilder(
      // Rebuilds on the roll, the idle breathing pulse and the 6 burst.
      animation: Listenable.merge([_controller, _idle, _six, _shake]),
      builder: (context, child) {
        if (_waiting) {
          // Shaken in the hand: a quick side-to-side tilt with a small hop.
          final s = Curves.easeInOut.transform(_shake.value) * 2 - 1; // -1..1
          return Transform.translate(
            offset: Offset(s * dieSize * 0.06, -dieSize * 0.05 * (1 - s * s)),
            child: Transform.rotate(
              angle: s * 0.3,
              child: Transform.scale(scale: 1.06, child: child),
            ),
          );
        }
        final t = _controller.value;
        // Gentle breathing while armed and idle (adds life; disabled mid-roll).
        final idleScale =
            _armed ? 1 + 0.05 * Curves.easeInOut.transform(_idle.value) : 1.0;
        // The 6 burst gives the die a quick pop: 1 → 1.22 → 1.
        final sixScale = 1 + 0.22 * math.sin(math.pi * _six.value);
        if (widget.rollStyle == DiceRollStyle.toss) {
          final lift = _tossLift(t) * dieSize;
          // One full turn in the air, upright for the landing bounces.
          final angle = t < _airborne ? t / _airborne * 2 * math.pi : 0.0;
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              // Floor shadow: shrinks and fades while the die is up.
              if (t > 0 && t < 1)
                Transform.translate(
                  offset: Offset(0, dieSize * 0.5),
                  child: Opacity(
                    opacity: (1 - lift / (dieSize * 1.6)).clamp(0.0, 1.0),
                    child: Container(
                      width: dieSize * 0.85 * (1 - lift / (dieSize * 3)),
                      height: dieSize * 0.2,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(dieSize),
                        gradient: const RadialGradient(
                          colors: [Color(0x55000000), Color(0x00000000)],
                        ),
                      ),
                    ),
                  ),
                ),
              Transform.translate(
                offset: Offset(0, -lift),
                child: Transform.rotate(
                  angle: angle,
                  child: Transform.scale(
                      scale: idleScale * sixScale, child: child),
                ),
              ),
            ],
          );
        }
        // Wobble that peaks mid-roll and returns upright at rest.
        final rollScale = 1 + 0.18 * math.sin(math.pi * t);
        final angle = 0.5 * math.pi * math.sin(math.pi * t);
        return Transform.rotate(
          angle: angle,
          child: Transform.scale(
              scale: rollScale * idleScale * sixScale, child: child),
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
            BoxShadow(
                color: Colors.black26, blurRadius: 5, offset: Offset(0, 2)),
          ],
        ),
        // Pips (blank when [_face] is 0 — a "roll me" state).
        child: _DiceFace(value: _face, pipColor: pipColor),
      ),
    );
    final tap = GestureDetector(
      key: const ValueKey('dice-tap'),
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? _handleRoll : null,
      child: SizedBox(
        width: ringSize,
        height: ringSize,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            // Gold burst behind a die that just settled on a 6.
            if (widget.celebrateSix && _face == 6 && !_rolling)
              Positioned.fill(
                child: AnimatedBuilder(
                  key: const ValueKey('dice-six-burst'),
                  animation: _six,
                  builder: (context, _) => CustomPaint(
                    painter: _SixBurstPainter(
                      progress: Curves.easeOutBack.transform(_six.value),
                      dieSize: dieSize,
                    ),
                  ),
                ),
              ),
            // Circular countdown: a visible round track with a coloured arc
            // that depletes as the inactivity timer runs down. Only while
            // armed; disarming hides it.
            if (_armed && widget.showTimerRing)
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
    );
    if (!widget.showHint) return tap;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        tap,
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

/// Height of a toss at time [t] (0..1), in die sizes: an arc up and down
/// while airborne, then two shrinking bounces.
double _tossLift(double t) {
  const air = _DiceWidgetState._airborne;
  if (t <= 0 || t >= 1) return 0;
  if (t < air) {
    final u = t / air;
    return 1.1 * 4 * u * (1 - u);
  }
  final u = (t - air) / (1 - air);
  return 0.2 * (1 - u) * math.sin(math.pi * u * 2).abs();
}

/// The gold "rolled a 6" burst: a ring with eight short rays round the die.
/// [progress] 0..1 grows it in (it may overshoot slightly with the curve).
class _SixBurstPainter extends CustomPainter {
  final double progress;
  final double dieSize;

  _SixBurstPainter({required this.progress, required this.dieSize});

  static const Color _gold = Color(0xFFF2B705);

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final c = size.center(Offset.zero);
    final r = dieSize * (0.5 + 0.13 * progress);
    final alpha = progress.clamp(0.0, 1.0);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = dieSize * 0.065
      ..color = _gold.withValues(alpha: alpha);
    canvas.drawCircle(c, r, ring);
    final ray = Paint()
      ..strokeWidth = dieSize * 0.065
      ..strokeCap = StrokeCap.round
      ..color = _gold.withValues(alpha: alpha);
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4 + math.pi / 8;
      final dir = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c + dir * (r + dieSize * 0.08),
          c + dir * (r + dieSize * 0.08 + dieSize * 0.16 * progress), ray);
    }
  }

  @override
  bool shouldRepaint(covariant _SixBurstPainter old) =>
      old.progress != progress || old.dieSize != dieSize;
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

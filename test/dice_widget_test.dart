import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/cosmetics/dice_styles.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/dice_widget.dart';

/// Pumps a [DiceWidget] whose [value] is updated by [onRoll], mimicking how a
/// game screen rebuilds the widget after the roll mutates game state.
///
/// [autoRollAfter] arms the widget's inactivity auto-roll. [maxRolls] caps how
/// many times the die stays rollable: once reached, `onRoll` goes null (the die
/// disarms), which both models a turn ending and stops an auto-roll timer from
/// being left pending at the end of a test.
Widget _harness({
  required int Function() nextValue,
  VoidCallback? onRollExtra,
  Duration? autoRollAfter,
  int? maxRolls,
}) {
  return MaterialApp(
    home: Scaffold(
      body: _Holder(
        nextValue: nextValue,
        onRollExtra: onRollExtra,
        autoRollAfter: autoRollAfter,
        maxRolls: maxRolls,
      ),
    ),
  );
}

class _Holder extends StatefulWidget {
  final int Function() nextValue;
  final VoidCallback? onRollExtra;
  final Duration? autoRollAfter;
  final int? maxRolls;
  const _Holder({
    required this.nextValue,
    this.onRollExtra,
    this.autoRollAfter,
    this.maxRolls,
  });

  @override
  State<_Holder> createState() => _HolderState();
}

class _HolderState extends State<_Holder> {
  int value = 0;
  int rolls = 0;

  @override
  Widget build(BuildContext context) {
    final done = widget.maxRolls != null && rolls >= widget.maxRolls!;
    return DiceWidget(
      value: value,
      autoRollAfter: widget.autoRollAfter,
      onRoll: done
          ? null
          : () {
              setState(() {
                value = widget.nextValue();
                rolls++;
              });
              widget.onRollExtra?.call();
            },
    );
  }
}

/// An online die: a tap only sends a request (the die goes inert, like
/// `MatchSync` while it waits for the host); [deliver] is the room's answer,
/// which sets the value and bumps the roll signal together.
class _OnlineHolder extends StatefulWidget {
  final ValueChanged<int> onSettled;
  const _OnlineHolder({super.key, required this.onSettled});

  @override
  State<_OnlineHolder> createState() => _OnlineHolderState();
}

class _OnlineHolderState extends State<_OnlineHolder> {
  int value = 0;
  int signal = 0;
  int requests = 0;
  bool waiting = false;

  void deliver(int face) => setState(() {
        value = face;
        signal++;
        waiting = false;
      });

  void timeOut() => setState(() => waiting = false);

  @override
  Widget build(BuildContext context) {
    return DiceWidget(
      value: value,
      rollSignal: signal,
      rollStyle: DiceRollStyle.toss,
      onSettled: widget.onSettled,
      onRoll: waiting
          ? null
          : () => setState(() {
                requests++;
                waiting = true;
              }),
    );
  }
}

void main() {
  // The die face is painted; its painter's face is the value currently shown
  // (0 = blank), which is also its pip count.
  int pipCount() => (find
          .byKey(const ValueKey('dice-face'))
          .evaluate()
          .map((e) => (e.widget as CustomPaint).painter! as DicePainter)
          .single)
      .face;
  final dice = find.byKey(const ValueKey('dice-tap'));

  testWidgets('tapping the die rolls, is inert mid-animation, then settles',
      (tester) async {
    var rolls = 0;
    await tester.pumpWidget(_harness(nextValue: () {
      rolls++;
      return 4;
    }));

    // There is no separate roll button anymore.
    expect(find.byType(ElevatedButton), findsNothing);
    // At rest before the first roll ([value] 0): a blank face (no pips) — a
    // clear "not rolled yet" state.
    expect(pipCount(), 0);

    await tester.tap(dice);
    await tester.pump(); // start animation
    expect(rolls, 1);

    // The die is inert while the animation runs: a second tap does nothing.
    await tester.tap(dice);
    await tester.pump();
    expect(rolls, 1);

    // Let the animation finish; it settles on the rolled value's pip count.
    await tester.pumpAndSettle();
    expect(pipCount(), 4);

    // Rollable again once settled.
    await tester.tap(dice);
    await tester.pump();
    expect(rolls, 2);
    await tester.pumpAndSettle();
  });

  testWidgets('rolling the same value twice animates each time', (tester) async {
    var rolls = 0;
    await tester.pumpWidget(_harness(nextValue: () {
      rolls++;
      return 6; // always the same result
    }));

    await tester.tap(dice);
    await tester.pumpAndSettle();
    expect(rolls, 1);
    expect(pipCount(), 6);

    // Second roll of the identical value still triggers the animation cycle.
    await tester.tap(dice);
    await tester.pump();
    expect(rolls, 2);
    // Inert mid-animation: another tap is ignored (rolls stays at 2).
    await tester.tap(dice);
    await tester.pump();
    expect(rolls, 2);
    await tester.pumpAndSettle();
    expect(pipCount(), 6);
  });

  testWidgets('auto-rolls after the delay when left untouched', (tester) async {
    var rolls = 0;
    await tester.pumpWidget(_harness(
      nextValue: () {
        rolls++;
        return 4;
      },
      autoRollAfter: const Duration(seconds: 5),
      maxRolls: 1, // disarm after the auto-roll so no timer is left pending
    ));

    // Before the window elapses, the die sits untouched.
    await tester.pump(const Duration(seconds: 4));
    expect(rolls, 0);

    // Crossing the threshold rolls the die by itself.
    await tester.pump(const Duration(seconds: 2));
    expect(rolls, 1);
    await tester.pumpAndSettle();
    expect(pipCount(), 4); // settled on the rolled value
  });

  testWidgets('a tap cancels the pending auto-roll (no double roll)',
      (tester) async {
    var rolls = 0;
    await tester.pumpWidget(_harness(
      nextValue: () {
        rolls++;
        return 4;
      },
      autoRollAfter: const Duration(seconds: 5),
      maxRolls: 1,
    ));

    // Tap before the auto-roll window elapses.
    await tester.tap(dice);
    await tester.pumpAndSettle();
    expect(rolls, 1);

    // Well past the auto-roll window: the tap consumed the turn, so the timer
    // was cancelled — no phantom second roll.
    await tester.pump(const Duration(seconds: 10));
    expect(rolls, 1);
  });

  testWidgets('shows the countdown ring only while armed', (tester) async {
    final ring = find.byKey(const ValueKey('dice-timer-ring'));

    // Armed: auto-roll on and a roll is legal → the countdown ring is present.
    await tester.pumpWidget(_harness(
      nextValue: () => 4,
      autoRollAfter: const Duration(seconds: 5),
      maxRolls: 1,
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(ring, findsOneWidget);

    // Tapping disarms the die (maxRolls reached → onRoll null): ring gone.
    await tester.tap(dice);
    await tester.pumpAndSettle();
    expect(ring, findsNothing);
  });

  testWidgets('no countdown ring when auto-roll is off', (tester) async {
    await tester.pumpWidget(_harness(nextValue: () => 4)); // no autoRollAfter
    expect(find.byKey(const ValueKey('dice-timer-ring')), findsNothing);
  });

  testWidgets('no auto-roll when a move is pending (null onRoll)',
      (tester) async {
    // A disabled die must never auto-roll, and must not throw / leave a timer.
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: DiceWidget(
          value: 3,
          onRoll: null,
          autoRollAfter: Duration(seconds: 5),
        ),
      ),
    ));
    await tester.pump(const Duration(seconds: 10));
    expect(pipCount(), 3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('disabled dice (null onRoll) cannot be rolled', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: DiceWidget(value: 3, onRoll: null)),
    ));
    expect(pipCount(), 3);
    // Tapping an inert die does nothing and does not throw.
    await tester.tap(dice);
    await tester.pump();
    expect(pipCount(), 3);
    expect(tester.takeException(), isNull);
  });

  // R1 device pass: online, the tapped die tossed straight away, landed before
  // the room sent the number back and showed a blank face until it did.
  group('online (rollSignal)', () {
    final host = GlobalKey<_OnlineHolderState>();
    Future<void> pumpOnline(WidgetTester tester, List<int> settled) =>
        tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: _OnlineHolder(key: host, onSettled: settled.add),
          ),
        ));

    testWidgets('a tap waits, still, for the result, then tosses onto it',
        (tester) async {
      final settled = <int>[];
      await pumpOnline(tester, settled);
      expect(pipCount(), 0);

      await tester.tap(dice);
      await tester.pump();
      expect(host.currentState!.requests, 1);
      // A slow round trip: no toss lands early, and nothing animates (the
      // card's edge timer already says whose turn it is).
      await tester.pump(const Duration(milliseconds: 1500));
      expect(tester.hasRunningAnimations, isFalse);
      expect(settled, isEmpty);

      host.currentState!.deliver(5);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 790));
      expect(settled, isEmpty, reason: 'the toss plays after the result');
      await tester.pumpAndSettle();
      expect(pipCount(), 5);
      expect(settled, [5]);
    });

    testWidgets('a request that times out frees the die', (tester) async {
      final settled = <int>[];
      await pumpOnline(tester, settled);
      await tester.tap(dice);
      await tester.pump(const Duration(milliseconds: 300));
      host.currentState!.timeOut();
      await tester.pumpAndSettle();
      expect(pipCount(), 0);
      expect(settled, isEmpty);
      // And it can be tapped again.
      await tester.tap(dice);
      await tester.pump();
      expect(host.currentState!.requests, 2);
      host.currentState!.deliver(2);
      await tester.pumpAndSettle();
      expect(settled, [2]);
    });

    testWidgets("another player's roll tosses once and lands on it",
        (tester) async {
      final settled = <int>[];
      await pumpOnline(tester, settled);
      host.currentState!.deliver(3);
      await tester.pumpAndSettle();
      expect(pipCount(), 3);
      expect(settled, [3]);
    });
  });

  // R2 device pass: the hint was a fixed black54 and vanished in dark mode.
  testWidgets('"Tap to roll" uses the theme ink, readable in dark mode',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(body: DiceWidget(value: 1, onRoll: () {})),
    ));
    final hint = tester.widget<Text>(find.text('Tap to roll'));
    expect(hint.style?.color, AppPalette.dark.inkSoft);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/dice.dart';
import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/dice_widget.dart';
import 'package:ludo_snake_ladder/widgets/game_dock.dart';

// F12 — Ludo screen redesign: corner player cards hold one shared die, the
// card edge is the idle timer, a toss-and-bounce roll with a gold burst on a
// 6, and a 10 s human auto-roll.

int _seedForFirstRoll(int face) {
  for (var s = 0; s < 100000; s++) {
    if (Dice(seed: s).roll() == face) return s;
  }
  throw StateError('no seed rolls a $face first');
}

const _humans = [
  Player(id: 'a', name: 'Asha', color: Colors.red),
  Player(id: 'b', name: 'Ben', color: Colors.green),
];

final _redCard = find.byKey(const ValueKey('ludo-card-red'));
final _yellowCard = find.byKey(const ValueKey('ludo-card-yellow'));
final _die = find.byType(DiceWidget);
final _status = find.byKey(const ValueKey('ludo-card-status'));

String _statusText(WidgetTester tester) =>
    tester.widget<Text>(_status).data ?? '';

Future<LudoGame> _open(WidgetTester tester,
    {List<Player> players = _humans, int? firstRoll}) async {
  final game = LudoGame(players,
      dice: firstRoll == null ? null : Dice(seed: _seedForFirstRoll(firstRoll)));
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    home: LudoScreen(players: players, existingGame: game),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  return game;
}

/// Tap the die and let the ~800 ms toss land (the first frame starts its
/// clock).
Future<void> _rollAndLand(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('dice-tap')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 850));
}

void main() {
  group('compact toss die', () {
    testWidgets('no ring or hint; the countdown goes to the notifier',
        (tester) async {
      final countdown = ValueNotifier<double?>(null);
      var value = 0;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => DiceWidget(
              value: value,
              onRoll: value == 0 ? () => setState(() => value = 4) : null,
              autoRollAfter: const Duration(seconds: 10),
              rollStyle: DiceRollStyle.toss,
              showTimerRing: false,
              showHint: false,
              countdown: countdown,
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(seconds: 2));

      expect(find.byKey(const ValueKey('dice-timer-ring')), findsNothing);
      expect(find.text('Tap to roll'), findsNothing);
      expect(countdown.value, closeTo(0.8, 0.02));

      // Rolling disarms it: the notifier says "no timer".
      await tester.tap(find.byKey(const ValueKey('dice-tap')));
      await tester.pump();
      expect(countdown.value, isNull);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('the toss takes ~800 ms, then reports the face and bursts on 6',
        (tester) async {
      final settled = <int>[];
      var value = 0;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => DiceWidget(
              value: value,
              onRoll: value == 0 ? () => setState(() => value = 6) : null,
              rollStyle: DiceRollStyle.toss,
              celebrateSix: true,
              onSettled: settled.add,
            ),
          ),
        ),
      ));
      await tester.tap(find.byKey(const ValueKey('dice-tap')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 650));
      expect(settled, isEmpty, reason: 'still bouncing at 650 ms');
      expect(find.byKey(const ValueKey('dice-six-burst')), findsNothing);

      await tester.pump(const Duration(milliseconds: 200));
      expect(settled, [6]);
      expect(find.byKey(const ValueKey('dice-six-burst')), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('Ludo screen', () {
    testWidgets('corner cards replace the dock; empty seats get no card',
        (tester) async {
      await _open(tester);

      expect(find.byType(GameDock), findsNothing);
      expect(find.text('Tap to roll'), findsNothing);
      expect(_redCard, findsOneWidget);
      expect(_yellowCard, findsOneWidget);
      // 2 players sit on opposite corners (F18): no green, no blue.
      expect(find.byKey(const ValueKey('ludo-card-blue')), findsNothing);
      expect(find.byKey(const ValueKey('ludo-card-green')), findsNothing);
      // Names live on the cards now.
      expect(find.text('Asha'), findsOneWidget);
      expect(find.text('Ben'), findsOneWidget);

      // The die and the status line sit on the active (red) card.
      expect(find.descendant(of: _redCard, matching: _die), findsOneWidget);
      expect(_statusText(tester), 'Your roll');
    });

    testWidgets('the one die moves to the next card and keeps its state',
        (tester) async {
      // A 3 with every token in the yard: no move, the turn passes.
      final game = await _open(tester, firstRoll: 3);
      final before = tester.state(_die);

      await _rollAndLand(tester);
      // No "Rolled 3": the card shows its home dots while the die has it.
      expect(_status, findsNothing);
      await tester.pump(const Duration(milliseconds: 200)); // reveal ends
      expect(_statusText(tester), 'No move');

      await tester.pump(const Duration(milliseconds: 1400)); // linger ends
      expect(game.currentPlayer.id, 'b');
      expect(_die, findsOneWidget);
      expect(find.descendant(of: _yellowCard, matching: _die), findsOneWidget);
      expect(find.descendant(of: _redCard, matching: _die), findsNothing);
      expect(identical(tester.state(_die), before), isTrue,
          reason: 'GlobalKey reparents the same die state');
      expect(_statusText(tester), 'Your roll');
    });

    testWidgets('a human gets 10 s before the die rolls itself',
        (tester) async {
      final game = await _open(tester, firstRoll: 3);

      await tester.pump(const Duration(seconds: 7));
      expect(game.lastRoll, 0, reason: 'the old 5 s timeout is gone');

      await tester.pump(const Duration(seconds: 3));
      expect(game.lastRoll, 3);
      await tester.pump(const Duration(seconds: 3)); // let the turn finish
    });

    testWidgets('a 6 shows "Again!" once it lands, with no rolling text',
        (tester) async {
      await _open(tester, firstRoll: 6);
      await tester.tap(find.byKey(const ValueKey('dice-tap')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(_status, findsNothing, reason: 'no "Rolling…" flicker');
      expect(find.text('Again!'), findsNothing);

      await tester.pump(const Duration(milliseconds: 450));
      // Landed: the burst + "Again!" mark the 6; no status text repeats it.
      expect(_status, findsNothing);
      expect(find.text('Again!'), findsOneWidget);

      // Reveal over: four yard tokens to pick from.
      await tester.pump(const Duration(milliseconds: 200));
      expect(_statusText(tester), 'Pick a token');
      expect(find.text('Again!'), findsOneWidget);
    });

    testWidgets('a bot\'s card says it is thinking', (tester) async {
      await _open(tester, firstRoll: 3, players: const [
        Player(id: 'a', name: 'Bot 1', color: Colors.red, isBot: true),
        Player(id: 'b', name: 'Ben', color: Colors.green),
      ]);
      expect(_statusText(tester), 'Thinking…');
      // The bot rolls after its 0.9 s beat, then the no-move turn passes.
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 3));
      expect(_statusText(tester), 'Your roll');
    });
  });
}

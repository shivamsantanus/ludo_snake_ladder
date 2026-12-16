import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_models.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_strategy.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_game.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_screen.dart';
import 'package:ludo_snake_ladder/screens/home_screen.dart' show GameType;
import 'package:ludo_snake_ladder/screens/player_setup_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/dice_widget.dart';

// F4 — bot difficulty (easy / normal / hard) and bot turns that ignore taps.
// How strong each level is over whole matches: tool/sim/bot_levels_test.dart.

/// A red token [steps] along sits on shared cell `steps - 1`.
LudoToken _red(int id, int steps) =>
    LudoToken(color: LudoColor.red, id: id, steps: steps);

/// An opponent token of [color] sitting on shared cell [cell].
LudoToken _on(LudoColor color, int cell) {
  for (var steps = 1; steps < sharedPathLength; steps++) {
    final t = LudoToken(color: color, id: 0, steps: steps);
    if (t.sharedIndex == cell) return t;
  }
  throw ArgumentError('$color never occupies cell $cell');
}

void main() {
  group('Player.botLevel', () {
    test('round-trips, and an older save is a normal bot', () {
      const p = Player(
          id: 'p1',
          name: 'Bot 2',
          color: Colors.green,
          isBot: true,
          botLevel: BotLevel.hard);
      expect(Player.fromJson(p.toJson()).botLevel, BotLevel.hard);

      final old = p.toJson()..remove('botLevel');
      expect(Player.fromJson(old).botLevel, BotLevel.normal);
      expect(Player.fromJson({...old, 'botLevel': 'godlike'}).botLevel,
          BotLevel.normal);
    });

    test('copyWith keeps or changes it', () {
      const p = Player(id: 'a', name: 'A', color: Colors.red, isBot: true);
      expect(p.botLevel, BotLevel.normal);
      expect(p.copyWith(botLevel: BotLevel.easy).botLevel, BotLevel.easy);
      expect(p.copyWith(botLevel: BotLevel.easy).copyWith(name: 'B').botLevel,
          BotLevel.easy);
    });
  });

  group('easy', () {
    test('sometimes passes up a capture; normal and hard never do', () {
      // Roll 2: the token on cell 4 takes the green token on cell 6.
      final capturer = _red(0, 5);
      final other = _red(1, 20);
      final victim = _on(LudoColor.green, 6);
      LudoToken pick(BotLevel level, int seed) => chooseLudoToken(
            movable: [capturer, other],
            roll: 2,
            opponentTokens: [victim],
            level: level,
            random: math.Random(seed),
          );

      var missed = 0;
      for (var seed = 0; seed < 200; seed++) {
        if (!identical(pick(BotLevel.easy, seed), capturer)) missed++;
        expect(pick(BotLevel.normal, seed), same(capturer));
        expect(pick(BotLevel.hard, seed), same(capturer));
      }
      // A random token 75% of the time, between two: about 3 in 8 missed.
      expect(missed, inInclusiveRange(50, 100));
    });
  });

  group('hard', () {
    test('will not land in reach of an opponent when it need not', () {
      // Roll 3. The leader (cell 29 → 32) would stop 2 ahead of green on
      // cell 30; the other token (cell 9 → 12) has nobody behind it.
      final leader = _red(0, 30);
      final back = _red(1, 10);
      final green = _on(LudoColor.green, 30);
      LudoToken pick(BotLevel level) => chooseLudoToken(
            movable: [leader, back],
            roll: 3,
            opponentTokens: [green],
            level: level,
          );
      expect(pick(BotLevel.normal), same(leader),
          reason: 'the ladder just advances the furthest token');
      expect(pick(BotLevel.hard), same(back));
    });

    test('runs a token out of an opponent\'s reach', () {
      // Roll 2. Green on cell 24 is 5 behind the token on cell 29; two
      // more cells put it out of reach. The leader (cell 40) is not chased.
      final chased = _red(0, 30);
      final leader = _red(1, 41);
      final green = _on(LudoColor.green, 24);
      LudoToken pick(BotLevel level) => chooseLudoToken(
            movable: [chased, leader],
            roll: 2,
            opponentTokens: [green],
            level: level,
          );
      expect(pick(BotLevel.normal), same(leader));
      expect(pick(BotLevel.hard), same(chased));
    });

    test('closes in behind an opponent it can then take', () {
      // Roll 2, nobody in danger. One token (cell 15 → 17) ends 3 behind
      // green on cell 20; the leader (cell 40 → 42) just walks on.
      final hunter = _red(0, 16);
      final leader = _red(1, 41);
      final green = _on(LudoColor.green, 20);
      final choice = chooseLudoToken(
        movable: [leader, hunter],
        roll: 2,
        opponentTokens: [green],
        level: BotLevel.hard,
      );
      expect(choice, same(hunter));
    });
  });

  test('the game plays a bot at its own level, an idle human at normal', () {
    // Seats: a = red, b = yellow. Same position as "will not land in reach".
    LudoGame game(Player a) {
      final g = LudoGame(
          [a, const Player(id: 'b', name: 'Ben', color: Colors.green)]);
      g.tokens['a']![0].steps = 30;
      g.tokens['a']![1].steps = 10;
      g.tokens['b']![0].steps = _on(LudoColor.yellow, 30).steps;
      g.lastRoll = 3;
      g.movableTokens = [g.tokens['a']![0], g.tokens['a']![1]];
      return g;
    }

    const bot = Player(id: 'a', name: 'Bot', color: Colors.red, isBot: true);
    expect(game(bot).autoPickToken().id, 0);
    expect(game(bot.copyWith(botLevel: BotLevel.hard)).autoPickToken().id, 1);
    // A human who lets the pick time out gets the normal move, whatever
    // level is left on the seat.
    expect(
        game(bot.copyWith(isBot: false, botLevel: BotLevel.hard))
            .autoPickToken()
            .id,
        0);
  });

  group('bot turns ignore taps', () {
    testWidgets('the die: a tap does nothing, the auto-roll still rolls',
        (tester) async {
      var value = 0;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => DiceWidget(
              value: value,
              onRoll: value == 0 ? () => setState(() => value = 4) : null,
              autoRollAfter: const Duration(milliseconds: 900),
              tapEnabled: false,
            ),
          ),
        ),
      ));
      await tester.tap(find.byKey(const ValueKey('dice-tap')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(value, 0);

      await tester.pump(const Duration(milliseconds: 700));
      expect(value, 4);
      await tester.pump(const Duration(seconds: 1));
    });

    const players = [
      Player(id: 'a', name: 'Bot 1', color: Colors.red, isBot: true),
      Player(id: 'b', name: 'Ben', color: Colors.green),
    ];

    testWidgets('Ludo: nobody can roll for the bot', (tester) async {
      final game = LudoGame(players);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: LudoScreen(players: players, existingGame: game),
      ));
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byKey(const ValueKey('dice-tap')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(game.lastRoll, 0, reason: 'the tap was ignored');
      expect(tester.widget<DiceWidget>(find.byType(DiceWidget)).tapEnabled,
          isFalse);

      // Its own 0.9 s beat still rolls.
      await tester.pump(const Duration(milliseconds: 600));
      expect(game.lastRoll, isNot(0));
      // Let the turn play out, to a human's turn: the die takes taps again.
      for (var i = 0; i < 40 && game.currentPlayer.isBot; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(game.currentPlayer.id, 'b');
      await tester.pump(const Duration(seconds: 1));
      expect(tester.widget<DiceWidget>(find.byType(DiceWidget)).tapEnabled,
          isTrue);
    });

    testWidgets('Snakes & Ladders: nobody can roll for the bot',
        (tester) async {
      final game = SnakeLadderGame(players);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: SnakeLadderScreen(players: players, existingGame: game),
      ));
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byKey(const ValueKey('dice-tap')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(game.lastRoll, 0, reason: 'the tap was ignored');

      await tester.pump(const Duration(milliseconds: 600));
      expect(game.lastRoll, isNot(0));
      await tester.pump(const Duration(seconds: 5));
    });
  });

  group('setup: one level for all bots', () {
    Future<void> open(WidgetTester tester, GameType type) async {
      // Tall enough that the list builds every card and the switch.
      tester.view.physicalSize = const Size(420, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: PlayerSetupScreen(gameType: type),
      ));
    }

    /// Makes seat 2 a bot (the robot half of its Human/Bot toggle).
    Future<void> makeSecondSeatBot(WidgetTester tester) async {
      final robots = find.byIcon(Icons.smart_toy_rounded);
      await tester.ensureVisible(robots.at(1));
      await tester.tap(robots.at(1));
      await tester.pump(const Duration(milliseconds: 200));
    }

    final hard = find.byKey(const ValueKey('bot-level-hard'));

    testWidgets('Ludo: the switch shows once a seat is a bot, and sets them',
        (tester) async {
      await open(tester, GameType.ludo);
      expect(find.text('Bot level'), findsNothing, reason: 'all human');

      await makeSecondSeatBot(tester);
      expect(find.text('Bot level'), findsOneWidget);

      await tester.ensureVisible(hard);
      await tester.tap(hard);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Start Ludo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final players =
          tester.widget<LudoScreen>(find.byType(LudoScreen)).players;
      expect(players[0].isBot, isFalse);
      expect(players[1].isBot, isTrue);
      expect(players[1].botLevel, BotLevel.hard);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('Ludo: a bot seat that is not in play does not show it',
        (tester) async {
      await open(tester, GameType.ludo);
      await tester.tap(find.text('3'));
      await tester.pump(const Duration(milliseconds: 200));
      final robots = find.byIcon(Icons.smart_toy_rounded);
      await tester.ensureVisible(robots.at(2));
      await tester.tap(robots.at(2)); // seat 3
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Bot level'), findsOneWidget);

      // The count switch's "2" (the seat avatars carry numbers too).
      await tester.tap(find.text('2').first);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Bot level'), findsNothing);
    });

    testWidgets('Snakes & Ladders has no level: a bot only rolls',
        (tester) async {
      await open(tester, GameType.snakeAndLadder);
      await makeSecondSeatBot(tester);
      expect(find.text('Bot level'), findsNothing);
    });
  });
}

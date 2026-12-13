import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_board.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_medal.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_models.dart';

void main() {
  const players = [
    Player(id: 'a', name: 'A', color: Colors.red),
    Player(id: 'b', name: 'B', color: Colors.green),
  ];

  testWidgets('LudoBoard renders with tokens across every state', (tester) async {
    final game = LudoGame(players);

    // Force one token per state: yard, shared path, home stretch, home.
    final tokens = game.tokens['a']!;
    tokens[0].steps = 0; // yard
    tokens[1].steps = 5; // shared path
    tokens[2].steps = sharedPathLength + 2; // home stretch
    tokens[3].steps = totalStepsToFinish; // home

    LudoToken? tapped;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: LudoBoard(game: game, onTokenTap: (t) => tapped = t),
      ),
    ));

    expect(tester.takeException(), isNull);
    // 2 players x 4 tokens = 8 pieces on the board.
    expect(find.byType(GestureDetector), findsNWidgets(8));
    expect(tapped, isNull);
  });

  testWidgets('tapping a movable token invokes the callback', (tester) async {
    final game = LudoGame(players)
      ..lastRoll = 6
      ..movableTokens = [];
    // Make token 0 movable by hand (roll of 6 lets a yard token out).
    game.movableTokens = [game.tokens['a']![0]];

    LudoToken? tapped;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: LudoBoard(game: game, onTokenTap: (t) => tapped = t),
      ),
    ));

    // Tokens are unnumbered (a star, not a digit), so target the movable piece
    // by its stable board key: player 'a' is seat 0 → LudoColor.red, token 0.
    await tester.tap(find.byKey(const ValueKey('red-0')));
    expect(tapped, isNotNull);
    expect(tapped!.id, 0);
  });

  testWidgets('different colours on a safe cell fan out (each stays visible)',
      (tester) async {
    final game = LudoGame(players); // seat 0 = red, seat 1 = yellow

    // Land red-0 and yellow-0 on the SAME safe shared cell (index 8):
    //   red   start 0  → steps 9  → (0+9-1)%52 = 8
    //   yellow start 26 → steps 35 → (26+35-1)%52 = 8
    assert(safeCells.contains(8));
    game.tokens['a']![0].steps = 9;
    game.tokens['b']![0].steps = 35;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: LudoBoard(game: game, onTokenTap: (_) {})),
    ));

    // Fanned → the two pieces sit at different positions so both are visible.
    final red = tester.getCenter(find.byKey(const ValueKey('red-0')));
    final yellow = tester.getCenter(find.byKey(const ValueKey('yellow-0')));
    expect(red, isNot(yellow));
  });

  Future<LudoGame> pumpBoard(WidgetTester tester, LudoGame game,
      {void Function(LudoToken)? onTap}) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox.square(
            dimension: 450, // 30 px cells
            child: LudoBoard(game: game, onTokenTap: onTap ?? (_) {}),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(seconds: 1));
    return game;
  }

  Offset at(WidgetTester tester, String key) =>
      tester.getCenter(find.byKey(ValueKey(key)));

  testWidgets('same colour on one cell fans out side by side (F16)',
      (tester) async {
    final game = LudoGame(players);
    // Two RED tokens on a plain cell (shared index 4).
    game.tokens['a']![0].steps = 5;
    game.tokens['a']![1].steps = 5;
    await pumpBoard(tester, game);

    final a = at(tester, 'red-0');
    final b = at(tester, 'red-1');
    expect(a.dy, closeTo(b.dy, 0.01), reason: 'side by side');
    expect((a.dx - b.dx).abs(), closeTo(0.46 * 30, 0.5));
    // Both inside the one cell (30 px).
    expect((a.dx - b.dx).abs() + 0.46 * 30, lessThanOrEqualTo(30));
  });

  testWidgets('3 tokens make a triangle, 4 a square', (tester) async {
    final game = LudoGame(players);
    for (var i = 0; i < 3; i++) {
      game.tokens['a']![i].steps = 5; // red ×3 on shared index 4
    }
    // 4 on a star: 1 red + 3 yellow on shared index 8.
    game.tokens['a']![3].steps = 9;
    game.tokens['b']![0].steps = 35;
    game.tokens['b']![1].steps = 35;
    game.tokens['b']![2].steps = 35;
    await pumpBoard(tester, game);

    final tri = [for (var i = 0; i < 3; i++) at(tester, 'red-$i')];
    expect(tri.toSet().length, 3);
    // One on top, two below on a level.
    expect(tri[1].dy, closeTo(tri[2].dy, 0.01));
    expect(tri[0].dy, lessThan(tri[1].dy));

    final sq = [
      at(tester, 'red-3'),
      for (var i = 0; i < 3; i++) at(tester, 'yellow-$i'),
    ];
    expect(sq.map((o) => o.dx.round()).toSet().length, 2);
    expect(sq.map((o) => o.dy.round()).toSet().length, 2);
  });

  testWidgets('each fanned movable token takes its own tap', (tester) async {
    final game = LudoGame(players);
    final red = game.tokens['a']!;
    red[0].steps = 5;
    red[1].steps = 5;
    game.movableTokens = [red[0], red[1]];
    final tapped = <int>[];
    await pumpBoard(tester, game, onTap: (t) => tapped.add(t.id));

    await tester.tapAt(at(tester, 'red-0'));
    await tester.tapAt(at(tester, 'red-1'));
    expect(tapped, [0, 1]);
  });

  testWidgets('home tokens sit on an arc in their own triangle (F16)',
      (tester) async {
    final game = LudoGame(players);
    for (final t in game.tokens['a']!) {
      t.steps = totalStepsToFinish;
    }
    game.homeOrder['a']!.addAll([2, 0, 3, 1]);
    game.tokens['b']![0].steps = totalStepsToFinish;
    await pumpBoard(tester, game);

    final board = tester.getCenter(find.byType(LudoBoard));
    final red = [for (var i = 0; i < 4; i++) at(tester, 'red-$i')];
    expect(red.toSet().length, 4, reason: 'every home token shows');
    for (final p in red) {
      expect(p.dx, lessThan(board.dx - 0.66 * 30),
          reason: 'left of the medallion, in red\'s triangle');
    }
    // Slots run top to bottom in the order they got home: 2, 0, 3, 1.
    final byOrder = [2, 0, 3, 1].map((i) => red[i].dy).toList();
    expect(byOrder, orderedEquals([...byOrder]..sort()));
    // Yellow's one home token is right of the medallion.
    expect(at(tester, 'yellow-0').dx, greaterThan(board.dx + 0.66 * 30));
  });

  testWidgets('a finished colour shows its place medal in the yard',
      (tester) async {
    final game = LudoGame(players);
    expect(find.byKey(const ValueKey('ludo-medal-red')), findsNothing);
    for (final t in game.tokens['a']!) {
      t.steps = totalStepsToFinish;
    }
    game.finishOrder.add('a');
    await pumpBoard(tester, game);
    expect(find.byKey(const ValueKey('ludo-medal-red')), findsOneWidget);
    expect(find.byKey(const ValueKey('ludo-medal-yellow')), findsNothing);
    final medal = tester.widget<PlaceMedal>(find.descendant(
        of: find.byKey(const ValueKey('ludo-medal-red')),
        matching: find.byType(PlaceMedal)));
    expect(medal.place, 1);
    expect(medal.ribbon, isNotNull, reason: 'the yard medal has its tails');
  });

  testWidgets('a new finish pops its medal in; a restored one just shows',
      (tester) async {
    Widget board(LudoGame g, {Key? key}) => MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox.square(
                dimension: 450,
                child: LudoBoard(key: key, game: g, onTokenTap: (_) {}),
              ),
            ),
          ),
        );
    double width() => tester
        .getRect(find.descendant(
            of: find.byKey(const ValueKey('ludo-medal-red')),
            matching: find.byKey(const ValueKey('place-medal-disc'))))
        .width;

    final game = LudoGame(players);
    await tester.pumpWidget(board(game));
    for (final t in game.tokens['a']!) {
      t.steps = totalStepsToFinish;
    }
    game.finishOrder.add('a');
    await tester.pumpWidget(board(game)); // the screen rebuilds on a change
    await tester.pump(const Duration(milliseconds: 100));
    expect(width(), lessThan(1), reason: 'waits for the home burst first');
    await tester.pump(const Duration(milliseconds: 500));
    final mid = width();
    await tester.pump(const Duration(seconds: 2));
    final full = width();
    expect(mid, greaterThan(1));
    expect(full, greaterThan(40));

    // A board built on an already-finished game (a restore): no pop.
    await tester.pumpWidget(board(game, key: const ValueKey('restored')));
    expect(width(), closeTo(full, 0.5));
  });
}

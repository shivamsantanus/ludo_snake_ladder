import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board_view.dart';

void main() {
  const players = [
    Player(id: 'a', name: 'Red', color: Colors.red),
    Player(id: 'b', name: 'Green', color: Colors.green),
  ];
  final board = BoardLayout.classic();

  testWidgets('renders board with tokens across representative cells', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SnakeLadderBoardView(
          positions: const {'a': 16, 'b': 28}, // snake head + ladder foot
          players: players,
          snakes: board.snakes,
          ladders: board.ladders,
        ),
      ),
    ));

    expect(tester.takeException(), isNull);
    // Both players get a token (a star disc, keyed by player id — no more seat
    // number text).
    expect(find.byKey(const ValueKey('a')), findsOneWidget);
    expect(find.byKey(const ValueKey('b')), findsOneWidget);
    expect(find.byIcon(Icons.star_rounded), findsNWidgets(2));
  });

  testWidgets('off-board players (pos 0) show a token in the start house', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SnakeLadderBoardView(
          positions: const {'a': 0, 'b': 5},
          players: players,
          snakes: board.snakes,
          ladders: board.ladders,
        ),
      ),
    ));

    expect(tester.takeException(), isNull);
    // Both tokens render: 'a' waits in the START cell, 'b' is on square 5.
    expect(find.byKey(const ValueKey('a')), findsOneWidget);
    expect(find.byKey(const ValueKey('b')), findsOneWidget);
  });
}

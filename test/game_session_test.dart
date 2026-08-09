import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/game_session.dart';
import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/dice_widget.dart';

const _players = [
  Player(id: 'p0', name: 'Alice', color: Colors.red),
  Player(id: 'p1', name: 'Bob', color: Colors.green),
];

class _FixedSession extends GameSession {
  @override
  final String? localPlayerId;
  const _FixedSession(this.localPlayerId);
}

/// Bounded settle — both game screens run an always-on dice auto-roll
/// countdown animation, so `pumpAndSettle` never quiesces (see
/// exit_confirmation_test.dart for the same reasoning).
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  group('LocalSession', () {
    test('every seat may always act (hotseat — one shared device)', () {
      const session = LocalSession();
      expect(session.isMyTurn('p0'), isTrue);
      expect(session.isMyTurn('p1'), isTrue);
      expect(session.isMyTurn('anyone'), isTrue);
    });
  });

  group('GameSession gates the die in LudoScreen', () {
    testWidgets('enabled when it is the local seat\'s turn', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: const LudoScreen(players: _players, session: _FixedSession('p0')),
      ));
      await _settle(tester);

      final dice = tester.widget<DiceWidget>(find.byType(DiceWidget));
      expect(dice.onRoll, isNotNull);
    });

    testWidgets('disabled when it is not the local seat\'s turn',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: const LudoScreen(players: _players, session: _FixedSession('p1')),
      ));
      await _settle(tester);

      final dice = tester.widget<DiceWidget>(find.byType(DiceWidget));
      expect(dice.onRoll, isNull);
    });
  });

  group('GameSession gates the die in SnakeLadderScreen', () {
    testWidgets('enabled when it is the local seat\'s turn', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: const SnakeLadderScreen(
          players: _players,
          session: _FixedSession('p0'),
        ),
      ));
      await _settle(tester);

      final dice = tester.widget<DiceWidget>(find.byType(DiceWidget));
      expect(dice.onRoll, isNotNull);
    });

    testWidgets('disabled when it is not the local seat\'s turn',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: const SnakeLadderScreen(
          players: _players,
          session: _FixedSession('p1'),
        ),
      ));
      await _settle(tester);

      final dice = tester.widget<DiceWidget>(find.byType(DiceWidget));
      expect(dice.onRoll, isNull);
    });
  });
}

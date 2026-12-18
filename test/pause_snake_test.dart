import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/cosmetics/cosmetic_catalog.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/theme/board_skin.dart';
import 'package:ludo_snake_ladder/widgets/pause_card.dart';
import 'package:ludo_snake_ladder/widgets/pause_snake.dart';

// F20: the snake behind the pause card.

Future<void> _open(WidgetTester tester,
    {bool still = false}) async {
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: still),
      child: child!,
    ),
    home: Builder(
      builder: (context) => TextButton(
        onPressed: () => Navigator.of(context).push(pauseRoute(
          context,
          game: ValueNotifier(0),
          turn: () => (name: 'Asha', color: Colors.red),
          onHelp: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const Text('Rules'))),
        )),
        child: const Text('Pause'),
      ),
    ),
  ));
  await tester.tap(find.text('Pause'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

PauseSnakePainter _painter(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint, skipOffstage: false))
    .map((p) => p.painter)
    .whereType<PauseSnakePainter>()
    .single;

void main() {
  test('every pause deals a random snake, never the same twice running', () {
    final random = Random(1);
    final dealt = [for (var i = 0; i < 200; i++) PauseSnake.deal(random)];
    expect(dealt.toSet(), PauseSnake.values.toSet());
    for (var i = 1; i < dealt.length; i++) {
      expect(dealt[i], isNot(dealt[i - 1]));
    }
  });

  testWidgets('the snake moves in the theme\'s snake colours', (tester) async {
    await _open(tester);
    final before = _painter(tester).time.value;
    await tester.pump(const Duration(seconds: 1));
    expect(_painter(tester).time.value, greaterThan(before));
    expect(_painter(tester).colors,
        unorderedEquals(BoardSkin.classic.snlSnakes));

    // Out of sight behind How to play, it rests.
    await tester.tap(find.byKey(const ValueKey('pause-help')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    final hidden = _painter(tester).time.value;
    await tester.pump(const Duration(seconds: 1));
    expect(_painter(tester).time.value, hidden);
  });

  testWidgets('"remove animations" holds it still', (tester) async {
    await _open(tester, still: true);
    final at = _painter(tester).time.value;
    expect(at, PauseSnakePainter.stillAt(_painter(tester).snake));
    await tester.pump(const Duration(seconds: 2));
    expect(_painter(tester).time.value, at);
  });

  test('every theme has enough snake colours to change between', () {
    for (final theme in CosmeticCatalog.boards) {
      expect(theme.skin.snlSnakes.toSet().length, greaterThan(2),
          reason: theme.id);
    }
  });

  testWidgets('every snake paints through two whole laps, on any screen',
      (tester) async {
    for (final size in const [Size(360, 800), Size(320, 480), Size(900, 400)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final snake in PauseSnake.values) {
        final time = ValueNotifier(0.0);
        await tester.pumpWidget(Center(
          child: CustomPaint(
            size: const Size(290, 345),
            painter: PauseSnakePainter(
              snake: snake,
              time: time,
              colors: BoardSkin.classic.snlSnakes,
              screen: size,
            ),
          ),
        ));
        for (var t = 0.0; t < 2 * PauseSnakePainter.loop; t += 0.1) {
          time.value = t;
          await tester.pump();
        }
      }
      expect(tester.takeException(), isNull);
    }
  });
}

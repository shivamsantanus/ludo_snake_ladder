import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ludo_snake_ladder/core/settings_controller.dart';
import 'package:ludo_snake_ladder/cosmetics/cosmetic_catalog.dart';
import 'package:ludo_snake_ladder/cosmetics/dice_styles.dart';
import 'package:ludo_snake_ladder/main.dart';
import 'package:ludo_snake_ladder/screens/settings_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/theme/board_skin.dart';
import 'package:ludo_snake_ladder/widgets/dice_widget.dart';

const _red = Color(0xFFE53935);

DicePainter _painter(WidgetTester tester) =>
    tester.widget<CustomPaint>(find.byKey(const ValueKey('dice-face'))).painter!
        as DicePainter;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('each theme brings the dice the user picked', () {
    final picks = {
      for (final b in CosmeticCatalog.boards) b.id: b.diceStyle,
    };
    expect(picks, {
      'classic': DiceStyle.bevel,
      'wood': DiceStyle.stained,
      'neon': DiceStyle.tubes,
      'candy': DiceStyle.striped,
      'ocean': DiceStyle.pearl,
    });
    // Dice are part of the theme: there is no separate dice item type (the
    // backdrop, F17, is the one part picked on its own).
    expect(CosmeticType.values, [CosmeticType.board, CosmeticType.backdrop]);
  });

  test('the settings follow the equipped theme\'s dice', () {
    final settings = SettingsController();
    expect(settings.diceSkin.style, DiceStyle.bevel);
    settings.setBoardThemeId('candy');
    expect(settings.diceSkin, const DiceSkin(style: DiceStyle.striped));
  });

  test('every style paints every face at small and large sizes', () {
    for (final style in [
      DiceStyle.bevel,
      DiceStyle.stained,
      DiceStyle.tubes,
      DiceStyle.striped,
      DiceStyle.pearl,
    ]) {
      for (final size in [20.0, 38.0, 54.0, 120.0]) {
        for (var face = 0; face <= 6; face++) {
          final recorder = ui.PictureRecorder();
          style.paint(Canvas(recorder), size, _red, face);
          recorder.endRecording().dispose();
        }
      }
    }
  });

  testWidgets('the app theme carries the theme\'s dice in both modes',
      (tester) async {
    final settings = SettingsController(boardThemeId: 'wood');
    await tester.pumpWidget(LudoSnakeLadderApp(settings: settings));
    MaterialApp app() => tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app().theme!.extension<DiceSkin>()!.style, DiceStyle.stained);
    expect(app().darkTheme!.extension<DiceSkin>()!.style, DiceStyle.stained);

    settings.setBoardThemeId('neon');
    await tester.pump();
    expect(app().theme!.extension<DiceSkin>()!.style, DiceStyle.tubes);

    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the die paints in the theme\'s style and toned player colour',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.build(Brightness.light,
          skin: BoardSkin.candy,
          dice: const DiceSkin(style: DiceStyle.striped)),
      home: const Scaffold(
          body: DiceWidget(value: 5, onRoll: null, accent: _red)),
    ));
    final painter = _painter(tester);
    expect(painter.style, DiceStyle.striped);
    expect(painter.color, BoardSkin.candy.tonePlayer(_red));
    expect(painter.face, 5);
  });

  testWidgets('a bare app falls back to the Classic die', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: DiceWidget(value: 0, onRoll: null)),
    ));
    final painter = _painter(tester);
    expect(painter.style, DiceStyle.bevel);
    expect(painter.color, Colors.white);
    expect(painter.face, 0);
  });

  testWidgets('Settings shows the equipped theme\'s dice and swaps them',
      (tester) async {
    final settings = SettingsController();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: SettingsScreen(settings: settings),
    ));
    final list = find.byType(Scrollable).first;
    final dice = find.byKey(const ValueKey('theme-pieces-dice'));
    await tester.scrollUntilVisible(dice, 200, scrollable: list);
    expect(find.text('Dice'), findsOneWidget);
    DiceStylePreview preview() =>
        tester.widget<DiceStylePreview>(find.byType(DiceStylePreview));
    expect(preview().style, DiceStyle.bevel);

    final ocean = find.byKey(const ValueKey('board-theme-ocean'));
    await tester.ensureVisible(ocean);
    await tester.pump();
    await tester.tap(ocean);
    await tester.pump();
    expect(settings.boardThemeId, 'ocean');
    expect(preview().style, DiceStyle.pearl);
    await tester.pumpWidget(const SizedBox());
  });
}

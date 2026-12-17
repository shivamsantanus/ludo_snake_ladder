// Themed-board review (F21, F22): the REAL boards of both games in every
// theme, while a token is captured (Ludo), goes down a snake and climbs a
// ladder (Snakes & Ladders). Writes the frames at 30 fps.
//
//   flutter test tool/screenshots/board_looks_test.dart
//   sh tool/screenshots/make_boards_demos.sh
//
// Output: screenshots/mockups/boards/anim/<theme>/f_000.png ...
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/cosmetics/cosmetic_catalog.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_board.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board_view.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';

const _players = [
  Player(id: 'p0', name: 'Asha', color: AppColors.playerRed),
  Player(id: 'p1', name: 'Ben', color: AppColors.playerGreen),
  Player(id: 'p2', name: 'Chen', color: AppColors.playerAmber),
  Player(id: 'p3', name: 'Dev', color: AppColors.playerBlue),
];

const double _side = 336; // the boards' size on the 360 px phone
const double _pad = 14;
const _frame = Duration(microseconds: 33333);
const _frames = 100;

Future<void> _loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ??
      File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.path;
  final dir = '$root/bin/cache/artifacts/material_fonts';
  final roboto = FontLoader('Roboto');
  for (final w in ['regular', 'medium', 'bold', 'black']) {
    roboto.addFont(File('$dir/roboto-$w.ttf')
        .readAsBytes()
        .then((b) => ByteData.view(b.buffer)));
  }
  await roboto.load();
}

void main() {
  setUpAll(_loadFonts);

  final looks = [
    for (final b in CosmeticCatalog.boards) ...[
      (b.id, b, Brightness.light),
      if (b.id == 'classic') ('classic_night', b, Brightness.dark),
    ],
  ];
  for (final (name, item, mode) in looks) {
    testWidgets(name, (tester) async {
      debugDisableShadows = false;
      try {
        tester.view.physicalSize =
            const Size(_side * 2 + _pad * 3, _side + _pad * 2) * 2;
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final dir = Directory('screenshots/mockups/boards/anim/$name')
          ..createSync(recursive: true);

        final ludo = LudoGame(_players);
        final t = ludo.tokens;
        t['p0']![0].steps = 14;
        t['p0']![1].steps = 54;
        t['p0']![2].steps = 57;
        t['p1']![0].steps = 8;
        t['p2']![0].steps = 22;
        t['p3']![0].steps = 41;
        ludo.currentPlayerIndex = 0;

        final layout = BoardLayout.classic();
        final snake = layout.snakes.entries
            .reduce((a, b) => a.key - a.value > b.key - b.value ? a : b);
        final ladder = layout.ladders.entries
            .reduce((a, b) => b.value - b.key > a.value - a.key ? b : a);
        final at = {'p0': snake.key, 'p1': 62, 'p2': 18, 'p3': ladder.key};

        final key = GlobalKey();
        final skin = item.skinFor(mode);
        Widget scene(String? moving) => RepaintBoundary(
              key: key,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.build(skin.chrome ?? mode,
                    skin: skin,
                    tokens: item.tokenSkin,
                    dice: item.diceSkin,
                    look: item.look),
                home: Scaffold(
                  body: Padding(
                    padding: const EdgeInsets.all(_pad),
                    child: Row(children: [
                      SizedBox.square(
                          dimension: _side,
                          child: LudoBoard(game: ludo, onTokenTap: (_) {})),
                      const SizedBox(width: _pad),
                      SizedBox.square(
                        dimension: _side,
                        child: SnakeLadderBoardView(
                          positions: Map.of(at),
                          players: _players,
                          snakes: layout.snakes,
                          ladders: layout.ladders,
                          movingId: moving,
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            );

        String? moving;
        await tester.pumpWidget(scene(null));
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 200)));
        await tester.pump(const Duration(seconds: 1));

        for (var i = 0; i < _frames; i++) {
          if (i == 6) {
            ludo.isAnimating = true; // as the engine is mid-move
            t['p2']![0].steps = 0; // captured
            at[moving = 'p0'] = snake.value;
          }
          if (i == 52) at[moving = 'p3'] = ladder.value;
          if (i == 6 || i == 52) await tester.pumpWidget(scene(moving));
          await tester.runAsync(() async {
            final box = key.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
            final image = await box.toImage(pixelRatio: 2);
            final png = await image.toByteData(format: ui.ImageByteFormat.png);
            image.dispose();
            File('${dir.path}/f_${'$i'.padLeft(3, '0')}.png')
                .writeAsBytesSync(png!.buffer.asUint8List());
          });
          await tester.pump(_frame);
        }
        await tester.pumpWidget(const SizedBox());
        ludo.dispose();
      } finally {
        debugDisableShadows = true;
      }
    });
  }
}

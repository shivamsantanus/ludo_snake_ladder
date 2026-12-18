// Motion demo: a snake that keeps the pause card company (F20).
//
//   flutter test tool/screenshots/mockup_f20_snake_test.dart
//   sh tool/screenshots/make_f20_demos.sh
//
// Everything here is the real thing (lib/widgets/pause_snake.dart), driven by
// this file's clock. It began as the mockup; the user kept all three, dealt at
// random, and asked for the colour to change from time to time.
//
// 1   Peek: pops out from behind the card, looks round, blinks, ducks away
// 2   Slither: crosses the screen corner to corner, under the card
// 3   Round the card: crawls round its edge, stops on top to look at you
//
// Frames (30 fps) → screenshots/mockups/f20/anim/{snakes_light,ludo_dark}/
// ignore_for_file: invalid_use_of_visible_for_testing_member, avoid_print
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/core/settings_controller.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_game.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/theme/board_skin.dart';
import 'package:ludo_snake_ladder/widgets/pause_card.dart';
import 'package:ludo_snake_ladder/widgets/pause_snake.dart';

const _phone = Size(360, 800);
const _pad = EdgeInsets.only(top: 24, bottom: 16);
const _fps = 30;
const _length = 20.0; // seconds: two laps, to see the colours change

const _title = {
  PauseSnake.peek: '1 · Peek',
  PauseSnake.slither: '2 · Slither',
  PauseSnake.round: '3 · Round the card',
};

const _sub = {
  PauseSnake.peek: 'pops out from behind the card, blinks, ducks away',
  PauseSnake.slither: 'crosses corner to corner, passing under the card',
  PauseSnake.round: 'crawls round the edge, stops on top to look at you',
};

const _players = [
  Player(id: 'p0', name: 'Asha', color: AppColors.playerRed),
  Player(id: 'p1', name: 'Ben', color: AppColors.playerGreen),
  Player(id: 'p2', name: 'Chen', color: AppColors.playerAmber),
  Player(id: 'p3', name: 'Bot 4', color: AppColors.playerBlue, isBot: true),
];

TextStyle _t(double size, FontWeight w, Color c) => TextStyle(
    fontFamily: AppTextStyles.fontFamily,
    fontSize: size,
    fontWeight: w,
    color: c);

Widget _ludo() {
  final game = LudoGame(_players);
  final t = game.tokens;
  t['p0']![0].steps = 14;
  t['p0']![1].steps = 33;
  t['p0']![2].steps = 57; // home
  t['p1']![0].steps = 8;
  t['p1']![1].steps = 54;
  t['p2']![0].steps = 22;
  t['p3']![0].steps = 41;
  t['p3']![1].steps = 3;
  return LudoScreen(players: _players, existingGame: game);
}

Widget _snakes() {
  final game = SnakeLadderGame(_players, layout: BoardLayout.classic());
  game.positions['p0'] = 37;
  game.positions['p1'] = 62;
  game.positions['p2'] = 18;
  game.positions['p3'] = 81;
  return SnakeLadderScreen(players: _players, existingGame: game);
}

// ---------------------------------------------------------------------------
// Sheet + capture
// ---------------------------------------------------------------------------

class _MockPhone extends StatefulWidget {
  final PauseSnake opt;
  final Widget Function() game;
  final ValueNotifier<double> clock;
  const _MockPhone(this.opt, this.game, this.clock);

  @override
  State<_MockPhone> createState() => _MockPhoneState();
}

class _MockPhoneState extends State<_MockPhone> {
  final _stack = GlobalKey();
  final _cardKey = GlobalKey();
  late final Widget _screen = RepaintBoundary(child: widget.game());
  Rect _card = Rect.zero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = _cardKey.currentContext!.findRenderObject()! as RenderBox;
      setState(() => _card = box.localToGlobal(Offset.zero,
              ancestor: _stack.currentContext!.findRenderObject()) &
          box.size);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      key: _stack,
      fit: StackFit.expand,
      children: [
        _screen,
        ColoredBox(color: Colors.black.withValues(alpha: 0.5)),
        if (_card != Rect.zero)
          Positioned.fromRect(
            rect: _card,
            child: CustomPaint(
              painter: PauseSnakePainter(
                snake: widget.opt,
                time: widget.clock,
                colors: [...context.boardSkin.snlSnakes]..shuffle(Random(4)),
                screen: _phone,
              ),
            ),
          ),
        Center(
          child: KeyedSubtree(
            key: _cardKey,
            child: PauseCard(
              turn: (name: _players.first.name, color: _players.first.color),
              onResume: () {},
              onHelp: () {},
              onQuit: () {},
            ),
          ),
        ),
      ],
    );
  }
}

class _Sheet extends StatelessWidget {
  final Brightness brightness;
  final Widget Function() game;
  final ValueNotifier<double> clock;
  const _Sheet(this.brightness, this.game, this.clock);

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF2B2622);
    return Material(
      color: const Color(0xFFEDE8DF),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final o in PauseSnake.values)
              Padding(
                padding: EdgeInsets.only(right: o == PauseSnake.values.last ? 0 : 20),
                child: SizedBox(
                  width: _phone.width,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_title[o]!, style: _t(20, FontWeight.w800, ink)),
                      const SizedBox(height: 2),
                      Text(_sub[o]!, style: _t(13, FontWeight.w500, ink)),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: SizedBox.fromSize(
                          size: _phone,
                          child: MediaQuery(
                            data: const MediaQueryData(
                                size: _phone, padding: _pad, viewPadding: _pad),
                            child: Theme(
                              data: AppTheme.build(brightness),
                              child: _MockPhone(o, game, clock),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Directory _materialFontsDir() {
  final candidates = <String>[
    if (Platform.environment['FLUTTER_ROOT'] case final root?)
      '$root/bin/cache/artifacts/material_fonts',
  ];
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 6; i++) {
    candidates.add('${dir.path}/material_fonts');
    candidates.add('${dir.path}/artifacts/material_fonts');
    dir = dir.parent;
  }
  for (final path in candidates) {
    if (Directory(path).existsSync()) return Directory(path);
  }
  throw StateError('material_fonts not found');
}

Future<void> _loadFonts() async {
  final dir = _materialFontsDir();
  Future<ByteData> read(String name) async =>
      ByteData.view((await File('${dir.path}/$name').readAsBytes()).buffer);
  for (final family in ['Roboto', 'Segoe UI']) {
    final roboto = FontLoader(family);
    for (final w in ['thin', 'light', 'regular', 'medium', 'bold', 'black']) {
      roboto.addFont(read('roboto-$w.ttf'));
    }
    await roboto.load();
  }
  await (FontLoader('MaterialIcons')
        ..addFont(read('materialicons-regular.otf')))
      .load();
}

String get _out => '${Directory.current.path}/screenshots/mockups/f20/anim';

Future<void> _film(WidgetTester tester, String name, Brightness b,
    Widget Function() game) async {
  debugDisableShadows = false;
  try {
    tester.view.physicalSize =
        Size(3 * _phone.width + 80, _phone.height + 112) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    final clock = ValueNotifier(0.0);
    addTearDown(clock.dispose);
    await tester.pumpWidget(SettingsScope(
      settings: SettingsController(),
      child: RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: _Sheet(b, game, clock),
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    final dir = Directory('$_out/$name');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    for (var i = 0; i < _length * _fps; i++) {
      clock.value = i / _fps;
      await tester.pump(); // the games' own clocks stand still
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 1.5);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        File('${dir.path}/f_${'$i'.padLeft(3, '0')}.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }
    print('$name → ${dir.path}');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  } finally {
    debugDisableShadows = true;
  }
}

void main() {
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const long = Timeout(Duration(minutes: 8));
  testWidgets('snakes light',
      (t) => _film(t, 'snakes_light', Brightness.light, _snakes),
      timeout: long);
  testWidgets(
      'ludo dark', (t) => _film(t, 'ludo_dark', Brightness.dark, _ludo),
      timeout: long);
}

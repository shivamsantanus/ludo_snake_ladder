// Review renders: the pause button and the paused view (F20).
//
//   flutter test tool/screenshots/mockup_f20_test.dart
//
// Mockup only. The game screens underneath are the real LudoScreen and
// SnakeLadderScreen; the pause icon and the paused views are stand-ins drawn
// on top, so the options can be compared without touching lib/. (The real
// header will re-centre its title around the extra icon.)
//
// 0   in play: the pause icon beside How to play
// A   a centred card over the dimmed board
// B   a full-screen cover, the board blurred out
// C   a bottom sheet, the board still in view
//
// → screenshots/mockups/f20/{ludo,snakes}_{light,dark}.png
// ignore_for_file: invalid_use_of_visible_for_testing_member, avoid_print
import 'dart:io';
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
import 'package:ludo_snake_ladder/widgets/game_header.dart';

const _phone = Size(360, 800);
const _pad = EdgeInsets.only(top: 24, bottom: 16);
const _accent = AppColors.primary;

enum _Opt { play, card, cover, sheet }

const _title = {
  _Opt.play: 'In play · the pause button',
  _Opt.card: 'A · Centred card',
  _Opt.cover: 'B · Full-screen cover',
  _Opt.sheet: 'C · Bottom sheet',
};

const _sub = {
  _Opt.play: 'beside How to play; hidden in online matches',
  _Opt.card: 'board dimmed behind; same look as "Leave the game?"',
  _Opt.cover: 'board blurred out, so nobody plans a move while paused',
  _Opt.sheet: 'board stays readable; buttons near the thumb',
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
// Stand-ins
// ---------------------------------------------------------------------------

/// The pause icon where the header will have it: just left of How to play.
/// Finds the real help button after layout, so it lines up exactly.
class _PauseIcon extends StatefulWidget {
  final GlobalKey phone;
  const _PauseIcon(this.phone);

  @override
  State<_PauseIcon> createState() => _PauseIconState();
}

class _PauseIconState extends State<_PauseIcon> {
  Rect? _help;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final root = widget.phone.currentContext!;
      final box = root.findRenderObject()! as RenderBox;
      void visit(Element e) {
        if (e.widget.key == const ValueKey('game-header-help')) {
          final r = e.renderObject! as RenderBox;
          setState(() => _help =
              r.localToGlobal(Offset.zero, ancestor: box) & r.size);
          return;
        }
        e.visitChildren(visit);
      }

      (root as Element).visitChildren(visit);
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = _help;
    if (r == null) return const SizedBox();
    return Stack(children: [
      Positioned.fromRect(
        rect: r.translate(-r.width, 0),
        child: Center(
          child: Icon(Icons.pause_rounded,
              color: context.palette.inkSoft, size: 23),
        ),
      ),
    ]);
  }
}

class _Badge extends StatelessWidget {
  final double size;
  const _Badge(this.size);

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
            shape: BoxShape.circle, color: _accent.withValues(alpha: 0.14)),
        child: Icon(Icons.pause_rounded, color: _accent, size: size * 0.56),
      );
}

class _TurnLine extends StatelessWidget {
  const _TurnLine();

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
                shape: BoxShape.circle, color: _players.first.color),
          ),
          const SizedBox(width: 7),
          Text("Asha's turn",
              style: _t(14, FontWeight.w500, context.palette.inkSoft)),
        ],
      );
}

enum _Kind { primary, outlined, plain }

class _Btn extends StatelessWidget {
  final IconData icon;
  final String label;
  final _Kind kind;
  final double fontSize;
  const _Btn(this.icon, this.label, this.kind, {this.fontSize = 16});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fg = switch (kind) {
      _Kind.primary => Colors.white,
      _Kind.outlined => p.ink,
      _Kind.plain => p.inkSoft,
    };
    return Container(
      height: kind == _Kind.primary ? 52 : 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: kind == _Kind.primary ? _accent : null,
        borderRadius: AppRadii.buttonRadius,
        border: kind == _Kind.outlined
            ? Border.all(color: p.surfaceLine, width: 1.5)
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: fontSize + 5, color: fg),
          const SizedBox(width: 8),
          Text(label, style: _t(fontSize, FontWeight.w700, fg)),
        ],
      ),
    );
  }
}

const _resume = _Btn(Icons.play_arrow_rounded, 'Resume', _Kind.primary);

class _PausedCard extends StatelessWidget {
  const _PausedCard();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.5),
      child: Center(
        child: Container(
          width: 290,
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 14),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: AppRadii.cardRadius,
            border: Border.all(color: p.surfaceLine),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: _Badge(56)),
              const SizedBox(height: 12),
              Text('Paused',
                  textAlign: TextAlign.center,
                  style: _t(24, FontWeight.w800, p.ink)),
              const SizedBox(height: 6),
              const Center(child: _TurnLine()),
              const SizedBox(height: 20),
              _resume,
              const SizedBox(height: 10),
              const _Btn(Icons.help_outline_rounded, 'How to play',
                  _Kind.outlined),
              const SizedBox(height: 4),
              const _Btn(Icons.home_rounded, 'Quit to home', _Kind.plain),
            ],
          ),
        ),
      ),
    );
  }
}

class _PausedCover extends StatelessWidget {
  const _PausedCover();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ClipRect(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: ColoredBox(
          color: p.paper.withValues(alpha: 0.82),
          child: Center(
            child: SizedBox(
              width: 260,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: _Badge(96)),
                  const SizedBox(height: 20),
                  Text('Paused',
                      textAlign: TextAlign.center,
                      style: _t(34, FontWeight.w800, p.ink)),
                  const SizedBox(height: 8),
                  const Center(child: _TurnLine()),
                  const SizedBox(height: 36),
                  _resume,
                  const SizedBox(height: 12),
                  const _Btn(Icons.help_outline_rounded, 'How to play',
                      _Kind.outlined),
                  const SizedBox(height: 8),
                  const _Btn(Icons.home_rounded, 'Quit to home', _Kind.plain),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PausedSheet extends StatelessWidget {
  const _PausedSheet();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.28),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Container(
          padding: EdgeInsets.fromLTRB(20, 10, 20, 14 + _pad.bottom),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadii.card)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                      color: p.surfaceLine,
                      borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const _Badge(42),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Paused', style: _t(20, FontWeight.w800, p.ink)),
                      const SizedBox(height: 2),
                      const _TurnLine(),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _resume,
              const SizedBox(height: 10),
              const Row(
                children: [
                  Expanded(
                      child: _Btn(Icons.help_outline_rounded, 'How to play',
                          _Kind.outlined,
                          fontSize: 14)),
                  SizedBox(width: 10),
                  Expanded(
                      child: _Btn(
                          Icons.home_rounded, 'Quit to home', _Kind.outlined,
                          fontSize: 14)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MockPhone extends StatefulWidget {
  final _Opt opt;
  final Widget Function() game;
  const _MockPhone(this.opt, this.game);

  @override
  State<_MockPhone> createState() => _MockPhoneState();
}

class _MockPhoneState extends State<_MockPhone> {
  final _screenKey = GlobalKey();
  late final Widget _screen = widget.game();

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        KeyedSubtree(key: _screenKey, child: _screen),
        _PauseIcon(_screenKey),
        switch (widget.opt) {
          _Opt.play => const SizedBox(),
          _Opt.card => const _PausedCard(),
          _Opt.cover => const _PausedCover(),
          _Opt.sheet => const _PausedSheet(),
        },
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Sheet + capture
// ---------------------------------------------------------------------------

class _Sheet extends StatelessWidget {
  final String heading;
  final Brightness brightness;
  final Widget Function() game;
  const _Sheet(this.heading, this.brightness, this.game);

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF2B2622);
    return Material(
      color: const Color(0xFFEDE8DF),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(heading, style: _t(20, FontWeight.w900, ink)),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final o in _Opt.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 24),
                    child: SizedBox(
                      width: _phone.width,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_title[o]!, style: _t(16, FontWeight.w800, ink)),
                          const SizedBox(height: 2),
                          Text(_sub[o]!, style: _t(12, FontWeight.w500, ink)),
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(22),
                            child: SizedBox.fromSize(
                              size: _phone,
                              child: MediaQuery(
                                data: const MediaQueryData(
                                    size: _phone,
                                    padding: _pad,
                                    viewPadding: _pad),
                                child: Theme(
                                  data: AppTheme.build(brightness),
                                  child: _MockPhone(o, game),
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

String get _out => '${Directory.current.path}/screenshots/mockups/f20';

Future<void> _still(WidgetTester tester, String heading, String name,
    Brightness b, Widget Function() game) async {
  debugDisableShadows = false;
  try {
    final n = _Opt.values.length;
    final surface = Size(n * (_phone.width + 24) + 40, _phone.height + 130);
    tester.view.physicalSize = surface * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(SettingsScope(
      settings: SettingsController(),
      child: RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: _Sheet(heading, b, game),
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(GameHeader), findsNWidgets(n));
    expect(find.byIcon(Icons.pause_rounded), findsNWidgets(2 * n - 1));
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1.5);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      File('$_out/$name.png')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    print('$name → $_out/$name.png');
    // Dispose the games so their timers are cancelled.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  } finally {
    debugDisableShadows = true;
  }
}

void main() {
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final b in Brightness.values) {
    testWidgets('ludo ${b.name}', (t) => _still(t,
        'F20 · Pause, Ludo (${b.name})', 'ludo_${b.name}', b, _ludo));
    testWidgets('snakes ${b.name}', (t) => _still(t,
        'F20 · Pause, Snakes & Ladders (${b.name})', 'snakes_${b.name}', b,
        _snakes));
  }
}

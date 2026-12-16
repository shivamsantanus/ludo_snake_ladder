// Review renders: where the bot level (Easy / Normal / Hard) is picked on the
// Ludo "Set up players" screen (F4).
//
//   flutter test tool/screenshots/mockup_f4_test.dart
//
// Mockup only: a stand-in drawing of PlayerSetupScreen (same colours, sizes
// and cards), so the options can be compared without touching lib/.
//
// A   a level row inside each bot's card, under its colours
// B   a compact level switch on the bot's colour row (no extra height)
// C   one "Bot level" switch for every bot, under the player list
//
// → screenshots/mockups/f4/{light,dark}.png
// ignore_for_file: invalid_use_of_visible_for_testing_member, avoid_print
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/theme/app_theme.dart';

const _phone = Size(393, 851);
const _dpr = 2.0;
const _accent = AppColors.primary;

enum _Opt { row, inline, global }

const _title = {
  _Opt.row: 'A · A row in each bot\'s card',
  _Opt.inline: 'B · Beside the bot\'s colours',
  _Opt.global: 'C · One level for all bots',
};

const _sub = {
  _Opt.row: 'each bot has its own level; a bot\'s card is one row taller',
  _Opt.inline: 'each bot has its own level; cards keep their height',
  _Opt.global: 'one switch under the list, shown when a seat is a bot',
};

TextStyle _t(double size, FontWeight w, Color c) => TextStyle(
    fontFamily: AppTextStyles.fontFamily,
    fontSize: size,
    fontWeight: w,
    color: c);

/// Seats in the mock: a human and two bots.
const _seats = [
  (name: 'Asha', bot: false, level: 1),
  (name: 'Bot 2', bot: true, level: 0),
  (name: 'Bot 3', bot: true, level: 2),
];

const _levels = ['Easy', 'Normal', 'Hard'];

class _MockSetup extends StatelessWidget {
  final _Opt opt;
  const _MockSetup(this.opt);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [p.paper, p.paperDeep],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 34),
          SizedBox(
            height: 56,
            child: Row(children: [
              const SizedBox(width: 16),
              Icon(Icons.arrow_back_rounded, color: p.ink),
              const SizedBox(width: 20),
              Text('Set up players', style: _t(20, FontWeight.w700, p.ink)),
              const Spacer(),
              Icon(Icons.help_outline_rounded, color: p.ink),
              const SizedBox(width: 16),
            ]),
          ),
          Expanded(
            // The real page is a ListView: what doesn't fit scrolls.
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: _accent.withValues(alpha: 0.14),
                      borderRadius: AppRadii.buttonRadius,
                      border:
                          Border.all(color: _accent.withValues(alpha: 0.35)),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.casino_rounded,
                          size: 18, color: _accent),
                      const SizedBox(width: 8),
                      Text('Ludo', style: _t(15, FontWeight.w700, _accent)),
                    ]),
                  ),
                  const SizedBox(height: 22),
                  Text('How many players?',
                      style: _t(18, FontWeight.w700, p.ink)),
                  const SizedBox(height: 12),
                  _count(context),
                  const SizedBox(height: 22),
                  Text('Names', style: _t(18, FontWeight.w700, p.ink)),
                  const SizedBox(height: 12),
                  for (var i = 0; i < _seats.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _card(context, i),
                    ),
                  if (opt == _Opt.global) ...[
                    const SizedBox(height: 10),
                    Text('Bot level', style: _t(18, FontWeight.w700, p.ink)),
                    const SizedBox(height: 12),
                    const _Levels(
                        selected: 1, height: 46, fontSize: 15, wide: true),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
            child: Container(
              height: 58,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: _accent,
                borderRadius: AppRadii.buttonRadius,
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.play_arrow_rounded,
                    size: 26, color: Colors.white),
                const SizedBox(width: 8),
                Text('Start Ludo',
                    style: _t(17, FontWeight.w700, Colors.white)),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _count(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: p.surfaceLine),
      ),
      child: Row(children: [
        for (var n = 2; n <= 4; n++)
          Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 3),
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(
                color: n == 3 ? _accent : Colors.transparent,
                borderRadius: BorderRadius.circular(AppRadii.card - 8),
              ),
              child: Text('$n',
                  textAlign: TextAlign.center,
                  style: _t(20, FontWeight.w800,
                      n == 3 ? Colors.white : p.inkSoft)),
            ),
          ),
      ]),
    );
  }

  Widget _card(BuildContext context, int i) {
    final p = context.palette;
    final seat = _seats[i];
    final color = AppColors.players[i];
    final dots = Row(mainAxisSize: MainAxisSize.min, children: [
      for (final c in AppColors.players)
        Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c,
              shape: BoxShape.circle,
              border: Border.all(
                  color: c == color ? p.ink : Colors.white,
                  width: c == color ? 2 : 1.5),
            ),
            child: c == color
                ? const Icon(Icons.check_rounded,
                    color: Colors.white, size: 15)
                : null,
          ),
        ),
    ]);
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: p.surfaceLine),
        boxShadow: kSoftShadow,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: seat.bot
                  ? const Icon(Icons.smart_toy_rounded,
                      color: Colors.white, size: 22)
                  : Text('${i + 1}',
                      style: _t(14, FontWeight.w800, Colors.white)),
            ),
            const SizedBox(width: 12),
            Expanded(
                child: Text(seat.name, style: _t(16, FontWeight.w600, p.ink))),
            _toggle(context, seat.bot),
          ]),
          const SizedBox(height: 10),
          if (opt == _Opt.inline && seat.bot)
            Row(children: [
              dots,
              const Spacer(),
              _Levels(selected: seat.level, height: 30, fontSize: 12),
            ])
          else
            dots,
          if (opt == _Opt.row && seat.bot) ...[
            const SizedBox(height: 10),
            _Levels(
                selected: seat.level, height: 36, fontSize: 13, wide: true),
          ],
        ],
      ),
    );
  }

  Widget _toggle(BuildContext context, bool bot) {
    final p = context.palette;
    Widget seg(IconData icon, bool on) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: on ? _accent : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Icon(icon, size: 18, color: on ? Colors.white : p.inkSoft),
        );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: p.paperDeep,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: p.surfaceLine),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        seg(Icons.person_rounded, !bot),
        seg(Icons.smart_toy_rounded, bot),
      ]),
    );
  }
}

/// The Easy / Normal / Hard switch, in the Human/Bot toggle's style.
class _Levels extends StatelessWidget {
  final int selected;
  final double height;
  final double fontSize;
  final bool wide;
  const _Levels({
    required this.selected,
    required this.height,
    required this.fontSize,
    this.wide = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget seg(int i) {
      final on = i == selected;
      final box = Container(
        height: height - 6,
        alignment: Alignment.center,
        padding: EdgeInsets.symmetric(horizontal: wide ? 0 : 10),
        decoration: BoxDecoration(
          color: on ? _accent : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(_levels[i],
            style: _t(fontSize, FontWeight.w700,
                on ? Colors.white : p.inkSoft)),
      );
      return wide ? Expanded(child: box) : box;
    }

    return Container(
      height: height,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: p.paperDeep,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: p.surfaceLine),
      ),
      child: Row(
        mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
        children: [for (var i = 0; i < 3; i++) seg(i)],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Sheet + capture
// ---------------------------------------------------------------------------

class _Sheet extends StatelessWidget {
  final String heading;
  final Brightness brightness;
  const _Sheet(this.heading, this.brightness);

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
                          SizedBox(
                            height: 34,
                            child: Text(_sub[o]!,
                                style: _t(12, FontWeight.w500, ink)),
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(22),
                            child: SizedBox.fromSize(
                              size: _phone,
                              child: Theme(
                                data: brightness == Brightness.dark
                                    ? AppTheme.dark
                                    : AppTheme.light,
                                child: Builder(
                                    builder: (context) => _MockSetup(o)),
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
  final roboto = FontLoader('Roboto');
  for (final w in ['thin', 'light', 'regular', 'medium', 'bold', 'black']) {
    roboto.addFont(read('roboto-$w.ttf'));
  }
  await roboto.load();
  await (FontLoader('MaterialIcons')
        ..addFont(read('materialicons-regular.otf')))
      .load();
}

String get _out => '${Directory.current.path}/screenshots/mockups/f4';

Future<void> _still(WidgetTester tester, String heading, String name,
    Brightness b) async {
  debugDisableShadows = false;
  try {
    final surface = Size(3 * (_phone.width + 24) + 40, _phone.height + 150);
    tester.view.physicalSize = surface * _dpr;
    tester.view.devicePixelRatio = _dpr;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: _Sheet(heading, b),
      ),
    ));
    await tester.pump();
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
  } finally {
    debugDisableShadows = true;
  }
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('light', (tester) async {
    await _still(tester, 'F4 · Where to pick the bot level (Ludo setup)',
        'light', Brightness.light);
  });

  testWidgets('dark', (tester) async {
    await _still(tester, 'F4 · Where to pick the bot level (dark mode)',
        'dark', Brightness.dark);
  });
}

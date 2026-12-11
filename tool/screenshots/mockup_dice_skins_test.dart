// MOCKUP ONLY (F10): dice-skin candidates, one sheet per theme. A theme
// brings its own dice (user decision 2026-12-11), and the die still takes the
// active player's colour. No app code.
//
//   flutter test tool/screenshots/mockup_dice_skins_test.dart
//
// Output: screenshots/mockups/dice_skins/<theme>.png. Each candidate shows a
// row of the four player colours at the Ludo card size (38) on an active card,
// and faces 0-6 at the Snakes & Ladders dock size (54).
//
// PICKED (2026-12-11), now in lib/cosmetics/dice_styles.dart: Classic C
// Bevel, Wood B Stained, Neon C Tubes, Candy C Striped, Ocean B Pearl.
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/theme/board_skin.dart';

const _players = [
  Color(0xFFE53935),
  Color(0xFF43A047),
  Color(0xFFFBC02D),
  Color(0xFF1E88E5),
];

Color _deep(Color c, double t) => Color.lerp(c, Colors.black, t)!;
Color _light(Color c, double t) => Color.lerp(c, Colors.white, t)!;
Color _on(Color c) =>
    c.computeLuminance() > 0.5 ? const Color(0xDD000000) : Colors.white;

// ---------------------------------------------------------------------------
// Pip layout + shared shapes
// ---------------------------------------------------------------------------

const Map<int, List<int>> _slots = {
  1: [4],
  2: [0, 8],
  3: [0, 4, 8],
  4: [0, 2, 6, 8],
  5: [0, 2, 4, 6, 8],
  6: [0, 2, 3, 5, 6, 8],
};

/// Calls [draw] with each pip's centre and radius, matching today's layout
/// (15% padding, 3x3 grid, pip 60% of a cell).
void _pips(double s, int face, void Function(Offset c, double r) draw,
    {double scale = 1}) {
  final inner = s * 0.7;
  final cell = inner / 3;
  final r = cell * 0.3 * scale;
  for (final i in _slots[face] ?? const <int>[]) {
    draw(
        Offset(s * 0.15 + cell * (i % 3 + 0.5),
            s * 0.15 + cell * (i ~/ 3 + 0.5)),
        r);
  }
}

RRect _body(double s, double radius, {double inset = 0}) => RRect.fromRectAndRadius(
    Rect.fromLTWH(inset, inset, s - inset * 2, s - inset * 2),
    Radius.circular(s * radius));

void _dropShadow(Canvas canvas, RRect body, double s) => canvas.drawRRect(
    body.shift(Offset(0, s * 0.04)),
    Paint()
      ..color = const Color(0x42000000)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.06));

Paint _grad(Rect r, List<Color> colors,
        {Alignment begin = Alignment.topLeft,
        Alignment end = Alignment.bottomRight,
        List<double>? stops}) =>
    Paint()
      ..shader = LinearGradient(
              begin: begin, end: end, colors: colors, stops: stops)
          .createShader(r);

Paint _stroke(Color c, double w) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..color = c;

Path _heart(Offset c, double r) {
  final p = Path();
  final top = c.dy - r * 0.45;
  p.moveTo(c.dx, c.dy + r * 0.95);
  p.cubicTo(c.dx - r * 1.5, c.dy + r * 0.05, c.dx - r * 0.95, top - r * 0.9,
      c.dx, top);
  p.cubicTo(c.dx + r * 0.95, top - r * 0.9, c.dx + r * 1.5, c.dy + r * 0.05,
      c.dx, c.dy + r * 0.95);
  return p..close();
}

/// Soft wood grain: wavy lines across the face, clipped to it.
void _grain(Canvas canvas, RRect body, double s, Color color, int seed) {
  canvas.save();
  canvas.clipRRect(body);
  final rng = math.Random(seed);
  final paint = _stroke(color, s * 0.018);
  for (var i = 0; i < 7; i++) {
    final y0 = s * (0.08 + i * 0.14) + rng.nextDouble() * s * 0.04;
    final amp = s * (0.02 + rng.nextDouble() * 0.03);
    final path = Path()..moveTo(-2, y0);
    for (var x = 0.0; x <= s + 2; x += s / 12) {
      path.lineTo(x, y0 + math.sin(x / s * 5 + i) * amp);
    }
    canvas.drawPath(path, paint);
  }
  // A knot.
  canvas.drawOval(
      Rect.fromCenter(
          center: Offset(s * 0.74, s * 0.3), width: s * 0.16, height: s * 0.08),
      _stroke(color, s * 0.018));
  canvas.restore();
}

/// A soft glow built from widening translucent strokes (no blur filter).
void _glowRRect(Canvas canvas, RRect body, Color c, double s) {
  for (final (w, a) in [(0.30, 0.08), (0.20, 0.14), (0.12, 0.22)]) {
    canvas.drawRRect(body, _stroke(c.withValues(alpha: a), s * w));
  }
}

// ---------------------------------------------------------------------------
// Candidates
// ---------------------------------------------------------------------------

typedef _Painter = void Function(Canvas canvas, double s, Color c, int face);

class _Look {
  final String code;
  final String name;
  final String note;
  final _Painter paint;
  const _Look(this.code, this.name, this.note, this.paint);
}

// --- Classic ---------------------------------------------------------------

void _classicGlossy(Canvas canvas, double s, Color c, int face) {
  final body = _body(s, 0.19);
  _dropShadow(canvas, body, s);
  canvas.drawRRect(body, _grad(body.outerRect, [_light(c, 0.3), c]));
  canvas.drawRRect(body.deflate(s * 0.012), _stroke(_deep(c, 0.2), s * 0.025));
  final pip = Paint()..color = _on(c);
  _pips(s, face, (o, r) => canvas.drawCircle(o, r, pip));
}

void _classicIvory(Canvas canvas, double s, Color c, int face) {
  final body = _body(s, 0.19);
  _dropShadow(canvas, body, s);
  canvas.drawRRect(body,
      _grad(body.outerRect, [Colors.white, const Color(0xFFEDE8DC)]));
  canvas.drawRRect(body.deflate(s * 0.035), _stroke(c, s * 0.07));
  final pip = Paint()..color = _deep(c, 0.12);
  _pips(s, face, (o, r) => canvas.drawCircle(o, r * 1.05, pip));
}

void _classicBevel(Canvas canvas, double s, Color c, int face) {
  // A chunky 3D die: a darker base peeks out under the top face.
  final base = _body(s, 0.22);
  _dropShadow(canvas, base, s);
  canvas.drawRRect(base, Paint()..color = _deep(c, 0.38));
  final top = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, s, s * 0.9), Radius.circular(s * 0.22));
  canvas.drawRRect(top, _grad(top.outerRect, [_light(c, 0.28), c],
      begin: Alignment.topCenter, end: Alignment.bottomCenter));
  // Gloss band.
  canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.1, s * 0.05, s * 0.8, s * 0.2),
          Radius.circular(s * 0.1)),
      Paint()..color = Colors.white.withValues(alpha: 0.28));
  final pip = Paint()..color = _on(c);
  final shade = Paint()..color = Colors.black.withValues(alpha: 0.18);
  canvas.save();
  canvas.translate(0, -s * 0.04);
  _pips(s, face, (o, r) {
    canvas.drawCircle(o + Offset(0, r * 0.25), r, shade);
    canvas.drawCircle(o, r, pip);
  });
  canvas.restore();
}

// --- Wood -----------------------------------------------------------------

const _maple = [Color(0xFFF6DFAE), Color(0xFFDDB06F)];
const _woodEdge = Color(0xFF8A5A2B);
const _burnt = Color(0xFF4A2C14);

void _woodInlay(Canvas canvas, double s, Color c, int face) {
  final body = _body(s, 0.16);
  _dropShadow(canvas, body, s);
  canvas.drawRRect(body, _grad(body.outerRect, _maple));
  _grain(canvas, body, s, const Color(0x55A8743D), 3);
  canvas.drawRRect(body.deflate(s * 0.012), _stroke(_woodEdge, s * 0.03));
  final fill = Paint()..color = c;
  final rim = _stroke(_deep(c, 0.45), s * 0.025);
  _pips(s, face, (o, r) {
    canvas.drawCircle(o, r * 1.08, fill);
    canvas.drawCircle(o, r * 1.08, rim);
  });
}

void _woodStained(Canvas canvas, double s, Color c, int face) {
  final body = _body(s, 0.16);
  _dropShadow(canvas, body, s);
  final stain = Color.lerp(c, const Color(0xFF7A4A22), 0.32)!;
  canvas.drawRRect(body, _grad(body.outerRect, [_light(stain, 0.18), _deep(stain, 0.12)]));
  _grain(canvas, body, s, const Color(0x2E000000), 5);
  canvas.drawRRect(body.deflate(s * 0.012), _stroke(_deep(stain, 0.4), s * 0.03));
  final fill = Paint()..color = const Color(0xFFFFF3DC);
  final rim = _stroke(const Color(0x66000000), s * 0.02);
  _pips(s, face, (o, r) {
    canvas.drawCircle(o, r, fill);
    canvas.drawCircle(o, r, rim);
  });
}

void _woodFramed(Canvas canvas, double s, Color c, int face) {
  final body = _body(s, 0.16);
  _dropShadow(canvas, body, s);
  canvas.drawRRect(body, Paint()..color = c);
  final face2 = _body(s, 0.11, inset: s * 0.085);
  canvas.drawRRect(face2, _grad(face2.outerRect, _maple));
  _grain(canvas, face2, s, const Color(0x55A8743D), 7);
  canvas.drawRRect(face2, _stroke(_deep(c, 0.3), s * 0.02));
  final pip = Paint()..color = _burnt;
  _pips(s, face, (o, r) => canvas.drawCircle(o, r * 0.95, pip), scale: 0.95);
}

// --- Neon -----------------------------------------------------------------

const _navy = [Color(0xFF1A2044), Color(0xFF0B0E1E)];

void _neonOutline(Canvas canvas, double s, Color c, int face) {
  final body = _body(s, 0.19);
  final lit = _light(c, 0.25);
  _glowRRect(canvas, body, c, s);
  canvas.drawRRect(body, _grad(body.outerRect, _navy));
  canvas.drawRRect(body.deflate(s * 0.025), _stroke(lit, s * 0.05));
  _pips(s, face, (o, r) {
    canvas.drawCircle(o, r * 1.75, Paint()..color = c.withValues(alpha: 0.22));
    canvas.drawCircle(o, r, Paint()..color = lit);
    canvas.drawCircle(o, r * 0.45, Paint()..color = _light(c, 0.75));
  });
}

void _neonFilled(Canvas canvas, double s, Color c, int face) {
  final body = _body(s, 0.19);
  _glowRRect(canvas, body, c, s);
  canvas.drawRRect(body, _grad(body.outerRect, [_deep(c, 0.3), _deep(c, 0.65)]));
  canvas.drawRRect(body.deflate(s * 0.02), _stroke(_light(c, 0.45), s * 0.035));
  _pips(s, face, (o, r) {
    canvas.drawCircle(o, r * 1.7, Paint()..color = _light(c, 0.3).withValues(alpha: 0.35));
    canvas.drawCircle(o, r, Paint()..color = Colors.white);
  });
}

void _neonRing(Canvas canvas, double s, Color c, int face) {
  // Hollow neon tubes: outline and ring pips, like a sign.
  final body = _body(s, 0.22);
  final lit = _light(c, 0.3);
  canvas.drawRRect(body, _grad(body.outerRect, _navy));
  final inner = body.deflate(s * 0.08);
  _glowRRect(canvas, inner, c, s * 0.6);
  canvas.drawRRect(inner, _stroke(lit, s * 0.045));
  _pips(s, face, (o, r) {
    canvas.drawCircle(o, r * 0.9, _stroke(c.withValues(alpha: 0.3), r * 0.9));
    canvas.drawCircle(o, r * 0.75, _stroke(lit, r * 0.42));
  }, scale: 1.05);
}

// --- Candy ----------------------------------------------------------------

void _candyJelly(Canvas canvas, double s, Color c, int face) {
  final body = _body(s, 0.3);
  _dropShadow(canvas, body, s);
  canvas.drawRRect(body, _grad(body.outerRect, [_light(c, 0.35), c, _deep(c, 0.12)],
      stops: const [0, 0.6, 1]));
  // Big gloss blob + a sparkle.
  canvas.drawOval(Rect.fromLTWH(s * 0.12, s * 0.07, s * 0.5, s * 0.22),
      Paint()..color = Colors.white.withValues(alpha: 0.5));
  canvas.drawCircle(Offset(s * 0.87, s * 0.13), s * 0.035,
      Paint()..color = Colors.white.withValues(alpha: 0.7));
  final shade = Paint()..color = _deep(c, 0.3).withValues(alpha: 0.45);
  final pip = Paint()..color = Colors.white;
  _pips(s, face, (o, r) {
    canvas.drawCircle(o + Offset(0, r * 0.3), r, shade);
    canvas.drawCircle(o, r, pip);
  });
}

void _candyHearts(Canvas canvas, double s, Color c, int face) {
  final body = _body(s, 0.28);
  _dropShadow(canvas, body, s);
  canvas.drawRRect(body, _grad(body.outerRect, [Colors.white, _light(c, 0.6)]));
  canvas.drawRRect(body.deflate(s * 0.03), _stroke(c, s * 0.06));
  final pip = Paint()..color = _deep(c, 0.08);
  _pips(s, face, (o, r) => canvas.drawPath(_heart(o, face == 1 ? r * 1.9 : r * 1.15), pip));
}

void _candyStriped(Canvas canvas, double s, Color c, int face) {
  final body = _body(s, 0.28);
  _dropShadow(canvas, body, s);
  canvas.drawRRect(body, Paint()..color = _light(c, 0.1));
  canvas.save();
  canvas.clipRRect(body);
  final stripe = Paint()
    ..color = Colors.white.withValues(alpha: 0.3)
    ..strokeWidth = s * 0.09;
  for (var x = -s; x < s * 2; x += s * 0.24) {
    canvas.drawLine(Offset(x, s), Offset(x + s, 0), stripe);
  }
  canvas.restore();
  canvas.drawRRect(body.deflate(s * 0.015), _stroke(_deep(c, 0.15), s * 0.03));
  final pip = Paint()..color = Colors.white;
  final rim = _stroke(_deep(c, 0.3), s * 0.025);
  _pips(s, face, (o, r) {
    canvas.drawCircle(o, r * 1.1, pip);
    canvas.drawCircle(o, r * 1.1, rim);
  });
}

// --- Ocean ----------------------------------------------------------------

void _oceanGlass(Canvas canvas, double s, Color c, int face) {
  final body = _body(s, 0.22);
  _dropShadow(canvas, body, s);
  final sea = Color.lerp(c, const Color(0xFF2BB3C0), 0.1)!;
  canvas.drawRRect(body, _grad(body.outerRect, [_light(sea, 0.45), sea, _deep(sea, 0.12)],
      begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.55, 1]));
  canvas.save();
  canvas.clipRRect(body);
  final wave = Path()..moveTo(0, s * 0.82);
  for (var x = 0.0; x <= s; x += s / 16) {
    wave.lineTo(x, s * 0.82 + math.sin(x / s * math.pi * 3) * s * 0.035);
  }
  wave
    ..lineTo(s, s)
    ..lineTo(0, s)
    ..close();
  canvas.drawPath(wave, Paint()..color = Colors.white.withValues(alpha: 0.22));
  canvas.restore();
  canvas.drawRRect(body.deflate(s * 0.03), _stroke(Colors.white.withValues(alpha: 0.55), s * 0.035));
  final pip = Paint()..color = Colors.white;
  _pips(s, face, (o, r) => canvas.drawCircle(o, r, pip));
}

void _oceanPearl(Canvas canvas, double s, Color c, int face) {
  final body = _body(s, 0.22);
  _dropShadow(canvas, body, s);
  canvas.drawRRect(
      body,
      _grad(body.outerRect,
          const [Color(0xFFFFFFFF), Color(0xFFE2F3F7), Color(0xFFF4E6EF)],
          stops: const [0, 0.55, 1]));
  canvas.drawRRect(body.deflate(s * 0.035), _stroke(c, s * 0.06));
  final pip = Paint()..color = c;
  final shine = Paint()..color = Colors.white.withValues(alpha: 0.6);
  _pips(s, face, (o, r) {
    canvas.drawCircle(o, r * 1.05, pip);
    canvas.drawCircle(o - Offset(r * 0.35, r * 0.35), r * 0.3, shine);
  });
}

void _oceanBubbles(Canvas canvas, double s, Color c, int face) {
  final body = _body(s, 0.22);
  _dropShadow(canvas, body, s);
  canvas.drawRRect(body, _grad(body.outerRect, [_light(c, 0.25), c, _deep(c, 0.12)],
      begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.55, 1]));
  canvas.drawRRect(body.deflate(s * 0.02), _stroke(_deep(c, 0.25), s * 0.03));
  _pips(s, face, (o, r) {
    canvas.drawCircle(o, r * 1.1, Paint()..color = Colors.white.withValues(alpha: 0.35));
    canvas.drawCircle(o, r * 1.1, _stroke(Colors.white, r * 0.32));
    canvas.drawCircle(o - Offset(r * 0.4, r * 0.4), r * 0.26, Paint()..color = Colors.white);
  }, scale: 1.05);
}

// ---------------------------------------------------------------------------
// Sheets
// ---------------------------------------------------------------------------

class _Theme {
  final String file;
  final String title;
  final BoardSkin skin;
  final Brightness chrome;
  final List<_Look> looks;
  const _Theme(this.file, this.title, this.skin, this.chrome, this.looks);
}

const _classicLooks = [
  _Look('A', 'Glossy (today)', 'player colour face, white pips', _classicGlossy),
  _Look('B', 'Ivory', 'white die, coloured border + pips', _classicIvory),
  _Look('C', 'Bevel', 'chunky 3D die with a gloss band', _classicBevel),
];

final _themes = [
  const _Theme('1_classic', 'Classic', BoardSkin.classic, Brightness.light, _classicLooks),
  const _Theme('2_classic_night', 'Classic (dark mode)', BoardSkin.classicNight,
      Brightness.dark, _classicLooks),
  const _Theme('3_wood', 'Wood', BoardSkin.wood, Brightness.light, [
    _Look('A', 'Maple inlay', 'maple die, pips inlaid in player colour', _woodInlay),
    _Look('B', 'Stained', 'wood stained the player colour, cream pips', _woodStained),
    _Look('C', 'Framed', 'maple face, burnt pips, player-colour frame', _woodFramed),
  ]),
  const _Theme('4_neon', 'Neon', BoardSkin.neon, Brightness.dark, [
    _Look('A', 'Outline', 'navy die, glowing colour edge + pips', _neonOutline),
    _Look('B', 'Lit', 'deep colour die, white-hot pips', _neonFilled),
    _Look('C', 'Tubes', 'hollow neon-sign rings', _neonRing),
  ]),
  const _Theme('5_candy', 'Candy', BoardSkin.candy, Brightness.light, [
    _Look('A', 'Jelly', 'glossy gummy die, white pips', _candyJelly),
    _Look('B', 'Hearts', 'pastel die, heart pips', _candyHearts),
    _Look('C', 'Striped', 'candy-stripe die, white pips', _candyStriped),
  ]),
  const _Theme('6_ocean', 'Ocean', BoardSkin.ocean, Brightness.light, [
    _Look('A', 'Sea glass', 'sea-tinted glass with a wave', _oceanGlass),
    _Look('B', 'Pearl', 'pearly die, coloured border + pips', _oceanPearl),
    _Look('C', 'Bubbles', 'colour die, bubble pips', _oceanBubbles),
  ]),
];

class _DiePaint extends CustomPainter {
  final _Look look;
  final Color color;
  final int face;
  _DiePaint(this.look, this.color, this.face);
  @override
  void paint(Canvas canvas, Size size) =>
      look.paint(canvas, size.width, color, face);
  @override
  bool shouldRepaint(_DiePaint old) => true;
}

Widget _die(_Look look, Color c, int face, double size) =>
    CustomPaint(size: Size.square(size), painter: _DiePaint(look, c, face));

class _Sheet extends StatelessWidget {
  final _Theme theme;
  const _Sheet(this.theme);

  @override
  Widget build(BuildContext context) {
    final palette =
        theme.chrome == Brightness.dark ? AppPalette.dark : AppPalette.light;
    final skin = theme.skin;
    final top = skin.tableTop ?? palette.paper;
    final bottom = skin.tableBottom ?? palette.paperDeep;
    TextStyle text(double size, {FontWeight w = FontWeight.w600, Color? color}) =>
        TextStyle(
            fontFamily: AppTextStyles.fontFamily,
            fontSize: size,
            fontWeight: w,
            color: color ?? palette.ink);
    final tones = [for (final p in _players) skin.tonePlayer(p)];
    return Container(
      width: 440,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [top, bottom]),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${theme.title} theme: dice', style: text(20, w: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('Row 1: Ludo card size (38) on each player\'s active card. '
              'Row 2: faces at the S&L dock size (54); the first is the blank "not rolled yet" face.',
              style: text(11, w: FontWeight.w400, color: palette.inkSoft)),
          for (final look in theme.looks) ...[
            const SizedBox(height: 14),
            Text.rich(
              TextSpan(children: [
                TextSpan(text: '${look.code}  ${look.name}', style: text(15, w: FontWeight.w800)),
                TextSpan(text: '   ${look.note}', style: text(11, w: FontWeight.w400, color: palette.inkSoft)),
              ]),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var i = 0; i < 4; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      height: 56,
                      decoration: BoxDecoration(
                        color: Color.lerp(palette.surface, tones[i], 0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: tones[i], width: 2),
                      ),
                      alignment: Alignment.center,
                      child: _die(look, tones[i], 6 - i, 38),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var f = 0; f <= 6; f++)
                  _die(look, tones[f % 4], f, 50),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Harness
// ---------------------------------------------------------------------------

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
}

void main() {
  autoUpdateGoldenFiles = true;
  setUpAll(_loadFonts);

  for (final theme in _themes) {
    testWidgets('dice skins ${theme.file}', (tester) async {
      tester.view.physicalSize = const Size(440, 1000) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(key: key, child: _Sheet(theme)),
        ),
      ));
      await expectLater(
          find.byKey(key),
          matchesGoldenFile(
              '../../screenshots/mockups/dice_skins/${theme.file}.png'));
    });
  }
}

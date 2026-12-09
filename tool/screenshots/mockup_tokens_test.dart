// F2 review renders: token styles + "ready to move" highlights.
//
//   flutter test tool/screenshots/mockup_tokens_test.dart
//   sh tool/screenshots/make_token_demos.sh
//
// 1. Highlights (built in lib/): an animated close-up of all six, and an
//    animated grid of every board theme on the REAL Ludo board with its own
//    default highlight. Frames → screenshots/mockups/tokens/anim/*, joined
//    into MP4 + GIF by make_token_demos.sh.
// 2. Token styles: CANDIDATES drawn only here (not in lib/ until picked), each
//    on a close-up sheet and on the REAL Ludo and Snakes & Ladders screens via
//    `TokenSkin(style: ...)`. Stills → screenshots/mockups/tokens/styles/,
//    sheets via make_skin_sheets.py.
// ignore_for_file: invalid_use_of_visible_for_testing_member, avoid_print
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ludo_snake_ladder/core/dice.dart';
import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/cosmetics/cosmetic_catalog.dart';
import 'package:ludo_snake_ladder/cosmetics/token_piece.dart';
import 'package:ludo_snake_ladder/cosmetics/token_skin.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_board.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_models.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_game.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/theme/board_skin.dart';

// ---------------------------------------------------------------------------
// Token-style candidates (mockup only)
// ---------------------------------------------------------------------------

Color _deep(Color c, double t) => Color.lerp(c, Colors.black, t)!;
Color _light(Color c, double t) => Color.lerp(c, Colors.white, t)!;

/// Draws a style with a painter, sized to [size] on Ludo, or filling the box
/// on Snakes & Ladders (as the real boards expect).
abstract class _PaintedStyle extends TokenStyle {
  const _PaintedStyle();

  void paint(Canvas canvas, Size size, Color color);

  @override
  Widget buildDisc(Color color, double size, TokenBoard board) {
    final painted = CustomPaint(painter: _StylePainter(this, color));
    return board == TokenBoard.ludo
        ? SizedBox(width: size, height: size, child: painted)
        : SizedBox.expand(child: painted);
  }
}

class _StylePainter extends CustomPainter {
  final _PaintedStyle style;
  final Color color;
  _StylePainter(this.style, this.color);
  @override
  void paint(Canvas canvas, Size size) => style.paint(canvas, size, color);
  @override
  bool shouldRepaint(_StylePainter old) =>
      old.style != style || old.color != color;
}

void _star(Canvas canvas, Offset c, double r, Paint paint, {double inner = 0.45}) {
  final path = Path();
  for (var i = 0; i < 10; i++) {
    final rr = i.isEven ? r : r * inner;
    final a = -math.pi / 2 + i * math.pi / 5;
    final p = c + Offset(math.cos(a), math.sin(a)) * rr;
    i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
  }
  canvas.drawPath(path..close(), paint);
}

/// B: flat colour, thick white rim, flat star. Clean and modern.
class _FlatStyle extends _PaintedStyle {
  const _FlatStyle();
  @override
  void paint(Canvas canvas, Size size, Color color) {
    final c = size.center(Offset.zero), r = size.width / 2;
    canvas.drawCircle(c, r, Paint()..color = Colors.white);
    canvas.drawCircle(c, r * 0.8, Paint()..color = color);
    _star(canvas, c, r * 0.5, Paint()..color = Colors.white);
    canvas.drawCircle(
        c,
        r - 0.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = _deep(color, 0.3).withValues(alpha: 0.6));
  }
}

/// C: a standing pawn (pin) like the Ludo app pieces: a round head on a
/// tapering body, a white eye in the head.
class _PawnStyle extends _PaintedStyle {
  const _PawnStyle();
  @override
  void paint(Canvas canvas, Size size, Color color) {
    final w = size.width;
    final cx = w / 2;
    final head = Offset(cx, w * 0.36);
    final hr = w * 0.33;
    // Base shadow.
    canvas.drawOval(
        Rect.fromCenter(center: Offset(cx, w * 0.93), width: w * 0.6, height: w * 0.14),
        Paint()..color = const Color(0x33000000));
    final body = Path()
      ..moveTo(cx, w * 0.95)
      ..quadraticBezierTo(cx - w * 0.16, w * 0.72, cx - hr * 0.92, head.dy + hr * 0.35)
      ..arcTo(Rect.fromCircle(center: head, radius: hr), math.pi * 0.85,
          math.pi * 1.3, false)
      ..quadraticBezierTo(cx + w * 0.16, w * 0.72, cx, w * 0.95)
      ..close();
    final rect = Offset.zero & size;
    canvas.drawPath(
        body,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_light(color, 0.35), color, _deep(color, 0.3)],
            stops: const [0, 0.5, 1],
          ).createShader(rect));
    canvas.drawPath(
        body,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.045
          ..color = Colors.white);
    canvas.drawCircle(head, hr * 0.42, Paint()..color = Colors.white);
    canvas.drawCircle(head, hr * 0.2, Paint()..color = _deep(color, 0.2));
  }
}

/// D: a cut gem: an octagon with light and dark facets.
class _GemStyle extends _PaintedStyle {
  const _GemStyle();
  @override
  void paint(Canvas canvas, Size size, Color color) {
    final c = size.center(Offset.zero), r = size.width / 2;
    List<Offset> ring(double rad) => [
          for (var i = 0; i < 8; i++)
            c + Offset(math.cos(math.pi / 8 + i * math.pi / 4),
                    math.sin(math.pi / 8 + i * math.pi / 4)) *
                rad
        ];
    final outer = ring(r * 0.98), inner = ring(r * 0.55);
    canvas.drawPath(Path()..addPolygon(outer, true), Paint()..color = Colors.white);
    final o2 = ring(r * 0.86);
    for (var i = 0; i < 8; i++) {
      final j = (i + 1) % 8;
      // Light from the top-left: facets facing it are lighter.
      final mid = (math.pi / 8 + (i + 0.5) * math.pi / 4);
      final lit = (math.cos(mid - math.pi * 1.25) + 1) / 2;
      canvas.drawPath(
          Path()..addPolygon([o2[i], o2[j], inner[j], inner[i]], true),
          Paint()..color = Color.lerp(_deep(color, 0.3), _light(color, 0.35), lit)!);
    }
    canvas.drawPath(Path()..addPolygon(inner, true), Paint()..color = color);
    canvas.drawPath(Path()..addPolygon(inner, true),
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.4, -0.5),
            colors: [Colors.white.withValues(alpha: 0.6), Colors.white.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: c, radius: r * 0.55)));
  }
}

/// E: a poker chip: rim notches and a dashed inner ring.
class _ChipStyle extends _PaintedStyle {
  const _ChipStyle();
  @override
  void paint(Canvas canvas, Size size, Color color) {
    final c = size.center(Offset.zero), r = size.width / 2;
    canvas.drawCircle(c, r, Paint()..color = color);
    final notch = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.24
      ..color = Colors.white;
    const n = 6, seg = 2 * math.pi / n;
    for (var i = 0; i < n; i++) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: r * 0.88), i * seg,
          seg * 0.38, false, notch);
    }
    canvas.drawCircle(c, r * 0.6, Paint()..color = _deep(color, 0.12));
    final dash = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.06
      ..color = Colors.white.withValues(alpha: 0.85);
    const d = 12, ds = 2 * math.pi / d;
    for (var i = 0; i < d; i++) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: r * 0.6), i * ds,
          ds * 0.5, false, dash);
    }
    _star(canvas, c, r * 0.32, Paint()..color = Colors.white);
    canvas.drawCircle(
        c,
        r - 0.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = _deep(color, 0.35));
  }
}

/// F: a ring (donut) with a white centre dot: light and airy.
class _RingStyle extends _PaintedStyle {
  const _RingStyle();
  @override
  void paint(Canvas canvas, Size size, Color color) {
    final c = size.center(Offset.zero), r = size.width / 2;
    canvas.drawCircle(c, r, Paint()..color = Colors.white);
    canvas.drawCircle(
        c,
        r * 0.66,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.46
          ..shader = SweepGradient(
            colors: [_light(color, 0.2), _deep(color, 0.2), _light(color, 0.2)],
          ).createShader(Rect.fromCircle(center: c, radius: r)));
    canvas.drawCircle(c, r * 0.2, Paint()..color = _deep(color, 0.3));
  }
}

/// G: a friendly face: big eyes and a smile on a glossy disc.
class _FaceStyle extends _PaintedStyle {
  const _FaceStyle();
  @override
  void paint(Canvas canvas, Size size, Color color) {
    final c = size.center(Offset.zero), r = size.width / 2;
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.35, -0.4),
            radius: 0.95,
            colors: [_light(color, 0.5), color, _deep(color, 0.28)],
            stops: const [0, 0.55, 1],
          ).createShader(rect));
    canvas.drawCircle(
        c,
        r * 0.94,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.12
          ..color = Colors.white);
    final eye = Paint()..color = Colors.white;
    final pupil = Paint()..color = const Color(0xFF2A2420);
    for (final dx in [-0.3, 0.3]) {
      final e = c + Offset(r * dx, -r * 0.12);
      canvas.drawCircle(e, r * 0.2, eye);
      canvas.drawCircle(e + Offset(r * 0.04, r * 0.03), r * 0.1, pupil);
    }
    canvas.drawArc(
        Rect.fromCenter(center: c + Offset(0, r * 0.18), width: r * 0.7, height: r * 0.5),
        0.2,
        math.pi - 0.4,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = r * 0.1
          ..color = const Color(0xFF2A2420));
  }
}

/// H: neon: a dark disc with a bright colour tube and a glowing star
/// (glow from stacked translucent strokes, no blur).
class _NeonStyle extends _PaintedStyle {
  const _NeonStyle();
  @override
  void paint(Canvas canvas, Size size, Color color) {
    final c = size.center(Offset.zero), r = size.width / 2;
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF14142A));
    final tube = _light(color, 0.25);
    for (final (w, a) in [(0.34, 0.18), (0.22, 0.35), (0.12, 1.0)]) {
      canvas.drawCircle(
          c,
          r * 0.78,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * w
            ..color = tube.withValues(alpha: a));
    }
    canvas.drawCircle(
        c,
        r * 0.78,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.04
          ..color = Colors.white.withValues(alpha: 0.9));
    _star(canvas, c, r * 0.42, Paint()..color = tube.withValues(alpha: 0.35));
    _star(canvas, c, r * 0.34, Paint()..color = _light(color, 0.55));
  }
}

final _styles = <(String, String, TokenStyle)>[
  ('A', 'Classic', TokenStyle.classic),
  ('B', 'Flat', const _FlatStyle()),
  ('C', 'Pawn', const _PawnStyle()),
  ('D', 'Gem', const _GemStyle()),
  ('E', 'Chip', const _ChipStyle()),
  ('F', 'Ring', const _RingStyle()),
  ('G', 'Face', const _FaceStyle()),
  ('H', 'Neon', const _NeonStyle()),
];

String _slug(String name) =>
    name.toLowerCase().replaceAll(RegExp(r'[^a-z]+'), '_').replaceAll(RegExp(r'_$'), '');

// ---------------------------------------------------------------------------
// Fixtures (same mid-game boards as screenshots_test.dart)
// ---------------------------------------------------------------------------

const _players4 = [
  Player(id: 'p0', name: 'Asha', color: AppColors.playerRed),
  Player(id: 'p1', name: 'Ben', color: AppColors.playerGreen),
  Player(id: 'p2', name: 'Chen', color: AppColors.playerAmber),
  Player(id: 'p3', name: 'Bot 4', color: AppColors.playerBlue, isBot: true),
];

LudoGame _ludoMidGame({Dice? dice}) {
  final game = LudoGame(_players4, dice: dice);
  final t = game.tokens;
  t['p0']![0].steps = 14;
  t['p0']![1].steps = 33;
  t['p0']![2].steps = 57;
  t['p1']![0].steps = 8;
  t['p1']![1].steps = 54;
  t['p2']![0].steps = 22;
  t['p3']![0].steps = 41;
  t['p3']![1].steps = 3;
  game.currentPlayerIndex = 0;
  game.lastRoll = 0;
  return game;
}

/// Red has rolled a 6: a yard token and one on the track near red's corner
/// are movable (both inside the zoomed window of [_ThemePairings]).
LudoGame _ludoPickGame() {
  final game = _ludoMidGame()..lastRoll = 6;
  final red = game.tokens['p0']!;
  red[0].steps = 4;
  game.movableTokens = [red[0], red[3]];
  return game;
}

int _seedForFirstRoll(int face) {
  for (var s = 0; s < 100000; s++) {
    if (Dice(seed: s).roll() == face) return s;
  }
  throw StateError('no seed rolls a $face first');
}

SnakeLadderGame _snlMidGame() {
  final game = SnakeLadderGame(_players4, layout: BoardLayout.classic());
  game.positions['p0'] = 37;
  game.positions['p1'] = 62;
  game.positions['p2'] = 18;
  game.positions['p3'] = 37; // shares a cell with Asha (shows the fan-out)
  game.lastRoll = 5;
  return game;
}

// ---------------------------------------------------------------------------
// Review widgets
// ---------------------------------------------------------------------------

Widget _label(String text, Color ink, {double size = 15}) => Text(text,
    textAlign: TextAlign.center,
    style: TextStyle(
        fontFamily: AppTextStyles.fontFamily,
        fontSize: size,
        fontWeight: FontWeight.w800,
        color: ink));

/// A strip of board cells in [skin]'s track colours.
class _Cells extends StatelessWidget {
  final BoardSkin skin;
  final double cell;
  final int cols, rows;
  final Widget child;
  const _Cells(this.skin, this.cell, this.cols, this.rows, this.child);
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: cell * cols,
          height: cell * rows,
          child: CustomPaint(
              painter: _CellsPainter(skin, cell), child: child),
        ),
      );
}

class _CellsPainter extends CustomPainter {
  final BoardSkin skin;
  final double cell;
  _CellsPainter(this.skin, this.cell);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = skin.ludoTrack);
    final line = Paint()
      ..color = skin.ludoLine
      ..style = PaintingStyle.stroke;
    for (var x = 0.0; x < size.width; x += cell) {
      for (var y = 0.0; y < size.height; y += cell) {
        canvas.drawRect(Rect.fromLTWH(x, y, cell, cell), line);
      }
    }
  }

  @override
  bool shouldRepaint(_CellsPainter old) => false;
}

/// Animated close-up: each highlight on a movable red token next to a still
/// blue one, big.
class _HighlightCloseUp extends StatelessWidget {
  const _HighlightCloseUp();
  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    const cell = 44.0;
    Widget tile(HighlightItem item) {
      const disc = cell * 0.72;
      const box = disc * 1.34;
      return Container(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 6),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.surfaceLine),
        ),
        child: Column(children: [
          _Cells(
            BoardSkin.classic,
            cell,
            3,
            3,
            Stack(clipBehavior: Clip.none, children: [
              Positioned(
                left: cell * 0.5 - disc / 2,
                top: cell * 2.5 - disc / 2,
                width: disc,
                height: disc,
                child: TokenPiece(color: LudoColor.blue.color, discSize: disc),
              ),
              Positioned(
                left: cell * 1.5 - box / 2,
                top: cell * 1.5 - box / 2,
                width: box,
                height: box,
                child: TokenPiece(
                  color: LudoColor.red.color,
                  discSize: disc,
                  movable: true,
                  highlight: item.highlight,
                ),
              ),
            ]),
          ),
          const SizedBox(height: 10),
          _label(item.name, palette.ink),
          const SizedBox(height: 2),
          Text(
            [
              for (final b in CosmeticCatalog.boards)
                if (b.highlightId == item.id) b.name
            ].join(', ').let((s) => s.isEmpty ? 'no theme yet' : 'default for $s'),
            style: TextStyle(
                fontFamily: AppTextStyles.fontFamily,
                fontSize: 12,
                color: palette.inkSoft),
          ),
        ]),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Ready-to-move highlights')),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
        child: GridView.count(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.76,
          physics: const NeverScrollableScrollPhysics(),
          children: [for (final h in CosmeticCatalog.highlights) tile(h)],
        ),
      ),
    );
  }
}

extension<T> on T {
  R let<R>(R Function(T) f) => f(this);
}

/// Animated grid: every board theme on the real Ludo board, red to move, with
/// the theme's own highlight.
class _ThemePairings extends StatelessWidget {
  final LudoGame game;
  const _ThemePairings(this.game);
  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final entries = [
      for (final b in CosmeticCatalog.boards)
        (b.name, b.skin, CosmeticCatalog.highlight(b.highlightId)),
      (
        'Classic Night',
        BoardSkin.classicNight,
        CosmeticCatalog.highlight(CosmeticCatalog.board('classic').highlightId)
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Each theme with its own highlight')),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        child: GridView.count(
          crossAxisCount: 2,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 0.86,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final (name, skin, highlight) in entries)
              Column(children: [
                _label('$name · ${highlight.name}', palette.ink, size: 13),
                const SizedBox(height: 4),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          skin.tableTop ?? palette.paper,
                          skin.tableBottom ?? palette.paperDeep,
                        ],
                      ),
                    ),
                    child: Theme(
                      data: AppTheme.build(Brightness.light,
                          skin: skin,
                          tokens: TokenSkin(highlight: highlight.highlight)),
                      // Red's corner of the board at real phone scale (the
                      // whole board would be ~1.5x bigger than this tile).
                      child: LayoutBuilder(builder: (context, box) {
                        final side = math.min(box.maxWidth, box.maxHeight);
                        return Center(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: SizedBox.square(
                              dimension: side,
                              child: OverflowBox(
                                alignment: Alignment.topLeft,
                                minWidth: side * 2,
                                maxWidth: side * 2,
                                minHeight: side * 2,
                                maxHeight: side * 2,
                                child: LudoBoard(
                                    game: game, onTokenTap: (_) {}),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              ]),
          ],
        ),
      ),
    );
  }
}

/// Close-up of one token style: the four colours big on Classic and Neon
/// track, a movable (lifted) one, and the small Snakes & Ladders size.
class _StyleCloseUp extends StatelessWidget {
  const _StyleCloseUp();
  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    const colours = [LudoColor.red, LudoColor.green, LudoColor.yellow, LudoColor.blue];
    Widget row(String code, String name, TokenStyle style) {
      Widget strip(BoardSkin skin) {
        const cell = 38.0, disc = cell * 0.72;
        return _Cells(
          skin,
          cell,
          5,
          1,
          Stack(clipBehavior: Clip.none, children: [
            for (var i = 0; i < 4; i++)
              Positioned(
                left: cell * (i + 0.5) - disc / 2,
                top: cell * 0.5 - disc / 2,
                width: disc,
                height: disc,
                child: TokenPiece(
                    color: colours[i].color, discSize: disc, style: style),
              ),
            Positioned(
              left: cell * 4.5 - disc * 0.67,
              top: cell * 0.5 - disc * 0.67,
              width: disc * 1.34,
              height: disc * 1.34,
              child: TokenPiece(
                  color: LudoColor.red.color,
                  discSize: disc,
                  movable: true,
                  style: style,
                  highlight: TokenHighlight.lift),
            ),
          ]),
        );
      }

      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          SizedBox(
            width: 60,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _label(code, palette.ink, size: 18),
              Text(name,
                  style: TextStyle(
                      fontFamily: AppTextStyles.fontFamily,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: palette.inkSoft)),
            ]),
          ),
          strip(BoardSkin.classic),
          const SizedBox(width: 6),
          // The S&L size (0.6 of a 31dp cell) on a wood cell.
          Container(
            width: 40,
            height: 40,
            color: BoardSkin.classic.snlCellLight,
            alignment: Alignment.center,
            child: SizedBox(
              width: 19,
              height: 19,
              child: style.buildDisc(LudoColor.blue.color, 19, TokenBoard.snakes),
            ),
          ),
        ]),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Token style candidates')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        physics: const NeverScrollableScrollPhysics(),
        children: [for (final (c, n, s) in _styles) row(c, n, s)],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Surface, fonts, capture
// ---------------------------------------------------------------------------

const double _dpr = 2.0;
const Size _phone = Size(360, 800);
const double _fps = 25;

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
  for (final family in ['Roboto', 'Segoe UI', 'sans-serif', 'Arial']) {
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

void _phoneSurface(WidgetTester tester) {
  tester.view.physicalSize = _phone * _dpr;
  tester.view.devicePixelRatio = _dpr;
  const pad = FakeViewPadding(top: 24 * _dpr, bottom: 16 * _dpr);
  tester.view.padding = pad;
  tester.view.viewPadding = pad;
  addTearDown(tester.view.reset);
}

Widget _app(GlobalKey key, Widget home,
        {BoardSkin skin = BoardSkin.classic,
        TokenSkin tokens = TokenSkin.standard}) =>
    RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(Brightness.light, skin: skin, tokens: tokens),
        home: home,
      ),
    );

/// Renders [seconds] of [home] at 25 fps into numbered PNGs in [dir].
Future<void> _frames(
    WidgetTester tester, Widget home, String dir, double seconds) async {
  final out = Directory('${Directory.current.path}/screenshots/mockups/tokens/anim/$dir')
    ..createSync(recursive: true);
  for (final f in out.listSync().whereType<File>()) {
    if (f.path.endsWith('.png')) f.deleteSync();
  }
  final key = GlobalKey();
  await tester.pumpWidget(_app(key, home));
  await tester.pump(const Duration(milliseconds: 400)); // highlights ease in
  final frames = (seconds * _fps).round();
  for (var i = 0; i < frames; i++) {
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1.5);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      File('${out.path}/f_${i.toString().padLeft(3, '0')}.png')
          .writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    await tester.pump(Duration(microseconds: (1e6 / _fps).round()));
  }
  print('$dir: $frames frames → ${out.path}');
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  autoUpdateGoldenFiles = true;
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // 1. Highlights, animated.
  testWidgets('highlight close-up frames', (tester) async {
    debugDisableShadows = false;
    try {
      _phoneSurface(tester);
      // 3.2 s covers whole loops of every highlight (Dashed: one turn).
      await _frames(tester, const _HighlightCloseUp(), 'highlights', 3.2);
    } finally {
      debugDisableShadows = true;
    }
  });

  testWidgets('theme pairing frames', (tester) async {
    debugDisableShadows = false;
    try {
      _phoneSurface(tester);
      await _frames(tester, _ThemePairings(_ludoPickGame()), 'themes', 3.2);
    } finally {
      debugDisableShadows = true;
    }
  });

  // 2. Token-style candidates: close-up sheet + real screens.
  testWidgets('token style close-up', (tester) async {
    debugDisableShadows = false;
    try {
      _phoneSurface(tester);
      final key = GlobalKey();
      await tester.pumpWidget(_app(key, const _StyleCloseUp()));
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(find.byKey(key),
          matchesGoldenFile('../../screenshots/mockups/tokens/styles_closeup.png'));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    } finally {
      debugDisableShadows = true;
    }
  });

  for (final (code, name, style) in _styles) {
    for (final game in ['ludo', 'snakes']) {
      testWidgets('style $code $game', (tester) async {
        debugDisableShadows = false;
        try {
          _phoneSurface(tester);
          final key = GlobalKey();
          final screen = game == 'ludo'
              ? LudoScreen(
                  players: _players4,
                  existingGame:
                      _ludoMidGame(dice: Dice(seed: _seedForFirstRoll(6))))
              : SnakeLadderScreen(
                  players: _players4, existingGame: _snlMidGame());
          await tester.pumpWidget(
              _app(key, screen, tokens: TokenSkin(style: style)));
          await tester.pump();
          if (game == 'ludo') {
            // Roll the 6 so red's movable tokens show their highlight.
            await tester.tap(find.byKey(const ValueKey('dice-tap')));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 1000));
            await tester.pump(const Duration(milliseconds: 500));
          } else {
            await tester.pump(const Duration(milliseconds: 700));
          }
          await expectLater(
            find.byKey(key),
            matchesGoldenFile('../../screenshots/mockups/tokens/styles/'
                '${code}_${_slug(name)}_$game.png'),
          );
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 1));
        } finally {
          debugDisableShadows = true;
        }
      });
    }
  }
}

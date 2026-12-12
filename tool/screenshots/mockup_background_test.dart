// Ludo screen background + header actions (round 2 of the layout mockups).
//
//   flutter test tool/screenshots/mockup_background_test.dart
//
// Mockup only (nothing in lib/ changes). Picks from round 1: the slack above
// and below the board feels empty mainly because the page has no background.
// So: a backdrop behind the whole screen, a slim header with back, "Ludo",
// Help and ONE Settings gear (sound, music, vibration in a sheet), the stack
// pinned under the ad, tall cards, and a thin "last move" tray at the foot.
//
// Output: screenshots/mockups/background/
//   backgrounds_800.png   five backdrops at 360×800 + the settings sheet
//   backgrounds_915.png   the same at 412×915
//   backgrounds_dark.png  three of them on Classic Night
//
// Backdrops:
//   A · Vignette .... warm radial shade, paper → deeper paper (plain, calm)
//   B · Lattice ..... A + faint diamond lattice and dots
//   C · Table ....... a wood tabletop (gradient + grain), board sits on it
//   D · Doodles ..... A + scattered faint Ludo motifs (stars, pips, rings)
//   E · Watermark ... A + one big faint Ludo cross behind the board
// ignore_for_file: invalid_use_of_visible_for_testing_member, avoid_print
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/cosmetics/cosmetic_catalog.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_board.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_models.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/ad_banner_slot.dart';
import 'package:ludo_snake_ladder/widgets/dice_widget.dart';

// ---------------------------------------------------------------------------
// Fixtures
// ---------------------------------------------------------------------------

const _players4 = [
  Player(id: 'p0', name: 'Asha', color: AppColors.playerRed),
  Player(id: 'p1', name: 'Ben', color: AppColors.playerGreen),
  Player(id: 'p2', name: 'Chen', color: AppColors.playerAmber),
  Player(id: 'p3', name: 'Bot 4', color: AppColors.playerBlue, isBot: true),
];

LudoGame _midGame() {
  final game = LudoGame(_players4);
  final t = game.tokens;
  t['p0']![0].steps = 14;
  t['p0']![1].steps = 33;
  t['p0']![2].steps = 57; // home
  t['p1']![0].steps = 8;
  t['p1']![1].steps = 54; // home stretch
  t['p2']![0].steps = 22;
  t['p3']![0].steps = 41;
  t['p3']![1].steps = 3;
  game.currentPlayerIndex = 0;
  game.lastRoll = 4;
  return game;
}

ThemeData _theme(Brightness b) {
  final item = CosmeticCatalog.board('classic');
  return AppTheme.build(b,
      skin: item.skinFor(b), tokens: item.tokenSkin, dice: item.diceSkin);
}

class _Seat {
  final Color tint;
  final String name;
  final bool bot;
  final int home;
  final int out;
  final int captures;
  const _Seat(this.tint, this.name,
      {this.bot = false,
      required this.home,
      required this.out,
      required this.captures});
}

const _seats = {
  LudoColor.red: _Seat(AppColors.playerRed, 'Asha',
      home: 1, out: 2, captures: 2),
  LudoColor.green: _Seat(AppColors.playerGreen, 'Ben',
      home: 0, out: 2, captures: 1),
  LudoColor.blue: _Seat(AppColors.playerBlue, 'Bot 4',
      bot: true, home: 0, out: 2, captures: 0),
  LudoColor.yellow: _Seat(AppColors.playerAmber, 'Chen',
      home: 0, out: 1, captures: 1),
};

// ---------------------------------------------------------------------------
// Backdrops
// ---------------------------------------------------------------------------

enum _Bg {
  vignette,
  lattice,
  table,
  doodles,
  watermark,
  // Round 3: more in the wood + doodle families.
  walnut,
  maple,
  felt,
  doodlesDense,
  doodlesColor,
  doodlesWood,
  doodlesBig,
  constellation,
  chalk,
}

const _title = {
  _Bg.vignette: 'A · Vignette',
  _Bg.lattice: 'B · Lattice',
  _Bg.table: 'C · Wood table',
  _Bg.doodles: 'D · Doodles',
  _Bg.watermark: 'E · Watermark',
  _Bg.walnut: 'F · Walnut',
  _Bg.maple: 'G · Maple planks',
  _Bg.felt: 'H · Green felt',
  _Bg.doodlesDense: 'I · Doodles, dense',
  _Bg.doodlesColor: 'J · Doodles, colour',
  _Bg.doodlesWood: 'K · Doodles on wood',
  _Bg.doodlesBig: 'L · Doodles, big + sparse',
  _Bg.constellation: 'M · Constellation',
  _Bg.chalk: 'N · Chalk doodles',
};
const _sub = {
  _Bg.vignette: 'warm radial shade, paper to deeper paper',
  _Bg.lattice: 'vignette + faint diamond lattice and dots',
  _Bg.table: 'light oak: gradient + grain; board sits on it',
  _Bg.doodles: 'vignette + scattered faint stars, pips and rings',
  _Bg.watermark: 'vignette + one big faint Ludo cross behind the board',
  _Bg.walnut: 'darker wood, stronger grain, warm vignette',
  _Bg.maple: 'pale planks with seams and knots',
  _Bg.felt: 'casino-table felt with a soft centre light',
  _Bg.doodlesDense: 'the motifs packed tighter, a touch darker',
  _Bg.doodlesColor: 'motifs tinted in the four player colours',
  _Bg.doodlesWood: 'ink doodles over the light oak table',
  _Bg.doodlesBig: 'a few large motifs, randomly placed and tilted',
  _Bg.constellation: 'star points joined by thin lines',
  _Bg.chalk: 'hand-drawn look: rough white strokes, mostly dark',
};

class _BgPainter extends CustomPainter {
  final _Bg bg;
  final AppPalette palette;
  final bool dark;
  _BgPainter(this.bg, this.palette, {required this.dark});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final ink = palette.ink;
    switch (bg) {
      case _Bg.table:
        _wood(canvas, size, _Wood.oak);
        return;
      case _Bg.walnut:
        _wood(canvas, size, _Wood.walnut);
        return;
      case _Bg.maple:
        _wood(canvas, size, _Wood.maple);
        return;
      case _Bg.felt:
        _felt(canvas, size);
        return;
      case _Bg.doodlesWood:
        _wood(canvas, size, _Wood.oak);
        _doodles(canvas, size,
            colors: [dark ? const Color(0xFFFFE9C8) : const Color(0xFF3A2410)],
            alpha: dark ? 0.16 : 0.13,
            cell: 58);
        return;
      default:
        break;
    }
    // Vignette under every other option.
    canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0, -0.15),
            radius: 1.15,
            colors: [palette.paper, palette.paperDeep],
          ).createShader(rect));
    switch (bg) {
      case _Bg.doodlesDense:
        _doodles(canvas, size,
            colors: [ink], alpha: dark ? 0.12 : 0.09, cell: 46, jitter: 14);
      case _Bg.doodlesColor:
        _doodles(canvas, size,
            colors: const [
              AppColors.playerRed,
              AppColors.playerGreen,
              AppColors.playerBlue,
              AppColors.playerAmber,
            ],
            alpha: dark ? 0.26 : 0.20,
            cell: 56);
      case _Bg.doodlesBig:
        _doodlesBig(canvas, size, ink);
      case _Bg.constellation:
        _constellation(canvas, size, ink);
      case _Bg.chalk:
        _doodles(canvas, size,
            colors: [ink],
            alpha: dark ? 0.16 : 0.12,
            cell: 52,
            jitter: 18,
            stroke: 2.0,
            rough: true);
      case _Bg.lattice:
        final line = Paint()
          ..color = ink.withValues(alpha: dark ? 0.05 : 0.045)
          ..strokeWidth = 1;
        const step = 28.0;
        for (var x = -size.height; x < size.width + size.height; x += step) {
          canvas.drawLine(
              Offset(x, 0), Offset(x + size.height, size.height), line);
          canvas.drawLine(
              Offset(x, size.height), Offset(x + size.height, 0), line);
        }
        final dot = Paint()..color = ink.withValues(alpha: 0.06);
        for (var y = step / 2; y < size.height; y += step) {
          for (var x = step / 2; x < size.width; x += step) {
            canvas.drawCircle(Offset(x, y), 1.2, dot);
          }
        }
      case _Bg.doodles:
        _doodles(canvas, size, colors: [ink], alpha: dark ? 0.09 : 0.07);
      case _Bg.watermark:
        _watermark(canvas, size, ink);
      default:
        break;
    }
  }

  // ---- Wood -------------------------------------------------------------

  void _wood(Canvas canvas, Size size, _Wood kind) {
    final rect = Offset.zero & size;
    final (top, bottom, grainAlpha, planks) = switch (kind) {
      _Wood.oak => dark
          ? (const Color(0xFF5A3A1C), const Color(0xFF2B1A0C), 0.10, false)
          : (const Color(0xFFF1DFC0), const Color(0xFFC99A64), 0.05, false),
      _Wood.walnut => dark
          ? (const Color(0xFF4A2A14), const Color(0xFF1E1008), 0.16, false)
          : (const Color(0xFFB07A4A), const Color(0xFF6E4322), 0.12, false),
      _Wood.maple => dark
          ? (const Color(0xFF6B4B2A), const Color(0xFF3A2614), 0.10, true)
          : (const Color(0xFFF6E7CC), const Color(0xFFDDBE8F), 0.07, true),
    };
    canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [top, bottom],
          ).createShader(rect));
    final rnd = math.Random(7);
    if (planks) {
      // Vertical planks: seams every ~90px, a knot or two, vertical grain.
      final seam = Paint()
        ..color = Colors.black.withValues(alpha: grainAlpha * 2.2)
        ..strokeWidth = 1.5;
      final hi = Paint()
        ..color = Colors.white.withValues(alpha: dark ? 0.04 : 0.35)
        ..strokeWidth = 1;
      for (var x = 42.0; x < size.width; x += 92) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), seam);
        canvas.drawLine(Offset(x + 1.5, 0), Offset(x + 1.5, size.height), hi);
      }
      final grain = Paint()
        ..color = Colors.black.withValues(alpha: grainAlpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      for (var i = 0; i < 70; i++) {
        final x0 = rnd.nextDouble() * size.width;
        final path = Path()..moveTo(x0, -10);
        var y = -10.0;
        var x = x0;
        while (y < size.height + 10) {
          y += 40 + rnd.nextDouble() * 60;
          x += (rnd.nextDouble() - 0.5) * 4;
          path.lineTo(x, y);
        }
        canvas.drawPath(path, grain);
      }
      for (var i = 0; i < 3; i++) {
        final c = Offset(rnd.nextDouble() * size.width,
            rnd.nextDouble() * size.height);
        for (var r = 4.0; r < 16; r += 3.5) {
          canvas.drawOval(
              Rect.fromCenter(center: c, width: r * 2, height: r * 2.8),
              grain);
        }
      }
    } else {
      // Horizontal grain: long wavy strokes in a darker tone.
      final grain = Paint()
        ..color = Colors.black.withValues(alpha: grainAlpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = kind == _Wood.walnut ? 1.6 : 1.2;
      final n = kind == _Wood.walnut ? 70 : 46;
      for (var i = 0; i < n; i++) {
        final y0 = rnd.nextDouble() * size.height;
        final path = Path()..moveTo(-10, y0);
        var x = -10.0;
        var y = y0;
        while (x < size.width + 10) {
          x += 30 + rnd.nextDouble() * 40;
          y += (rnd.nextDouble() - 0.5) * (kind == _Wood.walnut ? 9 : 6);
          path.lineTo(x, y);
        }
        canvas.drawPath(path, grain);
      }
    }
    // Soft vignette on top so the board stays the brightest thing.
    canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0, -0.1),
            radius: 1.2,
            colors: [
              Colors.transparent,
              Colors.black.withValues(alpha: kind == _Wood.walnut ? 0.28 : 0.18)
            ],
          ).createShader(rect));
  }

  // ---- Felt -------------------------------------------------------------

  void _felt(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final a = dark ? const Color(0xFF1F5A3A) : const Color(0xFF2E7D55);
    final b = dark ? const Color(0xFF0C2A1B) : const Color(0xFF17492F);
    canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0, -0.2),
            radius: 1.1,
            colors: [a, b],
          ).createShader(rect));
    // Fibre noise: thousands of tiny specks, lighter and darker.
    final rnd = math.Random(11);
    final light = Paint()..color = Colors.white.withValues(alpha: 0.05);
    final shade = Paint()..color = Colors.black.withValues(alpha: 0.08);
    for (var i = 0; i < 9000; i++) {
      final p = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
      canvas.drawRect(Rect.fromLTWH(p.dx, p.dy, 1.2, 1.2),
          rnd.nextBool() ? light : shade);
    }
  }

  // ---- Doodles ----------------------------------------------------------

  /// Scattered small motifs on a jittered grid: star, die face, token ring,
  /// cross. [colors] cycles per motif; [rough] draws each stroke twice with a
  /// wobble for a chalk / hand-drawn look.
  void _doodles(
    Canvas canvas,
    Size size, {
    required List<Color> colors,
    required double alpha,
    double cell = 64,
    double jitter = 22,
    double stroke = 1.4,
    bool rough = false,
  }) {
    final rnd = math.Random(3);
    var k = 0;
    for (var y = cell / 2; y < size.height; y += cell) {
      for (var x = cell / 2; x < size.width + cell; x += cell) {
        final jx = (rnd.nextDouble() - 0.5) * jitter;
        final jy = (rnd.nextDouble() - 0.5) * jitter;
        final c = Offset(x + jx + (y ~/ cell).isOdd.toInt() * cell / 2, y + jy);
        final r = cell * 0.11 + rnd.nextDouble() * cell * 0.07;
        final color = colors[k % colors.length].withValues(alpha: alpha);
        final paint = Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round;
        final fill = Paint()..color = color;
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate((rnd.nextDouble() - 0.5) * 0.8);
        final passes = rough ? 2 : 1;
        for (var p = 0; p < passes; p++) {
          if (rough) {
            canvas.save();
            canvas.translate(
                (rnd.nextDouble() - 0.5) * 1.6, (rnd.nextDouble() - 0.5) * 1.6);
            canvas.rotate((rnd.nextDouble() - 0.5) * 0.08);
          }
          _motif(canvas, k % 4, r, paint, fill);
          if (rough) canvas.restore();
        }
        k++;
        canvas.restore();
      }
    }
  }

  void _motif(Canvas canvas, int kind, double r, Paint paint, Paint fill) {
    switch (kind) {
      case 0: // star
        canvas.drawPath(_star(r), paint);
      case 1: // die face (rounded square + pips)
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromCenter(center: Offset.zero, width: 2 * r, height: 2 * r),
                Radius.circular(r * 0.35)),
            paint);
        for (final p in [
          Offset(-r * 0.4, -r * 0.4),
          Offset(r * 0.4, r * 0.4),
          Offset.zero,
        ]) {
          canvas.drawCircle(p, r * 0.16, fill);
        }
      case 2: // token ring
        canvas.drawCircle(Offset.zero, r, paint);
        canvas.drawCircle(Offset.zero, r * 0.42, fill);
      default: // small cross (the board shape)
        final a = r * 0.36;
        final path = Path()
          ..addRect(Rect.fromCenter(center: Offset.zero, width: 2 * r, height: 2 * a))
          ..addRect(Rect.fromCenter(center: Offset.zero, width: 2 * a, height: 2 * r));
        canvas.drawPath(path, paint);
    }
  }

  /// A dozen large motifs, randomly placed and tilted, very faint.
  void _doodlesBig(Canvas canvas, Size size, Color ink) {
    final rnd = math.Random(5);
    final color = ink.withValues(alpha: dark ? 0.08 : 0.06);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = color;
    for (var i = 0; i < 14; i++) {
      final c = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
      final r = 22 + rnd.nextDouble() * 26;
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate((rnd.nextDouble() - 0.5) * 1.2);
      _motif(canvas, i % 4, r, paint, fill);
      canvas.restore();
    }
  }

  /// Star points joined by thin lines, a few small stars among them.
  void _constellation(Canvas canvas, Size size, Color ink) {
    final rnd = math.Random(9);
    final pts = <Offset>[
      for (var i = 0; i < 60; i++)
        Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height),
    ];
    final line = Paint()
      ..color = ink.withValues(alpha: dark ? 0.10 : 0.07)
      ..strokeWidth = 1;
    for (var i = 0; i < pts.length; i++) {
      // Join each point to its two nearest neighbours.
      final others = [...pts]..sort((a, b) =>
          (a - pts[i]).distanceSquared.compareTo((b - pts[i]).distanceSquared));
      for (final o in others.skip(1).take(2)) {
        if ((o - pts[i]).distance < 120) canvas.drawLine(pts[i], o, line);
      }
    }
    final dot = Paint()..color = ink.withValues(alpha: dark ? 0.22 : 0.14);
    final star = Paint()..color = ink.withValues(alpha: dark ? 0.16 : 0.10);
    for (var i = 0; i < pts.length; i++) {
      if (i % 6 == 0) {
        canvas.save();
        canvas.translate(pts[i].dx, pts[i].dy);
        canvas.drawPath(_star(7), star);
        canvas.restore();
      } else {
        canvas.drawCircle(pts[i], 1.8, dot);
      }
    }
  }

  void _watermark(Canvas canvas, Size size, Color ink) {
    final c = Offset(size.width / 2, size.height * 0.52);
    final big = size.width * 1.25;
    final arm = big * 0.2;
    final paint = Paint()..color = ink.withValues(alpha: dark ? 0.07 : 0.05);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(math.pi / 4);
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: big, height: arm),
          Radius.circular(arm / 2)))
      ..addRRect(RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: arm, height: big),
          Radius.circular(arm / 2)));
    canvas.drawPath(path, paint);
    canvas.drawCircle(Offset.zero, arm * 0.9, paint);
    canvas.restore();
    // Four faint corner stars.
    final star = Paint()..color = ink.withValues(alpha: dark ? 0.08 : 0.06);
    for (final o in [
      Offset(size.width * 0.12, size.height * 0.22),
      Offset(size.width * 0.88, size.height * 0.22),
      Offset(size.width * 0.12, size.height * 0.84),
      Offset(size.width * 0.88, size.height * 0.84),
    ]) {
      canvas.save();
      canvas.translate(o.dx, o.dy);
      canvas.drawPath(_star(14), star);
      canvas.restore();
    }
  }

  static Path _star(double r) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final rr = i.isEven ? r : r * 0.45;
      final a = -math.pi / 2 + i * math.pi / 5;
      final p = Offset(math.cos(a) * rr, math.sin(a) * rr);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    return path..close();
  }

  @override
  bool shouldRepaint(_BgPainter old) => old.bg != bg || old.dark != dark;
}

enum _Wood { oak, walnut, maple }

extension on bool {
  int toInt() => this ? 1 : 0;
}

// ---------------------------------------------------------------------------
// Mock screen: header (back · Ludo · help · settings), ad, pinned stack with
// tall cards, thin last-move tray. [sheet] overlays the settings sheet.
// ---------------------------------------------------------------------------

class _MockScreen extends StatelessWidget {
  final _Bg bg;
  final _SheetStyle? sheet;
  const _MockScreen(this.bg, {this.sheet});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;

    final body = LayoutBuilder(builder: (context, box) {
      const gap = 10.0;
      final side = box.maxWidth - 24;
      final need = side + 2 * 68 + 2 * gap + 6;
      final slack = math.max(0.0, box.maxHeight - need);
      final cardH = (68 + slack / 2).clamp(68.0, 96.0);
      final rich = cardH >= 84;
      final board = SizedBox.square(
        dimension: math.min(side, box.maxHeight - 2 * cardH - 2 * gap - 6),
        child: LudoBoard(
            game: _midGame(), onTokenTap: (_) {}, activeColor: LudoColor.red),
      );
      Widget row(LudoColor l, LudoColor r) => SizedBox(
            height: cardH,
            child: Row(children: [
              Expanded(
                  flex: l == LudoColor.red ? 3 : 2,
                  child: _Card(_seats[l]!,
                      active: l == LudoColor.red,
                      dieOnRight: true,
                      rich: rich)),
              const SizedBox(width: 10),
              Expanded(
                  flex: 2,
                  child: _Card(_seats[r]!,
                      active: false, dieOnRight: false, rich: rich)),
            ]),
          );
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            row(LudoColor.red, LudoColor.green),
            const SizedBox(height: gap),
            board,
            const SizedBox(height: gap),
            row(LudoColor.blue, LudoColor.yellow),
          ],
        ),
      );
    });

    final page = Column(children: [
      const _Header(),
      const AdBannerSlot(),
      Expanded(child: Align(alignment: Alignment.topCenter, child: body)),
    ]);

    return Stack(fit: StackFit.expand, children: [
      CustomPaint(painter: _BgPainter(bg, palette, dark: dark)),
      Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(child: page),
      ),
      if (sheet != null) _SettingsSheet(sheet!),
    ]);
  }
}

/// Thin title row: back · Ludo · Help · Settings. 44 tall.
class _Header extends StatelessWidget {
  const _Header();
  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    Widget btn(IconData icon, {Color? color, double size = 22}) => IconButton(
        onPressed: () {},
        icon: Icon(icon, color: color ?? palette.ink, size: size),
        visualDensity: VisualDensity.compact);
    return SizedBox(
      height: 44,
      child: Row(children: [
        btn(Icons.arrow_back_rounded),
        Expanded(
          child: Text('Ludo',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontFamily: AppTextStyles.fontFamily,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: palette.ink,
                  letterSpacing: 0.3)),
        ),
        btn(Icons.help_outline_rounded, color: palette.inkSoft, size: 21),
        btn(Icons.settings_rounded, color: palette.inkSoft, size: 21),
        const SizedBox(width: 2),
      ]),
    );
  }
}

/// The settings the gear opens. Two sleek looks:
///  - [_SheetStyle.sheet]: a short bottom sheet, three plain rows, thin
///    outlined icons, small switches, no title bar, no button (swipe or tap
///    outside to close).
///  - [_SheetStyle.popover]: a small card hanging under the gear, three
///    icon toggles in a row: tap to turn each off (strikes through, greys).
enum _SheetStyle { sheet, popover }

class _SettingsSheet extends StatelessWidget {
  final _SheetStyle style;
  const _SettingsSheet(this.style);

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final scheme = Theme.of(context).colorScheme;
    final label = TextStyle(
        fontFamily: AppTextStyles.fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: palette.ink,
        letterSpacing: 0.1);

    if (style == _SheetStyle.popover) {
      Widget chip(IconData on, IconData off, String text, bool isOn) =>
          Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isOn
                    ? scheme.primary.withValues(alpha: 0.12)
                    : palette.ink.withValues(alpha: 0.05),
              ),
              child: Icon(isOn ? on : off,
                  size: 21, color: isOn ? scheme.primary : palette.inkSoft),
            ),
            const SizedBox(height: 5),
            Text(text,
                style: TextStyle(
                    fontFamily: AppTextStyles.fontFamily,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    color: isOn ? palette.ink : palette.inkSoft)),
          ]);
      return Stack(children: [
        Positioned.fill(
            child: ColoredBox(color: Colors.black.withValues(alpha: 0.12))),
        Positioned(
          top: 24 + 46,
          right: 12,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: palette.surfaceLine),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x263A342B),
                    blurRadius: 18,
                    offset: Offset(0, 6)),
              ],
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              chip(Icons.volume_up_outlined, Icons.volume_off_outlined,
                  'Sound', true),
              const SizedBox(width: 14),
              chip(Icons.music_note_outlined, Icons.music_off_outlined,
                  'Music', false),
              const SizedBox(width: 14),
              chip(Icons.vibration_outlined, Icons.smartphone_outlined,
                  'Vibration', true),
            ]),
          ),
        ),
      ]);
    }

    Widget row(IconData icon, String text, bool on) => SizedBox(
          height: 46,
          child: Row(children: [
            Icon(icon, size: 20, color: palette.inkSoft),
            const SizedBox(width: 14),
            Expanded(child: Text(text, style: label)),
            Transform.scale(
              scale: 0.8,
              alignment: Alignment.centerRight,
              child: Switch(
                value: on,
                onChanged: (_) {},
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ]),
        );
    return Stack(fit: StackFit.expand, children: [
      ColoredBox(color: Colors.black.withValues(alpha: 0.32)),
      Align(
        alignment: Alignment.bottomCenter,
        child: Container(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          ),
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 14),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                  color: palette.surfaceLine,
                  borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 6),
            row(Icons.volume_up_outlined, 'Sound', true),
            Divider(height: 1, color: palette.surfaceLine.withValues(alpha: 0.7)),
            row(Icons.music_note_outlined, 'Music', false),
            Divider(height: 1, color: palette.surfaceLine.withValues(alpha: 0.7)),
            row(Icons.vibration_outlined, 'Vibration', true),
            const SizedBox(height: 6),
          ]),
        ),
      ),
    ]);
  }
}

// ---------------------------------------------------------------------------
// Mock card (as in mockup_layout_test): grows; rich = token slots + captures.
// ---------------------------------------------------------------------------

class _Card extends StatelessWidget {
  final _Seat seat;
  final bool active;
  final bool dieOnRight;
  final bool rich;
  const _Card(this.seat,
      {required this.active, required this.dieOnRight, required this.rich});

  static Color _deep(Color c, double t) => Color.lerp(c, Colors.black, t)!;
  static Color _light(Color c, double t) => Color.lerp(c, Colors.white, t)!;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final c = seat.tint;
    final avatarSize = rich ? 44.0 : 38.0;
    final avatar = Container(
      width: avatarSize,
      height: avatarSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_light(c, 0.15), _deep(c, 0.15)]),
        border: Border.all(color: Colors.white, width: 2),
      ),
      alignment: Alignment.center,
      child: seat.bot
          ? const Icon(Icons.smart_toy_rounded, color: Colors.white, size: 20)
          : Text(seat.name.characters.first,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 17)),
    );

    final align =
        dieOnRight ? CrossAxisAlignment.start : CrossAxisAlignment.end;
    final textAlign = dieOnRight ? TextAlign.left : TextAlign.right;

    Widget dots() => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 4; i++)
              Container(
                width: 9,
                height: 9,
                margin: EdgeInsets.only(
                    right: dieOnRight ? 3 : 0, left: dieOnRight ? 0 : 3),
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < seat.home ? c : c.withValues(alpha: 0.18)),
              ),
          ],
        );

    Widget slots() {
      final items = <Widget>[];
      for (var i = 0; i < 4; i++) {
        final home = i < seat.home;
        final out = !home && i < seat.home + seat.out;
        items.add(Container(
          width: 13,
          height: 13,
          margin: const EdgeInsets.only(right: 3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: home ? c : (out ? c.withValues(alpha: 0.22) : null),
            border: Border.all(
                color: out || home ? c : c.withValues(alpha: 0.35),
                width: out ? 1.8 : 1.2),
          ),
          child: home
              ? const Icon(Icons.check_rounded, size: 9, color: Colors.white)
              : null,
        ));
      }
      final tag = Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
        decoration: BoxDecoration(
          color: palette.ink.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.bolt_rounded, size: 11, color: palette.inkSoft),
          Text('${seat.captures}',
              style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: palette.inkSoft)),
        ]),
      );
      final row = [...items, const SizedBox(width: 4), tag];
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: dieOnRight ? Alignment.centerLeft : Alignment.centerRight,
        child: Row(
            mainAxisSize: MainAxisSize.min,
            children: dieOnRight ? row : row.reversed.toList()),
      );
    }

    final info = Expanded(
      child: Column(
        crossAxisAlignment: align,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(seat.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: textAlign,
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: rich ? 16 : 15,
                  color: palette.ink)),
          SizedBox(height: rich ? 5 : 4),
          if (active)
            Text('Your roll',
                textAlign: textAlign,
                style: TextStyle(
                    fontSize: rich ? 12.5 : 11.5,
                    fontWeight: FontWeight.w700,
                    color: dark ? _light(c, 0.25) : _deep(c, 0.3)))
          else if (!rich)
            FittedBox(fit: BoxFit.scaleDown, child: dots()),
          if (rich) ...[
            const SizedBox(height: 6),
            slots(),
          ],
        ],
      ),
    );

    final dieSize = rich ? 46.0 : 38.0;
    final die = active
        ? SizedBox(
            width: dieSize + 14,
            height: dieSize + 14,
            child: Center(
              child: DiceWidget(
                  value: 4,
                  onRoll: () {},
                  accent: c,
                  size: dieSize,
                  showTimerRing: false,
                  showHint: false),
            ),
          )
        : null;

    final children = <Widget>[
      avatar,
      const SizedBox(width: 10),
      info,
      if (die != null) die,
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: active ? Color.lerp(palette.surface, c, 0.14) : palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: active
            ? Border.all(color: c, width: 2.5)
            : Border.all(color: palette.surfaceLine),
        boxShadow: [
          BoxShadow(
              color:
                  active ? c.withValues(alpha: 0.35) : const Color(0x143A342B),
              blurRadius: active ? 16 : 10,
              offset: const Offset(0, 4)),
        ],
      ),
      child: Opacity(
        opacity: active ? 1 : 0.9,
        child:
            Row(children: dieOnRight ? children : children.reversed.toList()),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Sheet helpers (as in the other mockup tests)
// ---------------------------------------------------------------------------

const double _dpr = 2.0;
const _ink = Color(0xFF222222);
const _soft = Color(0xFF666666);

class _Panel extends StatelessWidget {
  final String title;
  final String subtitle;
  final Size size;
  final Widget child;
  final double width;
  const _Panel(this.title, this.subtitle, this.size, this.child,
      {required this.width});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(title,
            style: const TextStyle(
                fontFamily: AppTextStyles.fontFamily,
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: _ink)),
        SizedBox(
          height: 34,
          child: Text(subtitle,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(
                  fontFamily: AppTextStyles.fontFamily,
                  fontSize: 12,
                  color: _soft)),
        ),
        const SizedBox(height: 4),
        Container(
          decoration:
              BoxDecoration(border: Border.all(color: const Color(0xFF999999))),
          width: size.width,
          height: size.height,
          child: ClipRect(
            child: MediaQuery(
              data: MediaQueryData(
                  size: size,
                  devicePixelRatio: _dpr,
                  padding: const EdgeInsets.only(top: 24),
                  viewPadding: const EdgeInsets.only(top: 24)),
              child: child,
            ),
          ),
        ),
      ]),
    );
  }
}

class _Sheet extends StatelessWidget {
  final String heading;
  final List<Widget> panels;
  final int columns;
  const _Sheet(this.heading, this.panels, {required this.columns});
  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < panels.length; i += columns) {
      rows.add(Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final p in panels.skip(i).take(columns))
            Padding(padding: const EdgeInsets.all(10), child: p),
        ],
      ));
    }
    return Material(
      color: Colors.white,
      child: Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: const EdgeInsets.only(top: 12, left: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 10),
                child: Text(heading,
                    style: const TextStyle(
                        fontFamily: AppTextStyles.fontFamily,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: _ink)),
              ),
              ...rows,
            ],
          ),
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

void _surface(WidgetTester tester, Size size) {
  tester.view.physicalSize = size * _dpr;
  tester.view.devicePixelRatio = _dpr;
  tester.view.padding = FakeViewPadding.zero;
  tester.view.viewPadding = FakeViewPadding.zero;
  addTearDown(tester.view.reset);
}

Widget _app(GlobalKey key, Widget home, Brightness b) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _theme(b),
        home: home,
      ),
    );

Future<void> _snap(GlobalKey key, String path, {double ratio = 1.5}) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: ratio);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
}

String get _out => '${Directory.current.path}/screenshots/mockups/background3';

Future<void> _still(WidgetTester tester, Size surface, Widget sheet,
    String name, {Brightness b = Brightness.light}) async {
  debugDisableShadows = false;
  try {
    _surface(tester, surface);
    final key = GlobalKey();
    await tester.pumpWidget(_app(key, sheet, b));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() => _snap(key, '$_out/$name.png'));
    print('$name → $_out/$name.png');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 12));
  } finally {
    debugDisableShadows = true;
  }
}

// ---------------------------------------------------------------------------

void main() {
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const phone = Size(360, 800);
  const panelW = 390.0;

  // Round 3 picks: wood + doodles. More of each, no last-move tray.
  const light = [
    _Bg.table, _Bg.walnut, _Bg.maple, _Bg.felt, //
    _Bg.doodles, _Bg.doodlesDense, _Bg.doodlesColor, _Bg.doodlesWood, //
    _Bg.doodlesBig, _Bg.constellation, _Bg.chalk,
  ];
  testWidgets('light', (tester) async {
    await _still(
      tester,
      const Size(6 * (panelW + 20) + 30, 2 * (800 + 120)),
      _Sheet(
        'Ludo screen · wood + doodle backdrops (light)',
        [
          for (final bg in light)
            _Panel(_title[bg]!, _sub[bg]!, phone, _MockScreen(bg),
                width: panelW),
        ],
        columns: 6,
      ),
      'light',
    );
  });

  const darkSet = [
    _Bg.doodles, _Bg.doodlesDense, _Bg.doodlesColor, _Bg.doodlesBig, //
    _Bg.constellation, _Bg.chalk, _Bg.doodlesWood, _Bg.walnut, //
    _Bg.maple, _Bg.felt,
  ];
  testWidgets('dark', (tester) async {
    await _still(
      tester,
      const Size(5 * (panelW + 20) + 30, 2 * (800 + 120)),
      _Sheet(
        'Classic Night · doodle backdrops (+ wood / felt for comparison)',
        [
          for (final bg in darkSet)
            _Panel(_title[bg]!, _sub[bg]!, phone, _MockScreen(bg),
                width: panelW),
        ],
        columns: 5,
      ),
      'dark',
      b: Brightness.dark,
    );
  });

  testWidgets('settings', (tester) async {
    await _still(
      tester,
      const Size(4 * (panelW + 20) + 30, 800 + 120),
      _Sheet(
        'Settings from the gear · sleeker',
        [
          const _Panel('A · Short sheet', 'three plain rows, small switches',
              phone, _MockScreen(_Bg.doodles, sheet: _SheetStyle.sheet),
              width: panelW),
          const _Panel('B · Popover under the gear', 'three icon toggles, tap to mute',
              phone, _MockScreen(_Bg.doodles, sheet: _SheetStyle.popover),
              width: panelW),
        ],
        columns: 4,
      ),
      'settings',
    );
  });

  testWidgets('settings dark', (tester) async {
    await _still(
      tester,
      const Size(2 * (panelW + 20) + 30, 800 + 120),
      _Sheet(
        'Settings · dark',
        [
          const _Panel('A · Short sheet', '', phone,
              _MockScreen(_Bg.doodles, sheet: _SheetStyle.sheet),
              width: panelW),
          const _Panel('B · Popover', '', phone,
              _MockScreen(_Bg.doodles, sheet: _SheetStyle.popover),
              width: panelW),
        ],
        columns: 2,
      ),
      'settings_dark',
      b: Brightness.dark,
    );
  });
}

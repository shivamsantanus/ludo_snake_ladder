import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/board_skin.dart';
import 'board_look.dart';
import 'board_theme_preview.dart';
import 'dice_styles.dart';
import 'token_skin.dart';

/// What a game-screen backdrop paints (F17). The player picks one in
/// Settings, apart from the game theme (user decision, 2026-12-12). Ported
/// from the approved round-3 mockups (`tool/screenshots/
/// mockup_background_test.dart`, `_BgPainter`).
enum BackdropPattern {
  /// Today's plain paper (or the theme's own table): no pattern.
  plain,

  /// Light oak: a gradient plus long horizontal grain.
  oak,

  /// Darker wood, stronger grain, warm vignette.
  walnut,

  /// Pale vertical planks with seams and knots.
  maple,

  /// Casino-table felt with a soft centre light.
  felt,

  /// Scattered faint stars, die faces, token rings and crosses.
  doodles,

  /// The motifs packed tighter, a touch darker.
  doodlesDense,

  /// The motifs tinted in the four player colours.
  doodlesColour,

  /// Ink doodles over the light oak table.
  doodlesOak,

  /// A few large motifs, randomly placed and tilted.
  doodlesBig,

  /// Star points joined by thin lines.
  constellation,

  /// Hand-drawn look: each stroke drawn twice with a wobble.
  chalk,
}

/// The equipped backdrop, carried on the app's [ThemeData] like the other
/// skins (read with `context.backdrop`). Which one comes from the catalog
/// (`CosmeticCatalog.backdrops`), saved by id.
@immutable
class BackdropSkin extends ThemeExtension<BackdropSkin> {
  final BackdropPattern pattern;

  /// The light/dark look the game screens' chrome (header, ad slot, cards)
  /// must take on this backdrop so it stays readable: walnut and felt are
  /// too dark for dark ink. Null = the board theme decides, as before.
  final Brightness? chrome;

  const BackdropSkin({required this.pattern, this.chrome});

  /// No pattern: the game screens look as they did before F17.
  static const BackdropSkin plain =
      BackdropSkin(pattern: BackdropPattern.plain);

  /// The default backdrop, for themes built without one (tests, previews).
  /// Matches `CosmeticCatalog.defaultBackdropId`.
  static const BackdropSkin standard =
      BackdropSkin(pattern: BackdropPattern.doodles);

  @override
  BackdropSkin copyWith() => this;

  /// Backdrops swap whole, like board skins.
  @override
  BackdropSkin lerp(ThemeExtension<BackdropSkin>? other, double t) {
    if (other is! BackdropSkin) return this;
    return t < 0.5 ? this : other;
  }

  @override
  bool operator ==(Object other) =>
      other is BackdropSkin && other.pattern == pattern && other.chrome == chrome;

  @override
  int get hashCode => Object.hash(pattern, chrome);
}

/// `context.backdrop` → the equipped [BackdropSkin] ([BackdropSkin.standard]
/// if the theme has none, e.g. in a bare test `MaterialApp`).
extension BackdropSkinX on BuildContext {
  BackdropSkin get backdrop =>
      Theme.of(this).extension<BackdropSkin>() ?? BackdropSkin.standard;
}

/// Paints [pattern] over the whole area it is given.
///
/// Every count (grain lines, felt specks, big motifs, stars) is set for the
/// 360×800 phone the mockups were drawn on and scales with the area, so a
/// bigger screen or a small Settings tile keeps the same density, and a
/// 360×800 screen is exactly the approved picture. Seeded randomness: the
/// same size always paints the same picture.
class BackdropPainter extends CustomPainter {
  final BackdropPattern pattern;

  /// Paint the dark rendering (Classic Night tones).
  final bool dark;

  /// The vignette's centre and edge under the doodle patterns: the board
  /// theme's table, or the page's paper.
  final Color top;
  final Color bottom;

  /// The doodles' ink.
  final Color ink;

  const BackdropPainter({
    required this.pattern,
    required this.dark,
    required this.top,
    required this.bottom,
    required this.ink,
  });

  static const Size _reference = Size(360, 800);

  /// [n] at the reference size, scaled by [size]'s area.
  static int _byArea(Size size, num n) => (n *
          size.width *
          size.height /
          (_reference.width * _reference.height))
      .round();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    switch (pattern) {
      case BackdropPattern.plain:
        canvas.drawRect(
            rect,
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [top, bottom],
              ).createShader(rect));
        return;
      case BackdropPattern.oak:
        _wood(canvas, size, _Wood.oak);
        return;
      case BackdropPattern.walnut:
        _wood(canvas, size, _Wood.walnut);
        return;
      case BackdropPattern.maple:
        _wood(canvas, size, _Wood.maple);
        return;
      case BackdropPattern.felt:
        _felt(canvas, size);
        return;
      case BackdropPattern.doodlesOak:
        _wood(canvas, size, _Wood.oak);
        _doodles(canvas, size,
            colors: [dark ? const Color(0xFFFFE9C8) : const Color(0xFF3A2410)],
            alpha: dark ? 0.16 : 0.13,
            cell: 58);
        return;
      default:
        break;
    }
    // A soft vignette under every doodle pattern.
    canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0, -0.15),
            radius: 1.15,
            colors: [top, bottom],
          ).createShader(rect));
    switch (pattern) {
      case BackdropPattern.doodles:
        _doodles(canvas, size, colors: [ink], alpha: dark ? 0.09 : 0.07);
      case BackdropPattern.doodlesDense:
        _doodles(canvas, size,
            colors: [ink], alpha: dark ? 0.12 : 0.09, cell: 46, jitter: 14);
      case BackdropPattern.doodlesColour:
        _doodles(canvas, size,
            colors: const [
              AppColors.playerRed,
              AppColors.playerGreen,
              AppColors.playerBlue,
              AppColors.playerAmber,
            ],
            alpha: dark ? 0.26 : 0.20,
            cell: 56);
      case BackdropPattern.doodlesBig:
        _doodlesBig(canvas, size);
      case BackdropPattern.constellation:
        _constellation(canvas, size);
      case BackdropPattern.chalk:
        _doodles(canvas, size,
            colors: [ink],
            alpha: dark ? 0.16 : 0.12,
            cell: 52,
            jitter: 18,
            stroke: 2.0,
            rough: true);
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
      // Vertical planks: seams every ~90 px, a knot or two, vertical grain.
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
      final lines = (70 * size.width / _reference.width).round();
      for (var i = 0; i < lines; i++) {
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
      for (var i = 0; i < _byArea(size, 3); i++) {
        final c = Offset(
            rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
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
      final lines = ((kind == _Wood.walnut ? 70 : 46) *
              size.height /
              _reference.height)
          .round();
      for (var i = 0; i < lines; i++) {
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
              Colors.black
                  .withValues(alpha: kind == _Wood.walnut ? 0.28 : 0.18),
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
    // Fibre noise: thousands of tiny specks, lighter and darker. Batched
    // into two point lists, so it's two draw calls, not nine thousand.
    final rnd = math.Random(11);
    final light = <Rect>[];
    final shade = <Rect>[];
    for (var i = 0; i < _byArea(size, 9000); i++) {
      final p = Offset(
          rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
      (rnd.nextBool() ? light : shade)
          .add(Rect.fromLTWH(p.dx, p.dy, 1.2, 1.2));
    }
    void specks(List<Rect> rects, Color color) {
      final path = Path();
      for (final r in rects) {
        path.addRect(r);
      }
      canvas.drawPath(path, Paint()..color = color);
    }

    specks(light, Colors.white.withValues(alpha: 0.05));
    specks(shade, Colors.black.withValues(alpha: 0.08));
  }

  // ---- Doodles ----------------------------------------------------------

  /// Scattered small motifs on a jittered grid: star, die face, token ring,
  /// cross. [colors] cycles per motif; [rough] draws each stroke twice with
  /// a wobble for a chalk / hand-drawn look.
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
        final shift = (y ~/ cell).isOdd ? cell / 2 : 0;
        final c = Offset(x + jx + shift, y + jy);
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

  static void _motif(
      Canvas canvas, int kind, double r, Paint paint, Paint fill) {
    switch (kind) {
      case 0: // star
        canvas.drawPath(_star(r), paint);
      case 1: // die face (rounded square + pips)
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromCenter(
                    center: Offset.zero, width: 2 * r, height: 2 * r),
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
      default: // small cross (the board's shape)
        final a = r * 0.36;
        final path = Path()
          ..addRect(Rect.fromCenter(
              center: Offset.zero, width: 2 * r, height: 2 * a))
          ..addRect(Rect.fromCenter(
              center: Offset.zero, width: 2 * a, height: 2 * r));
        canvas.drawPath(path, paint);
    }
  }

  /// A dozen large motifs, randomly placed and tilted, very faint.
  void _doodlesBig(Canvas canvas, Size size) {
    final rnd = math.Random(5);
    final color = ink.withValues(alpha: dark ? 0.08 : 0.06);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = color;
    for (var i = 0; i < _byArea(size, 14); i++) {
      final c = Offset(
          rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
      final r = 22 + rnd.nextDouble() * 26;
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate((rnd.nextDouble() - 0.5) * 1.2);
      _motif(canvas, i % 4, r, paint, fill);
      canvas.restore();
    }
  }

  /// Star points joined by thin lines, a few small stars among them.
  void _constellation(Canvas canvas, Size size) {
    final rnd = math.Random(9);
    final pts = <Offset>[
      for (var i = 0; i < _byArea(size, 60); i++)
        Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height),
    ];
    final line = Paint()
      ..color = ink.withValues(alpha: dark ? 0.10 : 0.07)
      ..strokeWidth = 1;
    for (var i = 0; i < pts.length; i++) {
      // Join each point to its two nearest neighbours.
      final others = [...pts]..sort((a, b) => (a - pts[i])
          .distanceSquared
          .compareTo((b - pts[i]).distanceSquared));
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
  bool shouldRepaint(BackdropPainter old) =>
      old.pattern != pattern ||
      old.dark != dark ||
      old.top != top ||
      old.bottom != bottom ||
      old.ink != ink;
}

enum _Wood { oak, walnut, maple }

/// [skin] painted over the whole area, in the colours of the screen it sits
/// in: dark or light by the theme's brightness, the doodles' vignette from
/// the board theme's table (else the paper) and their ink from the palette.
/// Kept in its own layer, so the board's animations never repaint it.
class BackdropView extends StatelessWidget {
  final BackdropSkin skin;

  /// Plain only: Ludo's deeper, warmer page bottom (see `PaperBackground`).
  final bool deep;

  const BackdropView({super.key, required this.skin, this.deep = false});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final table = context.boardSkin;
    final plainBottom = deep
        ? Color.lerp(palette.paperDeep, AppColors.primary, 0.22)!
        : palette.paperDeep;
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        isComplex: true,
        painter: BackdropPainter(
          pattern: skin.pattern,
          dark: Theme.of(context).brightness == Brightness.dark,
          top: table.tableTop ?? palette.paper,
          bottom: table.tableBottom ??
              (skin.pattern == BackdropPattern.plain
                  ? plainBottom
                  : palette.paperDeep),
          ink: palette.ink,
        ),
      ),
    );
  }
}

/// The game screens' backdrop (F17): paints the equipped backdrop behind
/// [child] (the whole screen, header included), and gives [child] the light
/// or dark chrome the backdrop needs to stay readable ([BackdropSkin.chrome]:
/// light-ink panels on walnut and felt). The backdrop itself keeps the board
/// theme's look: walnut in light mode is the light walnut, under dark panels.
///
/// Build it below `SkinChrome`, so the backdrop paints in the board theme's
/// colours and light/dark look.
class GameBackdrop extends StatelessWidget {
  final Widget child;

  /// With no pattern: Ludo's deeper, warmer page bottom.
  final bool deep;

  const GameBackdrop({super.key, required this.child, this.deep = false});

  @override
  Widget build(BuildContext context) {
    final backdrop = context.backdrop;
    final theme = Theme.of(context);
    final want = backdrop.chrome;
    final skin = context.boardSkin;
    // Always a Theme here, so a change of chrome never rebuilds the screen's
    // subtree from scratch.
    final data = want == null || want == theme.brightness
        ? theme
        : AppTheme.build(want,
            skin: skin,
            palette: skin.chrome == want ? skin.palette : null,
            tokens: theme.extension<TokenSkin>() ?? TokenSkin.standard,
            dice: theme.extension<DiceSkin>() ?? DiceSkin.standard,
            look: theme.extension<BoardLook>() ?? BoardLook.classic,
            backdrop: backdrop);
    return Stack(
      fit: StackFit.expand,
      children: [
        BackdropView(skin: backdrop, deep: deep),
        Theme(data: data, child: child),
      ],
    );
  }
}

/// A Settings tile for [skin]: the backdrop as it paints behind the game
/// screen in the equipped theme (its table colours and light/dark look),
/// with that theme's board in the middle.
class BackdropPreview extends StatelessWidget {
  final BackdropSkin skin;
  final Size size;

  const BackdropPreview({super.key, required this.skin, required this.size});

  /// The patterns are drawn at this fraction of their game-screen size, so a
  /// small tile still shows a few motifs or planks.
  static const double _scale = 0.5;

  @override
  Widget build(BuildContext context) {
    return SkinChrome(
      child: Builder(builder: (context) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(size.width * 0.15),
          child: SizedBox.fromSize(
            size: size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: FittedBox(
                    fit: BoxFit.cover,
                    child: SizedBox(
                      width: size.width / _scale,
                      height: size.height / _scale,
                      child: BackdropView(skin: skin, deep: true),
                    ),
                  ),
                ),
                BoardThemePreview(
                  skin: context.boardSkin,
                  size: size.width * 0.34,
                  table: false,
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}

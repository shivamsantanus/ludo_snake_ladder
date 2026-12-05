// MOCKUP ONLY: dice roll-animation and turn-timer options, drawn as still
// "filmstrips" (several frames of each animation in a row). No app code.
//
//   flutter test tool/screenshots/mockup_dice_test.dart
//
// Output: screenshots/mockups/dice/{light,dark}/*.png
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ludo_snake_ladder/theme/app_theme.dart';

const _red = Color(0xFFE53935);
const _orange = Color(0xFFFB8C00);
const _gold = Color(0xFFF2B705);
Color _deep(Color c, [double t = 0.22]) => Color.lerp(c, Colors.black, t)!;
Color _light(Color c, [double t = 0.3]) => Color.lerp(c, Colors.white, t)!;

// ---------------------------------------------------------------------------
// The die itself
// ---------------------------------------------------------------------------
class _Die extends StatelessWidget {
  final int value;
  final double size;
  final Color color;
  const _Die(this.value, {this.size = 40, this.color = _red});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * 0.15),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_light(color), color],
          ),
          borderRadius: BorderRadius.circular(size * 0.2),
          border: Border.all(color: _deep(color), width: 1.5),
          boxShadow: const [
            BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2)),
          ],
        ),
        child: CustomPaint(painter: _Pips(value)),
      );
}

class _Pips extends CustomPainter {
  final int v;
  _Pips(this.v);
  static const _l = {
    1: [Offset(.5, .5)],
    2: [Offset(.2, .2), Offset(.8, .8)],
    3: [Offset(.2, .2), Offset(.5, .5), Offset(.8, .8)],
    4: [Offset(.2, .2), Offset(.8, .2), Offset(.2, .8), Offset(.8, .8)],
    5: [Offset(.2, .2), Offset(.8, .2), Offset(.5, .5), Offset(.2, .8), Offset(.8, .8)],
    6: [Offset(.2, .2), Offset(.8, .2), Offset(.2, .5), Offset(.8, .5), Offset(.2, .8), Offset(.8, .8)],
  };
  @override
  void paint(Canvas c, Size s) {
    for (final o in _l[v] ?? const <Offset>[]) {
      c.drawCircle(Offset(o.dx * s.width, o.dy * s.height), s.width * 0.1,
          Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_Pips o) => o.v != v;
}

// ---------------------------------------------------------------------------
// Roll animations: each returns the die as it looks at time t (0..1).
// ---------------------------------------------------------------------------
typedef _FrameBuilder = Widget Function(double t, int face);

Widget _shadow(double scale, {double opacity = 0.3}) => Container(
      width: 34 * scale,
      height: 8 * scale,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: RadialGradient(colors: [
          Colors.black.withValues(alpha: opacity),
          Colors.black.withValues(alpha: 0),
        ]),
      ),
    );

/// A frame: die positioned in a fixed box with a floor shadow.
Widget _stage(Widget die, {double lift = 0, double shadow = 1}) => SizedBox(
      width: 58,
      height: 92,
      child: Stack(alignment: Alignment.bottomCenter, clipBehavior: Clip.none, children: [
        Positioned(bottom: 6, child: _shadow(shadow)),
        Positioned(bottom: 12 + lift, child: die),
      ]),
    );

final Map<String, (String, String, _FrameBuilder, List<int>)> _rolls = {
  'D1': (
    'D1  Wobble (today)',
    '600 ms. Tips 90°, grows, faces flick, settles.',
    (t, f) {
      final s = 1 + 0.18 * math.sin(math.pi * t);
      final a = 0.5 * math.pi * math.sin(math.pi * t);
      return _stage(Transform.rotate(
          angle: a, child: Transform.scale(scale: s, child: _Die(f))));
    },
    [0, 2, 5, 3, 4],
  ),
  'D2': (
    'D2  3D tumble',
    '700 ms. Rolls over in 3D through real faces, small squash on landing.',
    (t, f) {
      final e = Curves.easeOutCubic.transform(t);
      final m = Matrix4.identity()
        ..setEntry(3, 2, 0.004)
        ..rotateX(e * 2.5 * math.pi * (1 - e) + 0.0)
        ..rotateY(e * 1.5 * math.pi * (1 - e));
      final squash = t == 1 ? 1.0 : (t > 0.8 ? 0.9 : 1.0);
      return _stage(Transform(
          alignment: Alignment.center,
          transform: m,
          child: Transform.scale(scaleY: squash, scaleX: 2 - squash, child: _Die(f))));
    },
    [1, 4, 2, 6, 4],
  ),
  'D3': (
    'D3  Toss & bounce',
    '800 ms. Flips up off the card, spins, lands with two little bounces.',
    (t, f) {
      // Up/down arc for the first 70%, then two shrinking bounces.
      double lift;
      if (t < 0.7) {
        final u = t / 0.7;
        lift = 44 * 4 * u * (1 - u);
      } else {
        final u = (t - 0.7) / 0.3;
        lift = 8 * (1 - u) * math.sin(math.pi * u * 2).abs();
      }
      final angle = t < 0.7 ? t / 0.7 * 2 * math.pi : 0.0;
      return _stage(Transform.rotate(angle: angle, child: _Die(f)),
          lift: lift, shadow: 1 - lift / 70);
    },
    [0, 3, 6, 1, 4],
  ),
  'D4': (
    'D4  Shake & pop',
    '500 ms. Rattles like in a cup, then pops big with the result.',
    (t, f) {
      if (t < 0.55) {
        final dir = ((t * 20).floor().isEven) ? 1 : -1;
        return _stage(Transform.translate(
            offset: Offset(6.0 * dir, 0),
            child: Transform.rotate(angle: 0.18 * dir, child: _Die(f))));
      }
      final u = (t - 0.55) / 0.45;
      final s = 1 + 0.35 * (1 - u) * (u < 0.4 ? u / 0.4 : 1);
      return _stage(Transform.scale(scale: s, child: _Die(f)));
    },
    [0, 5, 2, 4, 4],
  ),
};

// The "rolled a 6" extra, shown as its own strip.
Widget _sixFrame(int i) {
  final burst = [0.0, 0.0, 0.35, 0.7, 1.0][i];
  final die = Transform.scale(
      scale: [1.0, 1.15, 1.25, 1.1, 1.0][i], child: const _Die(6));
  return SizedBox(
    width: 58,
    height: 92,
    child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
      if (burst > 0)
        CustomPaint(
          size: const Size(58, 58),
          painter: _BurstPainter(burst),
        ),
      die,
      if (i >= 3)
        Positioned(
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: _gold,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Text('Again!',
                style: TextStyle(
                    fontSize: 9.5, fontWeight: FontWeight.w800, color: Colors.white)),
          ),
        ),
    ]),
  );
}

class _BurstPainter extends CustomPainter {
  final double t;
  _BurstPainter(this.t);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = 22 + 14 * t;
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * (1 - t) + 0.5
          ..color = _gold.withValues(alpha: 1 - t * 0.7));
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      final p1 = c + Offset(math.cos(a), math.sin(a)) * (r + 2);
      final p2 = c + Offset(math.cos(a), math.sin(a)) * (r + 7 * (1 - t) + 3);
      canvas.drawLine(
          p1,
          p2,
          Paint()
            ..strokeWidth = 2.5
            ..strokeCap = StrokeCap.round
            ..color = _gold.withValues(alpha: 1 - t * 0.5));
    }
  }

  @override
  bool shouldRepaint(_BurstPainter o) => o.t != t;
}

class _RollSheet extends StatelessWidget {
  const _RollSheet();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget strip(String title, String note, List<Widget> frames, List<String> times) =>
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.surfaceLine),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: p.ink)),
            Text(note, style: TextStyle(fontSize: 11, color: p.inkSoft)),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < frames.length; i++)
                  Column(children: [
                    frames[i],
                    Text(times[i], style: TextStyle(fontSize: 9.5, color: p.inkSoft)),
                  ]),
              ],
            ),
          ]),
        );

    const ts = [0.0, 0.25, 0.5, 0.75, 1.0];
    return Scaffold(
      appBar: AppBar(title: const Text('Dice roll options')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (final r in _rolls.values)
            strip(r.$1, r.$2, [
              for (var i = 0; i < 5; i++) r.$3(ts[i], r.$4[i]),
            ], const ['start', '¼', '½', '¾', 'result']),
          strip(
            '+  Rolled a 6',
            'Add-on for any option: gold burst + "Again!" tag.',
            [for (var i = 0; i < 5; i++) _sixFrame(i)],
            const ['land', '', 'burst', '', 'tag'],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Turn-timer options, each at three moments.
// ---------------------------------------------------------------------------
enum _Timer { ring, cardEdge, lateWarning, bar }

const _timerInfo = {
  _Timer.ring: ('T1  Ring round the die (today)',
      'Always visible for the full 5 s; quietly counts down.'),
  _Timer.cardEdge: ('T2  Card-edge timer',
      "The player card's border runs down; the die stays clean."),
  _Timer.lateWarning: ('T3  Calm, then warn',
      'Nothing shown at first. Last 3 s: ring + 3-2-1 badge + nudge.'),
  _Timer.bar: ('T4  Bar under the name',
      'Thin bar inside the card shrinks; turns orange near the end.'),
};

Color _urgency(double left) =>
    left > 0.5 ? _red : (left > 0.25 ? _orange : const Color(0xFFD32F2F));

class _MiniCard extends StatelessWidget {
  final _Timer kind;
  final double left; // fraction of time left
  final int secondsLeft;
  const _MiniCard(this.kind, this.left, this.secondsLeft);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final showRing = kind == _Timer.ring ||
        (kind == _Timer.lateWarning && secondsLeft <= 3);
    final ringColor = kind == _Timer.lateWarning
        ? (secondsLeft <= 1 ? const Color(0xFFD32F2F) : _orange)
        : _deep(_red);
    final nudge = kind == _Timer.lateWarning && secondsLeft <= 1;

    Widget die = const _Die(0, size: 30);
    if (nudge) die = Transform.rotate(angle: -0.25, child: die);
    die = SizedBox(
      width: 42,
      height: 42,
      child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
        if (showRing)
          CustomPaint(
              size: const Size(42, 42),
              painter: _ArcPainter(
                  kind == _Timer.lateWarning ? secondsLeft / 3 : left, ringColor, 3)),
        die,
        if (kind == _Timer.lateWarning && secondsLeft <= 3)
          Positioned(
            right: -4,
            top: -4,
            child: Container(
              width: 17,
              height: 17,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: ringColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5)),
              child: Text('$secondsLeft',
                  style: const TextStyle(
                      color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w900)),
            ),
          ),
      ]),
    );

    final card = Container(
      height: 58,
      padding: const EdgeInsets.symmetric(horizontal: 7),
      decoration: BoxDecoration(
        color: Color.lerp(p.surface, _red, 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: kind == _Timer.cardEdge ? _red.withValues(alpha: 0.2) : _red,
            width: kind == _Timer.cardEdge ? 2.5 : 2),
      ),
      child: Row(children: [
        const SizedBox(width: 3),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Asha',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5, color: p.ink)),
              if (kind == _Timer.bar) ...[
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: left,
                    minHeight: 4,
                    color: _urgency(left),
                    backgroundColor: _red.withValues(alpha: 0.15),
                  ),
                ),
              ],
            ],
          ),
        ),
        die,
      ]),
    );

    if (kind != _Timer.cardEdge) return card;
    return CustomPaint(
      foregroundPainter: _CardEdgePainter(left, _urgency(left)),
      child: card,
    );
  }
}

class _ArcPainter extends CustomPainter {
  final double progress;
  final Color color;
  final double width;
  _ArcPainter(this.progress, this.color, this.width);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - width / 2;
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = color.withValues(alpha: 0.15));
    canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..color = color);
  }

  @override
  bool shouldRepaint(_ArcPainter o) => true;
}

class _CardEdgePainter extends CustomPainter {
  final double left;
  final Color color;
  _CardEdgePainter(this.left, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final rr = RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(1.25), const Radius.circular(14));
    final metric = (Path()..addRRect(rr)).computeMetrics().first;
    // Start at top-centre, run clockwise.
    final start = metric.length * 0.0;
    final len = metric.length * left;
    final path = metric.extractPath(start, start + len);
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = color);
  }

  @override
  bool shouldRepaint(_CardEdgePainter o) => true;
}

class _TimerSheet extends StatelessWidget {
  const _TimerSheet();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    const moments = [(1.0, 5, '5 s left'), (0.5, 3, '3 s left'), (0.15, 1, '1 s left')];
    return Scaffold(
      appBar: AppBar(title: const Text('Turn timer options')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (final k in _Timer.values)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.surfaceLine),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_timerInfo[k]!.$1,
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: p.ink)),
                Text(_timerInfo[k]!.$2, style: TextStyle(fontSize: 11, color: p.inkSoft)),
                const SizedBox(height: 8),
                Row(children: [
                  for (var i = 0; i < moments.length; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: Column(children: [
                        _MiniCard(k, moments[i].$1, moments[i].$2),
                        const SizedBox(height: 3),
                        Text(moments[i].$3,
                            style: TextStyle(fontSize: 9.5, color: p.inkSoft)),
                      ]),
                    ),
                  ],
                ]),
              ]),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Harness
// ---------------------------------------------------------------------------
Directory _fontsDir() {
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 6; i++) {
    for (final p in ['material_fonts', 'artifacts/material_fonts']) {
      final d = Directory('${dir.path}/$p');
      if (d.existsSync()) return d;
    }
    dir = dir.parent;
  }
  throw StateError('material_fonts not found');
}

Future<void> _loadFonts() async {
  final dir = _fontsDir();
  Future<ByteData> read(String n) async =>
      ByteData.view((await File('${dir.path}/$n').readAsBytes()).buffer);
  final roboto = FontLoader('Roboto');
  for (final w in ['regular', 'medium', 'bold', 'black']) {
    roboto.addFont(read('roboto-$w.ttf'));
  }
  await roboto.load();
  await (FontLoader('MaterialIcons')..addFont(read('materialicons-regular.otf')))
      .load();
}

void main() {
  autoUpdateGoldenFiles = true;
  setUpAll(_loadFonts);

  final sheets = {'1_roll_animations': const _RollSheet(), '2_turn_timers': const _TimerSheet()};
  for (final e in sheets.entries) {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('${e.key} (${mode.name})', (tester) async {
        debugDisableShadows = false;
        try {
          tester.view.physicalSize =
              Size(720, e.key.startsWith('1_') ? 1960 : 1600);
          tester.view.devicePixelRatio = 2;
          const pad = FakeViewPadding(top: 48, bottom: 32);
          tester.view.padding = pad;
          tester.view.viewPadding = pad;
          addTearDown(tester.view.reset);
          final key = GlobalKey();
          await tester.pumpWidget(RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: mode,
              home: e.value,
            ),
          ));
          await tester.pump(const Duration(milliseconds: 300));
          await expectLater(find.byKey(key),
              matchesGoldenFile('../../screenshots/mockups/dice/${mode.name}/${e.key}.png'));
        } finally {
          debugDisableShadows = true;
        }
      });
    }
  }
}

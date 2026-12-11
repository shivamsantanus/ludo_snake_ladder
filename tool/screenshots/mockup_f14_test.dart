// F14 review renders: Ludo motion polish. MOCKUP ONLY, no app code changes.
//
//   flutter test tool/screenshots/mockup_f14_test.dart
//   sh tool/screenshots/make_f14_demos.sh
//
// Five animated sheets, each a "Now" column (today's exact timings, copied
// from lib/) beside the candidate motions, all on the real board, cards, die
// painter and token style (Classic theme). The token sheets crop the board to
// the part where the action is:
//   1. dice    die handoff on a turn change     (Now · Glide · Toss · Pop)
//   2. moves   a 5-cell then 4-cell move         (Now · Glide · Hops · Skip)
//   3. enter   leaving the yard on a 6           (Now · Leap · Pop)
//   4. home    the last hops into the centre     (Now · Leap + burst · Swirl)
//   5. capture the captured token's retreat      (Now · Rewind · Knock-out)
//   6. real    the REAL LudoScreen after F14 (picks 1C 2C 3A 4A 5B, now in lib/),
//              playing a scripted turn: capture → leave the yard → home →
//              a plain move that passes the die to green.
// In 3-5 the option columns move the mover with sheet 2's "Hops" so only the
// special moment differs.
//
// Frames (50 fps) → screenshots/mockups/f14/anim/<sheet>/f_000.png …; the
// script joins them into MP4 (real speed + half speed) and GIF.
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
import 'package:ludo_snake_ladder/cosmetics/dice_styles.dart';
import 'package:ludo_snake_ladder/cosmetics/token_skin.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_board.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_models.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_player_card.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/theme/board_skin.dart';

const double _fps = 50;
const double _dpr = 2.0;

String get _out => '${Directory.current.path}/screenshots/mockups/f14';

// ---------------------------------------------------------------------------
// Fixtures
// ---------------------------------------------------------------------------

const _players4 = [
  Player(id: 'p0', name: 'Asha', color: AppColors.playerRed),
  Player(id: 'p1', name: 'Ben', color: AppColors.playerGreen),
  Player(id: 'p2', name: 'Chen', color: AppColors.playerAmber),
  Player(id: 'p3', name: 'Bot 4', color: AppColors.playerBlue, isBot: true),
];

const _pid = {
  LudoColor.red: 'p0',
  LudoColor.green: 'p1',
  LudoColor.yellow: 'p2',
  LudoColor.blue: 'p3',
};

/// A board whose tokens sit at [steps] (`'p0': [s0, s1, s2, s3]`), with the
/// tokens in [hide] (`(color, id)`) removed: the overlay draws those.
LudoGame _board(Map<String, List<int>> steps,
    {Set<(LudoColor, int)> hide = const {}, LudoColor turn = LudoColor.red}) {
  final game = LudoGame(_players4);
  steps.forEach((pid, list) {
    for (var i = 0; i < list.length; i++) {
      game.tokens[pid]![i].steps = list[i];
    }
  });
  for (final (color, id) in hide) {
    game.tokens[_pid[color]]!.removeWhere((t) => t.id == id);
  }
  game.currentPlayerIndex = LudoColor.values.indexOf(turn);
  return game;
}

ThemeData get _theme {
  final item = CosmeticCatalog.board('classic');
  return AppTheme.build(Brightness.light,
      skin: item.skinFor(Brightness.light),
      tokens: item.tokenSkin,
      dice: item.diceSkin);
}

// ---------------------------------------------------------------------------
// Board geometry (copied from LudoBoard, which keeps it private)
// ---------------------------------------------------------------------------

const List<List<int>> _sharedPath = [
  [6, 1], [6, 2], [6, 3], [6, 4], [6, 5], //
  [5, 6], [4, 6], [3, 6], [2, 6], [1, 6], //
  [0, 6], [0, 7], [0, 8], //
  [1, 8], [2, 8], [3, 8], [4, 8], [5, 8], //
  [6, 9], [6, 10], [6, 11], [6, 12], [6, 13], [6, 14], //
  [7, 14], //
  [8, 14], [8, 13], [8, 12], [8, 11], [8, 10], [8, 9], //
  [9, 8], [10, 8], [11, 8], [12, 8], [13, 8], //
  [14, 8], [14, 7], [14, 6], //
  [13, 6], [12, 6], [11, 6], [10, 6], [9, 6], //
  [8, 5], [8, 4], [8, 3], [8, 2], [8, 1], [8, 0], //
  [7, 0], [6, 0], //
];

const Map<LudoColor, List<List<int>>> _homeStretch = {
  LudoColor.red: [
    [7, 1],
    [7, 2],
    [7, 3],
    [7, 4],
    [7, 5],
    [7, 6]
  ],
  LudoColor.green: [
    [1, 7],
    [2, 7],
    [3, 7],
    [4, 7],
    [5, 7],
    [6, 7]
  ],
  LudoColor.yellow: [
    [7, 13],
    [7, 12],
    [7, 11],
    [7, 10],
    [7, 9],
    [7, 8]
  ],
  LudoColor.blue: [
    [13, 7],
    [12, 7],
    [11, 7],
    [10, 7],
    [9, 7],
    [8, 7]
  ],
};

const Map<LudoColor, List<Offset>> _yardSlots = {
  LudoColor.red: [Offset(2, 2), Offset(4, 2), Offset(2, 4), Offset(4, 4)],
  LudoColor.green: [Offset(11, 2), Offset(13, 2), Offset(11, 4), Offset(13, 4)],
  LudoColor.yellow: [
    Offset(11, 11), Offset(13, 11), Offset(11, 13), Offset(13, 13), //
  ],
  LudoColor.blue: [Offset(2, 11), Offset(4, 11), Offset(2, 13), Offset(4, 13)],
};

/// Centre, in grid cells, of token [id] of [color] at [steps].
Offset _at(LudoColor color, int id, int steps) {
  if (steps == totalStepsToFinish) return const Offset(7.5, 7.5);
  if (steps >= sharedPathLength) {
    final rc = _homeStretch[color]![steps - sharedPathLength];
    return Offset(rc[1] + 0.5, rc[0] + 0.5);
  }
  if (steps >= 1) {
    final rc = _sharedPath[(color.startIndex + steps - 1) % sharedPathLength];
    return Offset(rc[1] + 0.5, rc[0] + 0.5);
  }
  return _yardSlots[color]![id];
}

/// Every cell a token passes through from [from] to [to] steps (inclusive).
List<Offset> _route(LudoColor color, int id, int from, int to) => [
      for (var s = from;
          from <= to ? s <= to : s >= to;
          s += from <= to ? 1 : -1)
        _at(color, id, s),
    ];

// ---------------------------------------------------------------------------
// Motion maths
// ---------------------------------------------------------------------------

double _c01(double v) => v.clamp(0.0, 1.0).toDouble();
double _seg(double t, double start, double dur) => _c01((t - start) / dur);

/// The point [s] cells along [path] (0 = path[0], path.length-1 = the end).
Offset _along(List<Offset> path, double s) {
  if (s <= 0) return path.first;
  if (s >= path.length - 1) return path.last;
  final i = s.floor();
  return Offset.lerp(path[i], path[i + 1], s - i)!;
}

/// An `AnimatedPositioned` (easeOut, [dur]) retargeted at each event
/// `(time, target)`: each retarget starts from wherever the glide had got to.
/// This is exactly how today's board moves a token.
Offset _implicit(Offset init, List<(double, Offset)> events, double t,
    {double dur = 0.15}) {
  var from = init, to = init;
  var start = -1e9;
  Offset value(double at) => Offset.lerp(
      from, to, Curves.easeOut.transform(_c01((at - start) / dur)))!;
  for (final (at, target) in events) {
    if (at > t) break;
    final cur = value(at);
    from = cur;
    to = target;
    start = at;
  }
  return value(t);
}

/// A landing squash: 0 → peak → 0 over 0.22 s after [at].
double _squash(double t, double at, {double dur = 0.22}) {
  if (t < at) return 0;
  final v = (t - at) / dur;
  if (v >= 1) return 0;
  return math.sin(math.pi * v) * (1 - v) * 1.6;
}

/// One drawn token.
class _Sprite {
  final LudoColor color;
  final Offset pos; // grid cells
  final double lift; // in disc sizes
  final double scale;
  final double squash; // 0..1: wider + flatter
  final double turn; // radians
  const _Sprite(this.color, this.pos,
      {this.lift = 0, this.scale = 1, this.squash = 0, this.turn = 0});
}

/// Today's move: one cell per [step] s, each an easeOut 150 ms glide plus
/// TokenPiece's 200 ms hop arc (0.34 disc), then a rest.
_Sprite _nowMove(LudoColor c, List<Offset> path, double t, double t0,
    {double step = 0.3}) {
  final events = [
    for (var i = 1; i < path.length; i++) (t0 + (i - 1) * step, path[i]),
  ];
  var lift = 0.0;
  for (var i = 1; i < path.length; i++) {
    final v = _seg(t, t0 + (i - 1) * step, 0.2);
    if (v > 0 && v < 1) lift = 0.34 * math.sin(math.pi * v);
  }
  return _Sprite(c, _implicit(path.first, events, t), lift: lift);
}

/// Option "Hops": one hop per cell, [d] s each, no rest between, a parabola
/// of [h] discs, and a squash on the last landing.
_Sprite _hops(LudoColor c, List<Offset> path, double t, double t0,
    {double d = 0.18, double h = 0.32, double scale = 1}) {
  final n = path.length - 1;
  final s = _c01((t - t0) / (n * d)) * n;
  final frac = s - s.floor();
  final lift = s >= n || t < t0 ? 0.0 : h * 4 * frac * (1 - frac);
  return _Sprite(c, _along(path, s),
      lift: lift, scale: scale, squash: _squash(t, t0 + n * d) * 0.28);
}

/// When [_hops] lands.
double _hopsEnd(List<Offset> path, double t0, {double d = 0.18}) =>
    t0 + (path.length - 1) * d;

// ---------------------------------------------------------------------------
// Effects
// ---------------------------------------------------------------------------

sealed class _Fx {
  const _Fx();
}

/// An expanding, fading ring.
class _Ring extends _Fx {
  final Offset at;
  final Color color;
  final double r0, r1, p, width;
  const _Ring(this.at, this.color, this.r0, this.r1, this.p,
      {this.width = 0.12});
}

/// Sparks flying out and fading.
class _Sparks extends _Fx {
  final Offset at;
  final List<Color> colors;
  final int count;
  final double r1, p, size;
  final bool stars;
  const _Sparks(this.at, this.colors, this.p,
      {this.count = 8, this.r1 = 1.1, this.size = 0.12, this.stars = false});
}

/// A soft round glow.
class _Glow extends _Fx {
  final Offset at;
  final Color color;
  final double r, alpha;
  const _Glow(this.at, this.color, this.r, this.alpha);
}

class _Frame {
  final List<_Sprite> sprites;
  final List<_Fx> behind;
  final List<_Fx> front;
  const _Frame(this.sprites, {this.behind = const [], this.front = const []});
}

class _FxPainter extends CustomPainter {
  final List<_Fx> fx;
  final double cell;
  _FxPainter(this.fx, this.cell);

  @override
  void paint(Canvas canvas, Size size) {
    for (final fx in this.fx) {
      switch (fx) {
        case _Ring f:
          if (f.p <= 0 || f.p >= 1) break;
          final e = Curves.easeOut.transform(f.p);
          canvas.drawCircle(
            f.at * cell,
            (f.r0 + (f.r1 - f.r0) * e) * cell,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = f.width * cell * (1 - 0.5 * f.p)
              ..color = f.color.withValues(alpha: (1 - f.p) * 0.9),
          );
        case _Sparks f:
          if (f.p <= 0 || f.p >= 1) break;
          final e = Curves.easeOutCubic.transform(f.p);
          for (var i = 0; i < f.count; i++) {
            final a = 2 * math.pi * i / f.count - math.pi / 2;
            final r = (0.35 + (f.r1 - 0.35) * e) * (i.isEven ? 1 : 0.8);
            final c = f.at + Offset(math.cos(a), math.sin(a)) * r;
            final paint = Paint()
              ..color = f.colors[i % f.colors.length]
                  .withValues(alpha: _c01(1.6 * (1 - f.p)));
            final s = f.size * cell * (1 - 0.4 * f.p);
            if (f.stars) {
              _star(canvas, c * cell, s * 1.6, paint);
            } else {
              canvas.drawCircle(c * cell, s, paint);
            }
          }
        case _Glow f:
          if (f.alpha <= 0) break;
          final c = f.at * cell;
          canvas.drawCircle(
            c,
            f.r * cell,
            Paint()
              ..shader = RadialGradient(colors: [
                f.color.withValues(alpha: f.alpha),
                f.color.withValues(alpha: 0),
              ]).createShader(Rect.fromCircle(center: c, radius: f.r * cell)),
          );
      }
    }
  }

  static void _star(Canvas canvas, Offset c, double r, Paint p) {
    final path = Path();
    for (var i = 0; i < 8; i++) {
      final rr = i.isEven ? r : r * 0.35;
      final a = -math.pi / 2 + i * math.pi / 4;
      final pt = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    canvas.drawPath(path..close(), p);
  }

  @override
  bool shouldRepaint(_FxPainter old) => true;
}

// ---------------------------------------------------------------------------
// Token scenes
// ---------------------------------------------------------------------------

class _Variant {
  final String title;
  final String subtitle;
  final _Frame Function(double t) frame;
  const _Variant(this.title, this.subtitle, this.frame);
}

class _Scene {
  final String id;
  final double seconds;

  /// The visible part of the board, in grid cells.
  final Rect window;
  final LudoGame Function() board;
  final List<_Variant> variants;
  const _Scene(this.id, this.seconds, this.window, this.board, this.variants);
}

const _red = LudoColor.red;
const _green = LudoColor.green;
const _gold = Color(0xFFFFC83D);

_Scene _movesScene() {
  final m1 = _route(_red, 0, 3, 8);
  final m2 = _route(_red, 0, 8, 12);
  const a = 0.4, b = 2.6;
  _Frame two(_Sprite Function(List<Offset> p, double t0) move, double t) =>
      _Frame([t < b ? move(m1, a) : move(m2, b)]);

  /// Glide: one eased run through every cell, slightly raised.
  _Sprite glide(List<Offset> p, double t0, double t) {
    final n = p.length - 1;
    final dur = n * 0.14;
    final u = _seg(t, t0, dur);
    return _Sprite(_red, _along(p, n * Curves.easeInOutSine.transform(u)),
        lift: u > 0 && u < 1 ? 0.12 * math.sin(math.pi * u) : 0,
        squash: _squash(t, t0 + dur) * 0.18);
  }

  return _Scene(
    'moves',
    4.6,
    const Rect.fromLTWH(0, 0, 9, 9),
    () => _board({
      'p0': [3, 0, 0, 0],
      'p1': [30, 0, 0, 0],
      'p2': [0, 0, 0, 0],
      'p3': [20, 0, 0, 0],
    }, hide: {
      (_red, 0)
    }),
    [
      _Variant('Now', '150 ms hop + rest, 300 ms per cell',
          (t) => two((p, t0) => _nowMove(_red, p, t, t0), t)),
      _Variant('A · Glide', 'one smooth run, 140 ms per cell',
          (t) => two((p, t0) => glide(p, t0, t), t)),
      _Variant('B · Hops', 'a hop per cell, no rests, 180 ms',
          (t) => two((p, t0) => _hops(_red, p, t, t0), t)),
      _Variant('C · Skip', 'low quick hops, 130 ms per cell',
          (t) => two((p, t0) => _hops(_red, p, t, t0, d: 0.13, h: 0.18), t)),
    ],
  );
}

_Scene _enterScene() {
  final slot = _at(_red, 0, 0), start = _at(_red, 0, 1);
  const t0 = 0.5;
  return _Scene(
    'enter',
    2.0,
    const Rect.fromLTWH(0, 0, 9, 9),
    () => _board({
      'p0': [0, 0, 0, 0],
      'p1': [0, 0, 0, 0],
      'p2': [0, 0, 0, 0],
      'p3': [0, 0, 0, 0],
    }, hide: {
      (_red, 0)
    }),
    [
      _Variant(
          'Now',
          'one 150 ms jump',
          (t) => _Frame([
                _nowMove(_red, [slot, start], t, t0)
              ])),
      _Variant('A · Leap', 'high arc out, squash, colour ripple', (t) {
        const dur = 0.45;
        final u = _seg(t, t0, dur);
        const land = t0 + dur;
        return _Frame([
          _Sprite(_red,
              Offset.lerp(slot, start, Curves.easeInOutSine.transform(u))!,
              lift: 1.5 * 4 * u * (1 - u),
              scale: 1 + 0.25 * math.sin(math.pi * u),
              squash: _squash(t, land) * 0.45),
        ], behind: [
          _Ring(start, _red.color, 0.3, 1.3, _seg(t, land, 0.5), width: 0.14),
        ]);
      }),
      _Variant('B · Pop', 'shrinks out of the yard, pops in with sparks', (t) {
        final out = Curves.easeIn.transform(_seg(t, t0, 0.14));
        final inn = Curves.easeOutBack.transform(_seg(t, t0 + 0.14, 0.32));
        return _Frame([
          if (out < 1) _Sprite(_red, slot, scale: 1 - out),
          if (t >= t0 + 0.14) _Sprite(_red, start, scale: inn),
        ], front: [
          _Sparks(start, [_red.color, _gold], _seg(t, t0 + 0.14, 0.5),
              count: 10, r1: 1.2),
        ]);
      }),
    ],
  );
}

_Scene _homeScene() {
  final p = _route(_red, 0, 53, 57);
  final approach = p.sublist(0, p.length - 1); // the stretch cells
  final last = p[p.length - 2], centre = p.last;
  const t0 = 0.4;
  final reach = _hopsEnd(approach, t0); // when the last stretch cell is hit
  return _Scene(
    'home',
    2.6,
    const Rect.fromLTWH(1, 3, 9, 9),
    () => _board({
      'p0': [53, 0, 0, 0],
      'p1': [0, 0, 0, 0],
      'p2': [0, 0, 0, 0],
      'p3': [0, 0, 0, 0],
    }, hide: {
      (_red, 0)
    }),
    [
      _Variant('Now', 'the last hop is like any other',
          (t) => _Frame([_nowMove(_red, p, t, t0)])),
      _Variant('A · Leap + burst', 'big leap in, gold burst', (t) {
        if (t < reach) return _Frame([_hops(_red, approach, t, t0)]);
        const dur = 0.36;
        final u = _seg(t, reach, dur);
        final land = reach + dur;
        final b = _seg(t, land, 0.6);
        return _Frame([
          _Sprite(_red,
              Offset.lerp(last, centre, Curves.easeInOutSine.transform(u))!,
              lift: 0.9 * 4 * u * (1 - u),
              scale: 1 + 0.2 * math.sin(math.pi * u),
              squash: _squash(t, land) * 0.4),
        ], behind: [
          _Glow(centre, _gold, 1.6, 0.7 * math.sin(math.pi * b)),
          _Ring(centre, _gold, 0.5, 1.9, b, width: 0.16),
        ], front: [
          _Sparks(centre, const [_gold, Colors.white], b,
              count: 10, r1: 1.9, stars: true, size: 0.13),
        ]);
      }),
      _Variant('B · Swirl', 'circles the centre and settles, ring pulse', (t) {
        if (t < reach) return _Frame([_hops(_red, approach, t, t0)]);
        const dur = 0.55;
        final u = Curves.easeInOutSine.transform(_seg(t, reach, dur));
        // From the last lane cell, one turn round the centre, radius → 0.
        final a0 = math.atan2(last.dy - centre.dy, last.dx - centre.dx);
        final r0 = (last - centre).distance;
        final a = a0 + 2 * math.pi * u;
        final r = r0 * (1 - u);
        final land = reach + dur;
        return _Frame([
          _Sprite(_red, centre + Offset(math.cos(a), math.sin(a)) * r,
              lift: 0.25 * math.sin(math.pi * u),
              scale: 1 - 0.15 * math.sin(math.pi * u),
              squash: _squash(t, land) * 0.3),
        ], behind: [
          _Glow(centre, _red.color, 1.4,
              0.55 * math.sin(math.pi * _seg(t, land, 0.5))),
          _Ring(centre, _red.color, 0.45, 1.6, _seg(t, land, 0.55)),
          _Ring(centre, _gold, 0.45, 1.3, _seg(t, land + 0.12, 0.5),
              width: 0.08),
        ]);
      }),
    ],
  );
}

_Scene _captureScene() {
  // Red (steps 25) rolls a 3 and lands on green (steps 15).
  final mover = _route(_red, 0, 25, 28);
  final hit = mover.last;
  final back = _route(_green, 0, 15, 0); // retreat path, ends in its slot
  final slot = back.last;
  const t0 = 0.4;
  final victimAt = _at(_green, 0, 15);
  const landNow = t0 + 3 * 0.3; // engine waits stepDelay after the last hop
  final landOpt = _hopsEnd(mover, t0);

  /// A knocked token's jolt: a quick shake + squash on the hit.
  _Sprite jolt(double t, double at) {
    final v = _seg(t, at, 0.14);
    final shake = v > 0 && v < 1 ? math.sin(v * math.pi * 3) * (1 - v) : 0.0;
    return _Sprite(_green, victimAt + Offset(shake * 0.18, 0),
        squash: v > 0 && v < 1 ? math.sin(math.pi * v) * 0.7 : 0);
  }

  return _Scene(
    'capture',
    3.0,
    const Rect.fromLTWH(6, 0, 9, 10),
    () => _board({
      'p0': [25, 0, 0, 0],
      'p1': [15, 0, 0, 0],
      'p2': [0, 0, 0, 0],
      'p3': [0, 0, 0, 0],
    }, hide: {
      (_red, 0),
      (_green, 0)
    }),
    [
      _Variant('Now', 'a 150 ms glide retargeted every 35 ms', (t) {
        final events = [
          for (var k = 1; k < back.length; k++)
            (landNow + (k - 1) * 0.035, back[k]),
        ];
        return _Frame([
          _Sprite(_green, _implicit(victimAt, events, t)),
          _nowMove(_red, mover, t, t0),
        ]);
      }),
      _Variant('A · Rewind', 'knocked, then one smooth run back (0.75 s)', (t) {
        final go = landOpt + 0.14;
        const dur = 0.75;
        final u = _seg(t, go, dur);
        final n = back.length - 1;
        final victim = t < go
            ? jolt(t, landOpt)
            : _Sprite(
                _green, _along(back, n * Curves.easeInOutCubic.transform(u)),
                lift: u < 1 ? 0.15 * math.sin(math.pi * u) : 0,
                scale: 1 - 0.1 * math.sin(math.pi * u),
                squash: _squash(t, go + dur) * 0.3);
        return _Frame([
          victim,
          _hops(_red, mover, t, t0)
        ], behind: [
          _Ring(hit, _green.color, 0.3, 1.0, _seg(t, landOpt, 0.35)),
        ]);
      }),
      _Variant('B · Knock-out', 'flies back over the board, spinning (0.6 s)',
          (t) {
        final go = landOpt + 0.12;
        const dur = 0.6;
        final u = _seg(t, go, dur);
        final victim = t < go
            ? jolt(t, landOpt)
            : _Sprite(_green,
                Offset.lerp(victimAt, slot, Curves.easeInOutSine.transform(u))!,
                lift: 2.4 * 4 * u * (1 - u),
                scale: 1 + 0.3 * math.sin(math.pi * u),
                turn: 2 * math.pi * Curves.easeOut.transform(u),
                squash: _squash(t, go + dur) * 0.45);
        final red = _hops(_red, mover, t, t0);
        // In the air the knocked token passes over everything.
        return _Frame(u > 0 ? [red, victim] : [victim, red], behind: [
          _Ring(slot, _green.color, 0.3, 1.0, _seg(t, go + dur, 0.4)),
        ], front: [
          _Sparks(hit, const [Color(0xFFB0B0B0), Colors.white],
              _seg(t, landOpt, 0.45),
              count: 7, r1: 1.0, size: 0.16),
        ]);
      }),
    ],
  );
}

/// One cropped board with the scene's overlay at the clock's time.
class _BoardWindow extends StatelessWidget {
  final _Scene scene;
  final _Variant variant;
  final LudoGame game;
  final ValueNotifier<double> clock;
  final double width;
  const _BoardWindow(this.scene, this.variant, this.game, this.clock,
      {required this.width});

  @override
  Widget build(BuildContext context) {
    final w = scene.window;
    final cell = width / w.width;
    final side = 15 * cell;
    final disc = cell * 0.72;
    final style = context.tokenSkin.style;
    return SizedBox(
      width: width,
      height: w.height * cell,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: side,
          maxWidth: side,
          minHeight: side,
          maxHeight: side,
          child: Transform.translate(
            offset: -w.topLeft * cell,
            child: Stack(clipBehavior: Clip.none, children: [
              LudoBoard(game: game, onTokenTap: (_) {}, activeColor: _red),
              Positioned.fill(
                child: ValueListenableBuilder<double>(
                  valueListenable: clock,
                  builder: (context, t, _) {
                    final f = variant.frame(t);
                    return Stack(clipBehavior: Clip.none, children: [
                      Positioned.fill(
                          child:
                              CustomPaint(painter: _FxPainter(f.behind, cell))),
                      for (final s in f.sprites) _sprite(s, cell, disc, style),
                      Positioned.fill(
                          child:
                              CustomPaint(painter: _FxPainter(f.front, cell))),
                    ]);
                  },
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  static Widget _sprite(_Sprite s, double cell, double disc, TokenStyle style) {
    final c = s.pos * cell;
    final h = _c01(s.lift / 1.2); // shadow fade
    return Positioned(
      left: c.dx - disc / 2,
      top: c.dy - disc / 2,
      width: disc,
      height: disc,
      child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            // Contact shadow, as TokenPiece draws it.
            Transform.translate(
              offset: Offset(0, disc * 0.44),
              child: Opacity(
                opacity: 1 - 0.6 * h,
                child: Transform.scale(
                  scaleX: (1 - 0.35 * h) * s.scale,
                  scaleY: 1 - 0.55 * h,
                  child: SizedBox(
                    width: disc * 0.9,
                    height: disc * 0.34,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          colors: [Color(0x47000000), Color(0x00000000)],
                          stops: [0.1, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Transform.translate(
              offset: Offset(0, -disc * s.lift),
              child: Transform.scale(
                alignment: Alignment.bottomCenter,
                scaleX: s.scale * (1 + 0.22 * s.squash),
                scaleY: s.scale * (1 - 0.26 * s.squash),
                child: Transform.rotate(
                  angle: s.turn,
                  child: style.buildDisc(s.color.color, disc, TokenBoard.ludo),
                ),
              ),
            ),
          ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Die handoff scene
// ---------------------------------------------------------------------------

const _order = [
  LudoColor.red, LudoColor.green, LudoColor.yellow, LudoColor.blue, //
];
const double _hold = 1.1, _firstHandoff = 0.6;
const double _diceSeconds = _firstHandoff + 4 * _hold - 0.6; // back on red

int _turnAt(double t) {
  if (t < _firstHandoff) return 0;
  return (1 + ((t - _firstHandoff) / _hold).floor()) % 4;
}

double _handoffAt(int k) => _firstHandoff + (k - 1) * _hold; // k = 1..4

enum _DieMode { now, glide, toss, pop }

/// Where the overlay die is drawn this frame (column coordinates).
class _DieState {
  final Offset pos;
  final Color color;
  final double scale;
  final double turn;
  final double lift; // 0..1, for the shadow
  const _DieState(this.pos, this.color,
      {this.scale = 1, this.turn = 0, this.lift = 0});
}

class _DieColumn extends StatelessWidget {
  final ValueNotifier<double> clock;
  final ValueNotifier<_DieState?> die;
  final GlobalKey stackKey;
  final Map<LudoColor, GlobalKey> slotKeys;
  final LudoGame game;
  const _DieColumn(
      this.clock, this.die, this.stackKey, this.slotKeys, this.game);

  static const double width = 340;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: clock,
      builder: (context, t, _) {
        final active = _order[_turnAt(t)];
        game.currentPlayerIndex = LudoColor.values.indexOf(active);
        Widget card(LudoColor c) {
          final p = _players4[LudoColor.values.indexOf(c)];
          final on = c == active;
          return LudoPlayerCard(
            key: ValueKey('card-${c.name}'),
            name: p.name,
            isBot: p.isBot,
            color: c.color,
            active: on,
            dieOnRight: c == LudoColor.red || c == LudoColor.blue,
            tokensHome: c == LudoColor.green ? 1 : 0,
            status: on ? (p.isBot ? 'Thinking…' : 'Your roll') : null,
            die: on
                ? SizedBox.square(
                    key: slotKeys[c], dimension: LudoPlayerCard.dieSize)
                : null,
          );
        }

        int flex(LudoColor c) => c == active ? 3 : 2;
        return Stack(key: stackKey, clipBehavior: Clip.none, children: [
          SizedBox(
            width: width,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              _CardRow(card(LudoColor.red), card(LudoColor.green),
                  flex(LudoColor.red), flex(LudoColor.green)),
              const SizedBox(height: 12),
              SizedBox.square(
                dimension: width,
                child: LudoBoard(
                    game: game, onTokenTap: (_) {}, activeColor: active),
              ),
              const SizedBox(height: 12),
              _CardRow(card(LudoColor.blue), card(LudoColor.yellow),
                  flex(LudoColor.blue), flex(LudoColor.yellow)),
            ]),
          ),
          Positioned.fill(
            child: ValueListenableBuilder<_DieState?>(
              valueListenable: die,
              builder: (context, d, _) {
                if (d == null) return const SizedBox();
                const s = LudoPlayerCard.dieSize;
                final style = context.diceSkin.style;
                final tone = context.boardSkin.tonePlayer(d.color);
                return Stack(clipBehavior: Clip.none, children: [
                  if (d.lift > 0)
                    Positioned(
                      left: d.pos.dx - s * 0.45,
                      top: d.pos.dy + s * 0.35 + 10 * d.lift,
                      width: s * 0.9,
                      height: s * 0.3,
                      child: Opacity(
                        opacity: 1 - 0.5 * d.lift,
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: RadialGradient(colors: [
                              Color(0x55000000),
                              Color(0x00000000),
                            ]),
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    left: d.pos.dx - s / 2,
                    top: d.pos.dy - s / 2,
                    width: s,
                    height: s,
                    child: Transform.rotate(
                      angle: d.turn,
                      child: Transform.scale(
                        scale: d.scale,
                        child: CustomPaint(
                          painter:
                              DicePainter(style: style, color: tone, face: 0),
                        ),
                      ),
                    ),
                  ),
                ]);
              },
            ),
          ),
        ]);
      },
    );
  }
}

/// Copy of LudoScreen's `_CardRow`: the active card gets 3:2 and the split
/// animates over 260 ms.
class _CardRow extends StatelessWidget {
  final Widget left, right;
  final int leftFlex, rightFlex;
  const _CardRow(this.left, this.right, this.leftFlex, this.rightFlex);

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final share = (box.maxWidth - 10) * leftFlex / (leftFlex + rightFlex);
        return Row(children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            width: share,
            child: left,
          ),
          const SizedBox(width: 10),
          Expanded(child: right),
        ]);
      });
}

Color _hue(Color a, Color b, double t) =>
    HSVColor.lerp(HSVColor.fromColor(a), HSVColor.fromColor(b), t)!.toColor();

/// Tracks one die-handoff column across frames.
class _DieTrack {
  final _DieMode mode;
  final ValueNotifier<_DieState?> die = ValueNotifier(null);
  final GlobalKey stackKey = GlobalKey();
  final Map<LudoColor, GlobalKey> slotKeys = {
    for (final c in LudoColor.values) c: GlobalKey(),
  };
  final Map<LudoColor, Offset> lastSlot = {};
  _DieTrack(this.mode);

  Offset? _slot(LudoColor c) {
    final box = slotKeys[c]!.currentContext?.findRenderObject() as RenderBox?;
    final stack = stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || stack == null) return null;
    return box.localToGlobal(box.size.center(Offset.zero), ancestor: stack);
  }

  void update(double t) {
    final k = _turnAt(t);
    final now = _order[k];
    final live = _slot(now);
    if (live == null) return;
    lastSlot[now] = live;
    // Which handoff are we in (if any)? k == 0 after the loop's last one.
    final idx =
        t < _firstHandoff ? 0 : 1 + ((t - _firstHandoff) / _hold).floor();
    final h = idx >= 1 ? _handoffAt(idx) : -1e9;
    final prev = _order[(k + 3) % 4];
    final from = lastSlot[prev] ?? live;
    final dt = t - h;
    final newC = now.color, oldC = prev.color;
    switch (mode) {
      case _DieMode.now:
        die.value = _DieState(live, newC);
      case _DieMode.glide:
        const dur = 0.42;
        final u = _c01(dt / dur);
        final e = Curves.easeInOutCubic.transform(u);
        die.value = _DieState(Offset.lerp(from, live, e)!, _hue(oldC, newC, e),
            scale: 1 + 0.12 * math.sin(math.pi * u),
            lift: math.sin(math.pi * u) * 0.6);
      case _DieMode.toss:
        const dur = 0.55;
        final u = _c01(dt / dur);
        final e = Curves.easeInOutSine.transform(u);
        // Bow toward the board's centre, like a toss across the table.
        final mid = Offset.lerp(from, live, 0.5)!;
        const centre =
            Offset(_DieColumn.width / 2, 68 + 12 + _DieColumn.width / 2);
        final ctrl = mid + (centre - mid) * 0.3;
        final pos = Offset.lerp(
            Offset.lerp(from, ctrl, e)!, Offset.lerp(ctrl, live, e)!, e)!;
        final land = _squash(t, h + dur);
        die.value = _DieState(pos, _hue(oldC, newC, e),
            scale: (1 + 0.45 * math.sin(math.pi * u)) * (1 - 0.1 * land),
            turn: 2 * math.pi * e,
            lift: math.sin(math.pi * u));
      case _DieMode.pop:
        if (dt < 0.13) {
          die.value = _DieState(from, oldC,
              scale: 1 - Curves.easeIn.transform(_c01(dt / 0.13)));
        } else {
          die.value = _DieState(live, newC,
              scale: Curves.easeOutBack.transform(_c01((dt - 0.13) / 0.3)));
        }
    }
  }
}

// ---------------------------------------------------------------------------
// Sheet, surface, fonts, capture
// ---------------------------------------------------------------------------

Widget _labelled(String title, String subtitle, Widget child) => Padding(
      padding: const EdgeInsets.all(10),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(title,
            style: const TextStyle(
                fontFamily: AppTextStyles.fontFamily,
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Color(0xFF222222))),
        Text(subtitle,
            style: const TextStyle(
                fontFamily: AppTextStyles.fontFamily,
                fontSize: 12,
                color: Color(0xFF666666))),
        const SizedBox(height: 6),
        child,
      ]),
    );

Widget _app(GlobalKey key, Widget body) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _theme,
        home: Material(
          color: Colors.white,
          child: Align(
            alignment: Alignment.topLeft,
            child: body,
          ),
        ),
      ),
    );

void _surface(WidgetTester tester, Size size) {
  tester.view.physicalSize = size * _dpr;
  tester.view.devicePixelRatio = _dpr;
  addTearDown(tester.view.reset);
}

Directory _materialFontsDir() {
  final candidates = <String>[];
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    candidates.add('$root/bin/cache/artifacts/material_fonts');
  }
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

Directory _framesDir(String name) {
  final dir = Directory('$_out/anim/$name')..createSync(recursive: true);
  for (final f in dir.listSync().whereType<File>()) {
    if (f.path.endsWith('.png')) f.deleteSync();
  }
  return dir;
}

String _frame(Directory dir, int i) =>
    '${dir.path}/f_${i.toString().padLeft(3, '0')}.png';

void main() {
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final make in [_movesScene, _enterScene, _homeScene, _captureScene]) {
    final scene = make();
    testWidgets('${scene.id} frames', (tester) async {
      debugDisableShadows = false;
      try {
        const colW = 300.0;
        final colH = colW * scene.window.height / scene.window.width;
        _surface(
            tester, Size(scene.variants.length * (colW + 20), colH + 20 + 48));
        final key = GlobalKey();
        final clock = ValueNotifier<double>(0);
        await tester.pumpWidget(_app(
          key,
          Row(mainAxisSize: MainAxisSize.min, children: [
            for (final v in scene.variants)
              _labelled(v.title, v.subtitle,
                  _BoardWindow(scene, v, scene.board(), clock, width: colW)),
          ]),
        ));
        await tester.pump();
        final dir = _framesDir(scene.id);
        final frames = (scene.seconds * _fps).round();
        for (var i = 0; i < frames; i++) {
          clock.value = i / _fps;
          await tester.pump(Duration(microseconds: (1e6 / _fps).round()));
          await tester.runAsync(() => _snap(key, _frame(dir, i)));
        }
        print('${scene.id}: $frames frames → ${dir.path}');
        await tester.pumpWidget(const SizedBox());
      } finally {
        debugDisableShadows = true;
      }
    });
  }

  testWidgets('dice frames', (tester) async {
    debugDisableShadows = false;
    try {
      const modes = [
        (_DieMode.now, 'Now', 'teleports to the next card'),
        (_DieMode.glide, 'A · Glide', 'slides across, 420 ms'),
        (_DieMode.toss, 'B · Toss', 'tossed over the board, spinning, 550 ms'),
        (_DieMode.pop, 'C · Pop', 'shrinks out, pops into the next card'),
      ];
      const colH = 68 + 12 + _DieColumn.width + 12 + 68.0;
      _surface(tester,
          Size(modes.length * (_DieColumn.width + 20), colH + 20 + 48 + 40));
      final key = GlobalKey();
      final clock = ValueNotifier<double>(0);
      final tracks = [for (final m in modes) _DieTrack(m.$1)];
      // Mid-game boards, one per column (LudoBoard reads currentPlayerIndex).
      LudoGame game() => _board({
            'p0': [14, 33, 0, 0],
            'p1': [8, 54, 57, 0],
            'p2': [22, 0, 0, 0],
            'p3': [41, 3, 0, 0],
          });
      await tester.pumpWidget(_app(
        key,
        Padding(
          padding: const EdgeInsets.only(top: 20),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < modes.length; i++)
              _labelled(
                  modes[i].$2,
                  modes[i].$3,
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: _DieColumn(clock, tracks[i].die, tracks[i].stackKey,
                        tracks[i].slotKeys, game()),
                  )),
          ]),
        ),
      ));
      // Settle the first layout on red so every column knows red's slot.
      await tester.pump(const Duration(milliseconds: 500));
      for (final tr in tracks) {
        tr.update(0);
      }
      final dir = _framesDir('dice');
      final frames = (_diceSeconds * _fps).round();
      for (var i = 0; i < frames; i++) {
        final t = i / _fps;
        clock.value = t;
        await tester.pump(Duration(microseconds: (1e6 / _fps).round()));
        for (final tr in tracks) {
          tr.update(t);
        }
        await tester.pump(Duration.zero);
        await tester.runAsync(() => _snap(key, _frame(dir, i)));
      }
      print('dice: $frames frames → ${dir.path}');
      await tester.pumpWidget(const SizedBox());
    } finally {
      debugDisableShadows = true;
    }
  });

  // 6. The real screen, driven through the engine (forced rolls, so the die
  //    shows the face without its toss).
  testWidgets('real frames', (tester) async {
    debugDisableShadows = false;
    try {
      const phone = Size(360, 800);
      _surface(tester, phone);
      final key = GlobalKey();
      final game = _board({
        'p0': [25, 0, 52, 0],
        'p1': [15, 0, 0, 0],
        'p2': [0, 0, 0, 0],
        'p3': [0, 0, 0, 0],
      })
        ..autoMoveAfter = const Duration(seconds: 30);
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _theme,
          home: LudoScreen(players: _players4, existingGame: game),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 500));

      // (roll, token to pick or null). Each waits until the game is ready,
      // then a short beat.
      final script = <(int, int?)>[
        (3, 0), // red 25 → 28 captures green
        (6, 1), // a 6: leap token 1 out of the yard
        (5, 2), // token 2 from 52 into the centre
        (2, 0), // a plain move; the turn passes to green
      ];
      var next = 0;
      int? pick;
      double readySince = -1;
      final dir = _framesDir('real');
      const seconds = 10.5;
      final frames = (seconds * _fps).round();
      for (var i = 0; i < frames; i++) {
        final t = i / _fps;
        final ready = pick != null ? game.awaitingTokenChoice : game.canRoll;
        if (next < script.length || pick != null) {
          if (!ready) {
            readySince = -1;
          } else if (readySince < 0) {
            readySince = t;
          } else if (t - readySince >= 0.35) {
            if (pick != null) {
              game.selectToken(game.movableTokenById(pick)!);
              pick = null;
            } else {
              final (roll, choose) = script[next++];
              game.rollDice(forceRoll: roll);
              pick = choose;
            }
            readySince = -1;
          }
        }
        await tester.pump(Duration(microseconds: (1e6 / _fps).round()));
        await tester.runAsync(() => _snap(key, _frame(dir, i), ratio: 2));
      }
      print('real: $frames frames → ${dir.path}');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 31));
    } finally {
      debugDisableShadows = true;
    }
  });
}

// F16 review renders: see every token + play on for places.
//
//   flutter test tool/screenshots/mockup_f16_test.dart
//   sh tool/screenshots/make_f16_demos.sh
//
// Mockup only: the real board (LudoBoard, Classic theme) is drawn with NO
// tokens, and real TokenPiece discs are laid over it here, so each option's
// layout can be compared without touching lib/.
//
// 1. Fan-out: one mid-game board, red to move after a 6. Shared cells: 2 red
//    on a plain cell, 3 colours on a star, 3 green in the home lane, 2 red +
//    2 blue on a star, 2 yellow on a plain cell. Today vs three fan options.
//    → screenshots/mockups/f16/fan_board.png, fan_zoom.png
// 2. Home triangles: red 4 home, green 3, blue 2, yellow 1. Today (one
//    stacked disc) vs three slot layouts. → home_zoom.png, home_board.png
// 3. Home burst (animated): the F14 leap + gold burst into a slot, the burst
//    at the medallion vs on the slot. → anim/burst/, demo_burst.mp4/.gif
// 4. Play on: a 4-player game where red finished 1st and yellow 2nd; three
//    looks for a finished player's card, and the results screen.
//    → placements.png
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
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/cosmetics/cosmetic_catalog.dart';
import 'package:ludo_snake_ladder/cosmetics/token_piece.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_board.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_medal.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_models.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_player_card.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/theme/board_skin.dart';
import 'package:ludo_snake_ladder/widgets/game_dock.dart';
import 'package:ludo_snake_ladder/widgets/game_result_view.dart';

// ---------------------------------------------------------------------------
// Fixtures
// ---------------------------------------------------------------------------

const _players4 = [
  Player(id: 'p0', name: 'Asha', color: AppColors.playerRed),
  Player(id: 'p1', name: 'Ben', color: AppColors.playerGreen),
  Player(id: 'p2', name: 'Chen', color: AppColors.playerAmber),
  Player(id: 'p3', name: 'Bot 4', color: AppColors.playerBlue, isBot: true),
];

/// A game whose board draws no tokens (the mock lays its own on top).
LudoGame _bareGame({int current = 0}) {
  final g = LudoGame(_players4);
  for (final list in g.tokens.values) {
    list.clear();
  }
  g.currentPlayerIndex = current;
  return g;
}

ThemeData _classic() {
  final item = CosmeticCatalog.board('classic');
  return AppTheme.build(Brightness.light,
      skin: item.skinFor(Brightness.light),
      tokens: item.tokenSkin,
      dice: item.diceSkin);
}

/// A token in the mock: colour, id (0–3), steps (as LudoToken), movable.
class _Tok {
  final LudoColor color;
  final int id;
  final int steps;
  final bool movable;
  const _Tok(this.color, this.id, this.steps, {this.movable = false});
  LudoToken get model => LudoToken(color: color, id: id, steps: steps);
}

// Copies of LudoBoard's private tables (grid cells, [row, col]).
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
  LudoColor.red: [[7, 1], [7, 2], [7, 3], [7, 4], [7, 5], [7, 6]],
  LudoColor.green: [[1, 7], [2, 7], [3, 7], [4, 7], [5, 7], [6, 7]],
  LudoColor.yellow: [[7, 13], [7, 12], [7, 11], [7, 10], [7, 9], [7, 8]],
  LudoColor.blue: [[13, 7], [12, 7], [11, 7], [10, 7], [9, 7], [8, 7]],
};
const Map<LudoColor, List<Offset>> _yard = {
  LudoColor.red: [Offset(2, 2), Offset(4, 2), Offset(2, 4), Offset(4, 4)],
  LudoColor.green: [Offset(11, 2), Offset(13, 2), Offset(11, 4), Offset(13, 4)],
  LudoColor.yellow: [Offset(11, 11), Offset(13, 11), Offset(11, 13), Offset(13, 13)],
  LudoColor.blue: [Offset(2, 11), Offset(4, 11), Offset(2, 13), Offset(4, 13)],
};

Offset _cellCenter(LudoToken t) {
  if (t.isHome) return const Offset(7.5, 7.5);
  final hs = t.homeStretchIndex;
  if (hs != null) {
    final rc = _homeStretch[t.color]![hs];
    return Offset(rc[1] + 0.5, rc[0] + 0.5);
  }
  final si = t.sharedIndex;
  if (si != null) {
    final rc = _sharedPath[si];
    return Offset(rc[1] + 0.5, rc[0] + 0.5);
  }
  return _yard[t.color]![t.id];
}

/// Where a token is drawn: centre (cells) and disc diameter (cells).
typedef _Place = ({Offset at, double disc});

// ---------------------------------------------------------------------------
// Layout options
// ---------------------------------------------------------------------------

/// How the tokens sharing one cell are laid out (not used for home).
enum _Fan { today, grid, big, shingle }

const _fanTitle = {
  _Fan.today: 'Today',
  _Fan.grid: 'A · Small fan',
  _Fan.big: 'B · Big fan',
  _Fan.shingle: 'C · Coin stack',
};
const _fanSub = {
  _Fan.today: 'stacks, except 2+ colours on a star',
  _Fan.grid: '2 side by side, 3 triangle, 4 square · discs fit the cell',
  _Fan.big: 'same pattern, larger discs that overlap a little',
  _Fan.shingle: 'big discs, each shifted up-right · count by the edges',
};

/// How finished tokens sit in their colour's triangle.
enum _Home { today, row, arc, block }

const _homeTitle = {
  _Home.today: 'Today',
  _Home.row: 'A · Row on the edge',
  _Home.arc: 'B · Arc round the star',
  _Home.block: 'C · 2 x 2 block',
};
const _homeSub = {
  _Home.today: 'all on the centre: only the last shows',
  _Home.row: '4 in a line along the triangle\'s outer edge',
  _Home.arc: '4 on a curve hugging the medallion',
  _Home.block: '2 rows of 2, filled outer row first',
};

List<Offset> _fanPattern(int n, double s) => switch (n) {
      1 => [Offset.zero],
      2 => [Offset(-s, 0), Offset(s, 0)],
      3 => [Offset(0, -s * 0.95), Offset(-s, s * 0.8), Offset(s, s * 0.8)],
      4 => [Offset(-s, -s), Offset(s, -s), Offset(-s, s), Offset(s, s)],
      _ => [
          for (var i = 0; i < n; i++)
            Offset(math.cos(2 * math.pi * i / n - math.pi / 2),
                    math.sin(2 * math.pi * i / n - math.pi / 2)) *
                (s * 1.3)
        ],
    };

/// Red's slot offsets from the board centre (red's triangle is on the left);
/// other colours turn these by their triangle's side.
List<Offset> _homeRed(_Home h) => switch (h) {
      _Home.today => List.filled(4, Offset.zero),
      _Home.row => [
          for (final y in [-0.75, -0.25, 0.25, 0.75]) Offset(-1.18, y)
        ],
      _Home.arc => [
          for (final deg in [-31.5, -10.5, 10.5, 31.5])
            Offset(-math.cos(deg * math.pi / 180),
                    math.sin(deg * math.pi / 180)) *
                1.05
        ],
      _Home.block => const [
          Offset(-1.25, -0.22),
          Offset(-1.25, 0.22),
          Offset(-0.86, -0.22),
          Offset(-0.86, 0.22),
        ],
    };

double _homeDisc(_Home h) => switch (h) {
      _Home.today => 0.72,
      _Home.arc => 0.32,
      _ => 0.36,
    };

Offset _turn(LudoColor c, Offset o) => switch (c) {
      LudoColor.red => o,
      LudoColor.green => Offset(-o.dy, o.dx), // left → top
      LudoColor.yellow => Offset(-o.dx, -o.dy), // left → right
      LudoColor.blue => Offset(o.dy, -o.dx), // left → bottom
    };

Map<_Tok, _Place> _layout(List<_Tok> toks, _Fan fan, _Home home) {
  final out = <_Tok, _Place>{};
  // Home: slot = place in the colour's finish order (here: by id).
  for (final c in LudoColor.values) {
    final done = [
      for (final t in toks)
        if (t.color == c && t.model.isHome) t
    ]..sort((a, b) => a.id.compareTo(b.id));
    for (var i = 0; i < done.length; i++) {
      out[done[i]] = (
        at: const Offset(7.5, 7.5) + _turn(c, _homeRed(home)[i]),
        disc: _homeDisc(home),
      );
    }
  }
  final byCell = <Offset, List<_Tok>>{};
  for (final t in toks) {
    if (t.model.isHome) continue;
    byCell.putIfAbsent(_cellCenter(t.model), () => []).add(t);
  }
  byCell.forEach((center, group) {
    group.sort((a, b) {
      final c = a.color.index.compareTo(b.color.index);
      return c != 0 ? c : a.id.compareTo(b.id);
    });
    final n = group.length;
    if (n == 1) {
      out[group.first] = (at: center, disc: 0.72);
      return;
    }
    switch (fan) {
      case _Fan.today:
        final si = group.first.model.sharedIndex;
        final fanned = si != null &&
            safeCells.contains(si) &&
            group.map((t) => t.color).toSet().length > 1;
        for (var i = 0; i < n; i++) {
          final a = 2 * math.pi * i / n - math.pi / 2;
          out[group[i]] = fanned
              ? (at: center + Offset(math.cos(a), math.sin(a)) * 0.26, disc: 0.46)
              : (at: center, disc: 0.72);
        }
      case _Fan.grid:
        final p = _fanPattern(n, 0.23);
        for (var i = 0; i < n; i++) {
          out[group[i]] = (at: center + p[i], disc: 0.46);
        }
      case _Fan.big:
        final p = _fanPattern(n, 0.21);
        for (var i = 0; i < n; i++) {
          out[group[i]] = (at: center + p[i], disc: 0.58);
        }
      case _Fan.shingle:
        for (var i = 0; i < n; i++) {
          final k = i - (n - 1) / 2;
          out[group[i]] = (at: center + Offset(k * 0.12, -k * 0.12), disc: 0.62);
        }
    }
  });
  return out;
}

// Scenario 1: red to move after a 6 (every red token movable).
const _fanToks = [
  // 2 red on a plain cell (shared 4 = [6,5]) and 2 red on the star 47 [8,1].
  _Tok(LudoColor.red, 0, 5, movable: true),
  _Tok(LudoColor.red, 1, 5, movable: true),
  _Tok(LudoColor.red, 2, 48, movable: true),
  _Tok(LudoColor.red, 3, 48, movable: true),
  // Green on the star 8 [2,6]; 3 green in its home lane [2,7].
  _Tok(LudoColor.green, 0, 48),
  _Tok(LudoColor.green, 1, 53),
  _Tok(LudoColor.green, 2, 53),
  _Tok(LudoColor.green, 3, 53),
  // Yellow on the star 8; 2 yellow on a plain cell (shared 44 = [8,5]).
  _Tok(LudoColor.yellow, 0, 35),
  _Tok(LudoColor.yellow, 1, 19),
  _Tok(LudoColor.yellow, 2, 19),
  _Tok(LudoColor.yellow, 3, 0),
  // Blue on the star 8; 2 blue on the star 47 with the red pair.
  _Tok(LudoColor.blue, 0, 22),
  _Tok(LudoColor.blue, 1, 9),
  _Tok(LudoColor.blue, 2, 9),
  _Tok(LudoColor.blue, 3, 0),
];

// Scenario 2: red all home (1st), green 3 home, blue 2, yellow 1.
const _homeToks = [
  _Tok(LudoColor.red, 0, 57),
  _Tok(LudoColor.red, 1, 57),
  _Tok(LudoColor.red, 2, 57),
  _Tok(LudoColor.red, 3, 57),
  _Tok(LudoColor.green, 0, 57),
  _Tok(LudoColor.green, 1, 57),
  _Tok(LudoColor.green, 2, 57),
  _Tok(LudoColor.green, 3, 55, movable: true),
  _Tok(LudoColor.yellow, 0, 57),
  _Tok(LudoColor.yellow, 1, 30),
  _Tok(LudoColor.yellow, 2, 12),
  _Tok(LudoColor.yellow, 3, 0),
  _Tok(LudoColor.blue, 0, 57),
  _Tok(LudoColor.blue, 1, 57),
  _Tok(LudoColor.blue, 2, 40),
  _Tok(LudoColor.blue, 3, 0),
];

// ---------------------------------------------------------------------------
// Board with mock tokens
// ---------------------------------------------------------------------------

class _MockBoard extends StatelessWidget {
  final double side;
  final List<_Tok> toks;
  final _Fan fan;
  final _Home home;
  final LudoColor? active;

  /// Tokens left out (the burst demo draws its own moving one).
  final Set<_Tok> hide;

  const _MockBoard({
    required this.side,
    required this.toks,
    this.fan = _Fan.today,
    this.home = _Home.today,
    this.active = LudoColor.red,
    this.hide = const {},
  });

  @override
  Widget build(BuildContext context) {
    final cell = side / 15;
    final places = _layout(toks, fan, home);
    // Paint order: the active colour last (same rule as the board).
    final ordered = [...toks]..sort((a, b) {
        final aa = a.color == active ? 1 : 0, bb = b.color == active ? 1 : 0;
        if (aa != bb) return aa - bb;
        final c = a.color.index.compareTo(b.color.index);
        return c != 0 ? c : a.id.compareTo(b.id);
      });
    return SizedBox.square(
      dimension: side,
      child: Stack(clipBehavior: Clip.none, children: [
        LudoBoard(
            game: _bareGame(current: active?.index ?? 0),
            onTokenTap: (_) {},
            activeColor: active),
        for (final t in ordered)
          if (!hide.contains(t)) _piece(t, places[t]!, cell),
      ]),
    );
  }

  static Widget _piece(_Tok t, _Place p, double cell,
      {TokenPose pose = TokenPose.rest}) {
    final disc = p.disc * cell;
    final box = t.movable ? disc * 1.34 : disc;
    return Positioned(
      left: p.at.dx * cell - box / 2,
      top: p.at.dy * cell - box / 2,
      width: box,
      height: box,
      child: TokenPiece(
          color: t.color.color, discSize: disc, movable: t.movable, pose: pose),
    );
  }
}

// ---------------------------------------------------------------------------
// Sheet widgets
// ---------------------------------------------------------------------------

const double _dpr = 2.0;
const _ink = Color(0xFF222222);
const _soft = Color(0xFF666666);

/// A titled panel showing [child] (laid out at [size]) or a [window] of it
/// zoomed by [scale].
class _Panel extends StatelessWidget {
  final String title;
  final String subtitle;
  final Size size;
  final Widget child;
  final Rect? window;
  final double scale;
  final double width;
  const _Panel(this.title, this.subtitle, this.size, this.child,
      {this.window, this.scale = 1, required this.width});

  @override
  Widget build(BuildContext context) {
    final w = window;
    final view = w ?? Offset.zero & size;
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
          height: 32,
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
          width: view.width * scale,
          height: view.height * scale,
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: 0,
              maxWidth: double.infinity,
              minHeight: 0,
              maxHeight: double.infinity,
              child: Transform.translate(
                offset: -view.topLeft * scale,
                child: Transform.scale(
                  scale: scale,
                  alignment: Alignment.topLeft,
                  child: SizedBox.fromSize(size: size, child: child),
                ),
              ),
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

// ---------------------------------------------------------------------------
// Burst demo
// ---------------------------------------------------------------------------

const _gold = Color(0xFFFFC83D);

/// The F14 home leap's burst (copied from `_MoveFxPainter`): a gold glow and
/// ring behind, star sparks in front, at [at] (cells), [p] 0 → 1.
class _BurstPainter extends CustomPainter {
  final Offset at;
  final double p;
  final double cell;
  final bool front;
  _BurstPainter(this.at, this.p, this.cell, {required this.front});

  @override
  void paint(Canvas canvas, Size size) {
    if (p <= 0 || p >= 1) return;
    final c = at * cell;
    if (!front) {
      final alpha = 0.7 * math.sin(math.pi * p);
      final r = 1.6 * cell;
      canvas.drawCircle(
          c,
          r,
          Paint()
            ..shader = RadialGradient(colors: [
              _gold.withValues(alpha: alpha),
              _gold.withValues(alpha: 0),
            ]).createShader(Rect.fromCircle(center: c, radius: r)));
      final e = Curves.easeOut.transform(p);
      canvas.drawCircle(
          c,
          (0.5 + 1.4 * e) * cell,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.16 * cell * (1 - 0.5 * p)
            ..color = _gold.withValues(alpha: (1 - p) * 0.9));
      return;
    }
    final e = Curves.easeOutCubic.transform(p);
    const colors = [_gold, Colors.white];
    for (var i = 0; i < 10; i++) {
      final a = 2 * math.pi * i / 10 - math.pi / 2;
      final r = (0.35 + 1.55 * e) * (i.isEven ? 1 : 0.8) * cell;
      final pt = c + Offset(math.cos(a), math.sin(a)) * r;
      final paint = Paint()
        ..color = colors[i % 2].withValues(alpha: (1.6 * (1 - p)).clamp(0, 1));
      final s = 0.13 * cell * (1 - 0.4 * p);
      final path = Path();
      for (var k = 0; k < 8; k++) {
        final rr = k.isEven ? s * 1.6 : s * 0.56;
        final ang = -math.pi / 2 + k * math.pi / 4;
        final q = pt + Offset(math.cos(ang) * rr, math.sin(ang) * rr);
        k == 0 ? path.moveTo(q.dx, q.dy) : path.lineTo(q.dx, q.dy);
      }
      canvas.drawPath(path..close(), paint);
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => true;
}

/// Red's 4th token leaps from the last lane cell into its slot (F14 timing:
/// 360 ms leap, 600 ms burst), the burst at [burstAtSlot] ? slot : centre.
class _BurstBoard extends StatelessWidget {
  final double side;
  final _Home home;
  final bool burstAtSlot;
  final double t; // seconds into the loop
  const _BurstBoard(this.side, this.home, this.burstAtSlot, this.t);

  static const _loop = 2.0;
  static const _rest = 0.5, _leap = 0.36, _burst = 0.6;

  @override
  Widget build(BuildContext context) {
    final cell = side / 15;
    const mover = _Tok(LudoColor.red, 3, 57);
    final toks = [
      for (final t in _homeToks)
        if (t.color == LudoColor.red && t.id == 3) mover else t
    ];
    final slot = _layout(toks, _Fan.grid, home)[mover]!;
    const from = Offset(5.5, 7.5); // red's last lane cell [7,5]
    final u = ((t - _rest) / _leap).clamp(0.0, 1.0);
    final b = (t - _rest - _leap) / _burst;
    final before = t < _rest;
    final e = Curves.easeInOut.transform(u);
    final at = Offset.lerp(from, slot.at, e)!;
    final arc = 4 * u * (1 - u);
    final disc = 0.72 + (slot.disc - 0.72) * e;
    final burstAt = burstAtSlot ? slot.at : const Offset(7.5, 7.5);
    final land = u >= 1 && b < 0.25 ? math.sin(math.pi * b / 0.25) : 0.0;
    return SizedBox.square(
      dimension: side,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: _MockBoard(
            side: side,
            toks: toks,
            home: home,
            active: LudoColor.red,
            hide: const {mover},
          ),
        ),
        Positioned.fill(
            child: CustomPaint(
                painter: _BurstPainter(burstAt, b, cell, front: false))),
        _MockBoard._piece(
          mover,
          (at: before ? from : at, disc: before ? 0.72 : disc),
          cell,
          pose: TokenPose(lift: 0.55 * arc, scale: 1 + 0.25 * arc, squash: land),
        ),
        Positioned.fill(
            child: CustomPaint(
                painter: _BurstPainter(burstAt, b, cell, front: true))),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Placement cards
// ---------------------------------------------------------------------------

enum _Done { pill, medal, tag }

const _doneTitle = {
  _Done.pill: 'A · Place pill',
  _Done.medal: 'B · Medal',
  _Done.tag: 'C · Faded + tag',
};
const _doneSub = {
  _Done.pill: 'gold "1st" pill where the dots were',
  _Done.medal: 'medal replaces the avatar, "1st place" under the name',
  _Done.tag: 'card fades, a "1st" tag sits on its edge',
};

const _medal = [Color(0xFFF2B705), Color(0xFF9EA7AD), Color(0xFFCD7F32)];

String _ord(int n) => switch (n) { 1 => '1st', 2 => '2nd', 3 => '3rd', _ => '${n}th' };

/// A finished player's card, in [style].
class _DoneCard extends StatelessWidget {
  final _Done style;
  final String name;
  final Color color;
  final int place;
  final bool dieOnRight;
  const _DoneCard(this.style, this.name, this.color, this.place, this.dieOnRight);

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final medal = _medal[(place - 1).clamp(0, 2)];
    Widget avatar(Color c, Widget child) => Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color.lerp(c, Colors.white, 0.2)!, Color.lerp(c, Colors.black, 0.18)!],
            ),
            border: Border.all(color: Colors.white, width: 2),
          ),
          alignment: Alignment.center,
          child: child,
        );
    final letter = Text(name.characters.first,
        style: const TextStyle(
            color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17));
    final nameText = Text(name,
        maxLines: 1,
        style: TextStyle(
            fontWeight: FontWeight.w800, fontSize: 15, color: palette.ink));
    final align = dieOnRight ? CrossAxisAlignment.start : CrossAxisAlignment.end;

    late final Widget lead;
    late final Widget line;
    var fill = palette.surface;
    var opacity = 0.85;
    switch (style) {
      case _Done.pill:
        lead = avatar(color, letter);
        final pill = Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
              color: medal, borderRadius: BorderRadius.circular(9)),
          child: Text(_ord(place),
              style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  color: Colors.white)),
        );
        final done = Text('Finished',
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: palette.inkSoft));
        line = FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
              mainAxisSize: MainAxisSize.min,
              children: dieOnRight
                  ? [pill, const SizedBox(width: 5), done]
                  : [done, const SizedBox(width: 5), pill]),
        );
        opacity = 1;
      case _Done.medal:
        lead = avatar(
            medal,
            Text('$place',
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 19)));
        line = Text('${_ord(place)} place',
            style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: Color.lerp(medal, Colors.black, 0.35)));
        fill = Color.lerp(palette.surface, medal, 0.12)!;
        opacity = 1;
      case _Done.tag:
        lead = avatar(color, letter);
        line = Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < 4; i++)
            Container(
              width: 9,
              height: 9,
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(shape: BoxShape.circle, color: color),
            ),
        ]);
        opacity = 0.5;
    }
    final row = [
      lead,
      const SizedBox(width: 10),
      Expanded(
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: align,
            children: [nameText, const SizedBox(height: 4), line]),
      ),
    ];
    Widget card = Container(
      height: LudoPlayerCard.minHeight,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: style == _Done.medal ? medal : palette.surfaceLine,
            width: style == _Done.medal ? 1.5 : 1),
        boxShadow: const [
          BoxShadow(color: Color(0x143A342B), blurRadius: 10, offset: Offset(0, 4))
        ],
      ),
      child: Opacity(
        opacity: opacity,
        child: Row(children: dieOnRight ? row : row.reversed.toList()),
      ),
    );
    if (style == _Done.tag) {
      card = Stack(clipBehavior: Clip.none, children: [
        card,
        Positioned(
          top: -10,
          right: dieOnRight ? 12 : null,
          left: dieOnRight ? null : 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: medal,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white, width: 1.5),
            ),
            child: Text(_ord(place),
                style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: Colors.white)),
          ),
        ),
      ]);
    }
    return card;
  }
}

class _MockDie extends StatelessWidget {
  final Color accent;
  const _MockDie(this.accent);
  @override
  Widget build(BuildContext context) => Container(
        width: LudoPlayerCard.dieSize,
        height: LudoPlayerCard.dieSize,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: accent, width: 2),
        ),
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var r = 0; r < 2; r++)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (var c = 0; c < 2; c++)
                    Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color.lerp(accent, Colors.black, 0.3))),
                ],
              ),
          ],
        ),
      );
}

/// A Ludo screen in the play-on state: red 1st, yellow 2nd (both out of the
/// turn order), green to roll, blue still playing.
class _PlayOnScreen extends StatelessWidget {
  final _Done style;
  final _Home home;
  const _PlayOnScreen(this.style, this.home);

  static const _toks = [
    _Tok(LudoColor.red, 0, 57),
    _Tok(LudoColor.red, 1, 57),
    _Tok(LudoColor.red, 2, 57),
    _Tok(LudoColor.red, 3, 57),
    _Tok(LudoColor.yellow, 0, 57),
    _Tok(LudoColor.yellow, 1, 57),
    _Tok(LudoColor.yellow, 2, 57),
    _Tok(LudoColor.yellow, 3, 57),
    _Tok(LudoColor.green, 0, 57),
    _Tok(LudoColor.green, 1, 44),
    _Tok(LudoColor.green, 2, 20),
    _Tok(LudoColor.green, 3, 0),
    _Tok(LudoColor.blue, 0, 57),
    _Tok(LudoColor.blue, 1, 57),
    _Tok(LudoColor.blue, 2, 31),
    _Tok(LudoColor.blue, 3, 6),
  ];

  @override
  Widget build(BuildContext context) {
    Widget plain(String name, LudoColor c, int home, bool left,
            {bool active = false, bool bot = false}) =>
        LudoPlayerCard(
          name: name,
          isBot: bot,
          color: c.color,
          active: active,
          dieOnRight: left,
          tokensHome: home,
          status: active ? 'Your roll' : null,
          die: active ? _MockDie(c.color) : null,
        );
    Widget row(Widget l, Widget r, int lf, int rf) => Row(children: [
          Expanded(flex: lf, child: l),
          const SizedBox(width: 10),
          Expanded(flex: rf, child: r),
        ]);
    return Scaffold(
      appBar: AppBar(title: const Text('Ludo')),
      body: PaperBackground(
        deep: true,
        table: true,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 40, 12, 0),
          child: Column(children: [
            row(_DoneCard(style, 'Asha', LudoColor.red.color, 1, true),
                plain('Ben', LudoColor.green, 1, false, active: true), 2, 3),
            const SizedBox(height: 12),
            _MockBoard(
                side: 336,
                toks: _toks,
                fan: _Fan.grid,
                home: home,
                active: LudoColor.green),
            const SizedBox(height: 12),
            row(plain('Bot 4', LudoColor.blue, 2, true, bot: true),
                _DoneCard(style, 'Chen', LudoColor.yellow.color, 2, false), 2, 2),
          ]),
        ),
      ),
    );
  }
}

class _ResultsScreen extends StatelessWidget {
  const _ResultsScreen();
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Ludo')),
        body: PaperBackground(
          deep: true,
          table: true,
          child: GameResultView(
            winnerName: 'Asha',
            accent: LudoColor.red.color,
            standings: [
              ResultStanding(
                  rank: 1,
                  name: 'Asha',
                  color: LudoColor.red.color,
                  detail: 'Finished',
                  isWinner: true),
              ResultStanding(
                  rank: 2,
                  name: 'Chen',
                  color: LudoColor.yellow.color,
                  detail: 'Finished',
                  isWinner: false),
              ResultStanding(
                  rank: 3,
                  name: 'Ben',
                  color: LudoColor.green.color,
                  detail: 'Finished',
                  isWinner: false),
              ResultStanding(
                  rank: 4,
                  name: 'Bot 4',
                  color: LudoColor.blue.color,
                  detail: '3 / 4 home',
                  isWinner: false),
            ],
            onRematch: () {},
            onBackToMenu: () {},
          ),
        ),
      );
}

// ---------------------------------------------------------------------------
// Surface, fonts, capture (as mockup_f15_test.dart)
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
  const pad = FakeViewPadding(top: 24 * _dpr, bottom: 16 * _dpr);
  tester.view.padding = pad;
  tester.view.viewPadding = pad;
  addTearDown(tester.view.reset);
}

Widget _app(GlobalKey key, Widget home) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _classic(),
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

String get _out => '${Directory.current.path}/screenshots/mockups/f16';

Future<void> _still(WidgetTester tester, Size surface, Widget sheet,
    String name) async {
  debugDisableShadows = false;
  try {
    _surface(tester, surface);
    final key = GlobalKey();
    await tester.pumpWidget(_app(key, sheet));
    await tester.pump();
    // Let highlights / the result view's entrance settle into a pose.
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


ThemeData _themeFor(String id, Brightness b) {
  final item = CosmeticCatalog.board(id);
  return AppTheme.build(b,
      skin: item.skinFor(b), tokens: item.tokenSkin, dice: item.diceSkin);
}

const _themes = [
  ('classic', Brightness.light, 'Classic'),
  ('classic', Brightness.dark, 'Classic Night'),
  ('wood', Brightness.light, 'Wood'),
  ('neon', Brightness.light, 'Neon'),
  ('candy', Brightness.light, 'Candy'),
  ('ocean', Brightness.light, 'Ocean'),
];

// ---------------------------------------------------------------------------
// Round 2 (after picks: Small fan, Arc, burst on the slot): a finished
// player's award pops into their empty yard with a celebration and STAYS;
// their card takes the medal look. Two award looks.
// ---------------------------------------------------------------------------

enum _Award { medal, trophy }

const _awardTitle = {
  _Award.medal: 'A · Medal',
  _Award.trophy: 'B · Trophy',
};

/// The award in a finished player's yard: [place] 1–3 picks gold, silver,
/// bronze; [ribbon] is the player's colour.
class _AwardBadge extends StatelessWidget {
  final _Award look;
  final int place;
  final Color ribbon;
  final double size;
  const _AwardBadge(this.look, this.place, this.ribbon, this.size);

  @override
  Widget build(BuildContext context) {
    final metal = _medal[(place - 1).clamp(0, 2)];
    final light = Color.lerp(metal, Colors.white, 0.45)!;
    final deep = Color.lerp(metal, Colors.black, 0.3)!;
    final number = Text('$place',
        style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: size * 0.3,
            height: 1,
            shadows: [Shadow(color: deep, offset: const Offset(0, 1.5))]));
    switch (look) {
      case _Award.medal:
        final d = size * 0.66;
        return SizedBox.square(
          dimension: size,
          child: Stack(alignment: Alignment.topCenter, children: [
            // Ribbon tails in the player's colour.
            for (final dx in [-1.0, 1.0])
              Positioned(
                top: size * 0.02,
                left: size / 2 - size * 0.14 + dx * size * 0.11,
                child: Transform.rotate(
                  angle: dx * 0.32,
                  child: Container(
                    width: size * 0.28,
                    height: size * 0.5,
                    decoration: BoxDecoration(
                      color: Color.lerp(ribbon, Colors.black, dx > 0 ? 0.15 : 0),
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                  ),
                ),
              ),
            Positioned(
              bottom: 0,
              child: Container(
                width: d,
                height: d,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                      center: const Alignment(-0.35, -0.4),
                      colors: [light, metal, deep],
                      stops: const [0, 0.6, 1]),
                  border: Border.all(color: Colors.white, width: 2.5),
                  boxShadow: [
                    BoxShadow(
                        color: deep.withValues(alpha: 0.5),
                        offset: const Offset(0, 3))
                  ],
                ),
                alignment: Alignment.center,
                child: number,
              ),
            ),
          ]),
        );
      case _Award.trophy:
        return SizedBox.square(
          dimension: size,
          child: Stack(alignment: Alignment.center, children: [
            Icon(Icons.emoji_events_rounded,
                size: size * 1.02, color: Colors.white),
            ShaderMask(
              shaderCallback: (r) => LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [light, metal, deep]).createShader(r),
              child: Icon(Icons.emoji_events_rounded,
                  size: size * 0.92, color: Colors.white),
            ),
            Positioned(
              top: size * 0.2,
              child: Container(
                width: size * 0.34,
                height: size * 0.34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ribbon,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                alignment: Alignment.center,
                child: Text('$place',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: size * 0.2,
                        height: 1)),
              ),
            ),
          ]),
        );
    }
  }
}

/// Covers a finished colour's empty yard slots with the yard box colour (the
/// real board would just skip them) and shows the award, popped in by [pop].
class _YardAward extends StatelessWidget {
  final LudoColor color;
  final double cell;
  final _Award look;
  final int place;
  final double pop; // 0 → 1, easeOutBack applied by the caller
  const _YardAward(this.color, this.cell, this.look, this.place, this.pop);

  static const _box = {
    LudoColor.red: Offset(1, 1),
    LudoColor.green: Offset(10, 1),
    LudoColor.yellow: Offset(10, 10),
    LudoColor.blue: Offset(1, 10),
  };

  @override
  Widget build(BuildContext context) {
    final o = _box[color]! * cell;
    final size = cell * 3.0;
    return Positioned(
      left: o.dx,
      top: o.dy,
      width: 4 * cell,
      height: 4 * cell,
      child: Stack(alignment: Alignment.center, children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: context.boardSkin.ludoYardBox,
              borderRadius: BorderRadius.circular(cell * 0.45),
            ),
          ),
        ),
        if (pop > 0)
          Transform.scale(
            scale: pop,
            child: _AwardBadge(look, place, color.color, size),
          ),
      ]),
    );
  }
}

/// The finish celebration round the award: a big gold glow and ring, star
/// sparks, and confetti that bursts up and falls. [p] 0 → 1 over 1.4 s.
class _CelebratePainter extends CustomPainter {
  final Offset at; // cells
  final double p;
  final double cell;
  final bool front;
  _CelebratePainter(this.at, this.p, this.cell, {required this.front});

  static const _confetti = [
    Color(0xFFE53935), Color(0xFF43A047), Color(0xFFFBC02D),
    Color(0xFF1E88E5), Color(0xFFFFC83D), Colors.white,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (p <= 0 || p >= 1) return;
    final c = at * cell;
    if (!front) {
      final g = math.sin(math.pi * math.min(1, p * 1.6));
      final r = 3.0 * cell;
      canvas.drawCircle(
          c,
          r,
          Paint()
            ..shader = RadialGradient(colors: [
              _gold.withValues(alpha: 0.75 * g),
              _gold.withValues(alpha: 0),
            ]).createShader(Rect.fromCircle(center: c, radius: r)));
      final q = math.min(1.0, p / 0.6);
      final e = Curves.easeOut.transform(q);
      if (q < 1) {
        canvas.drawCircle(
            c,
            (1.0 + 2.4 * e) * cell,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 0.22 * cell * (1 - 0.5 * q)
              ..color = _gold.withValues(alpha: (1 - q) * 0.9));
      }
      return;
    }
    // Star sparks (first 0.6 of the time).
    final q = math.min(1.0, p / 0.55);
    if (q < 1) {
      final e = Curves.easeOutCubic.transform(q);
      for (var i = 0; i < 14; i++) {
        final a = 2 * math.pi * i / 14 - math.pi / 2;
        final r = (0.8 + 2.4 * e) * (i.isEven ? 1 : 0.78) * cell;
        final pt = c + Offset(math.cos(a), math.sin(a)) * r;
        final s = 0.2 * cell * (1 - 0.4 * q);
        final path = Path();
        for (var k = 0; k < 8; k++) {
          final rr = k.isEven ? s * 1.6 : s * 0.56;
          final ang = -math.pi / 2 + k * math.pi / 4;
          final pp = pt + Offset(math.cos(ang) * rr, math.sin(ang) * rr);
          k == 0 ? path.moveTo(pp.dx, pp.dy) : path.lineTo(pp.dx, pp.dy);
        }
        canvas.drawPath(
            path..close(),
            Paint()
              ..color = (i.isEven ? _gold : Colors.white)
                  .withValues(alpha: (1.6 * (1 - q)).clamp(0, 1)));
      }
    }
    // Confetti: up and out, then gravity.
    final rnd = math.Random(7);
    final t = p * 1.4; // seconds
    for (var i = 0; i < 30; i++) {
      final a = -math.pi / 2 + (rnd.nextDouble() - 0.5) * 2.4;
      final v = (4.5 + rnd.nextDouble() * 4) * cell; // per second
      final spin = (rnd.nextDouble() - 0.5) * 16;
      final pos = c +
          Offset(math.cos(a), math.sin(a)) * (v * t) +
          Offset(0, 0.5 * 14 * cell * t * t);
      final paint = Paint()
        ..color = _confetti[i % _confetti.length]
            .withValues(alpha: (2.5 * (1 - p)).clamp(0, 1));
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(spin * t);
      canvas.drawRect(
          Rect.fromCenter(
              center: Offset.zero,
              width: 0.32 * cell,
              height: 0.16 * cell * (0.4 + 0.6 * math.cos(spin * t).abs())),
          paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_CelebratePainter old) => true;
}

/// Red's last token leaps home (arc slot, burst on the slot), then red's
/// award pops into its yard with the celebration and stays; the red card
/// turns into the medal card and the turn passes to green.
class _FinishDemo extends StatelessWidget {
  final _Award look;
  final double t; // seconds
  const _FinishDemo(this.look, this.t);

  static const loop = 4.0;
  static const side = 336.0;
  static const _rest = 0.4, _leap = 0.36, _burst = 0.6, _popAt = 1.25;

  @override
  Widget build(BuildContext context) {
    const cell = side / 15;
    const mover = _Tok(LudoColor.red, 3, 57);
    const toks = [
      _Tok(LudoColor.red, 0, 57),
      _Tok(LudoColor.red, 1, 57),
      _Tok(LudoColor.red, 2, 57),
      mover,
      _Tok(LudoColor.green, 0, 30),
      _Tok(LudoColor.green, 1, 2),
      _Tok(LudoColor.green, 2, 0),
      _Tok(LudoColor.green, 3, 0),
      _Tok(LudoColor.yellow, 0, 57),
      _Tok(LudoColor.yellow, 1, 40),
      _Tok(LudoColor.yellow, 2, 0),
      _Tok(LudoColor.yellow, 3, 0),
      _Tok(LudoColor.blue, 0, 14),
      _Tok(LudoColor.blue, 1, 0),
      _Tok(LudoColor.blue, 2, 0),
      _Tok(LudoColor.blue, 3, 0),
    ];
    final slot = _layout(toks, _Fan.grid, _Home.arc)[mover]!;
    const from = Offset(5.5, 7.5);
    final u = ((t - _rest) / _leap).clamp(0.0, 1.0);
    final b = (t - _rest - _leap) / _burst;
    final e = Curves.easeInOut.transform(u);
    final arc = 4 * u * (1 - u);
    final land = u >= 1 && b < 0.25 ? math.sin(math.pi * b / 0.25) : 0.0;
    final at = t < _rest ? from : Offset.lerp(from, slot.at, e)!;
    final disc = t < _rest ? 0.72 : 0.72 + (slot.disc - 0.72) * e;
    final done = t >= _popAt;
    final popT = ((t - _popAt) / 0.5).clamp(0.0, 1.0);
    final pop = done ? Curves.easeOutBack.transform(popT) : 0.0;
    final cp = (t - _popAt) / 1.4;
    const yard = Offset(3, 3);

    Widget card(LudoColor c, String name, bool active) => LudoPlayerCard(
          name: name,
          isBot: false,
          color: c.color,
          active: active,
          dieOnRight: c == LudoColor.red,
          tokensHome: c == LudoColor.red ? 3 : 0,
          status: active ? (c == LudoColor.red ? 'Pick a token' : 'Their roll') : null,
          die: active ? _MockDie(c.color) : null,
        );
    final redCard = done
        ? Transform.scale(
            scale: 0.9 + 0.1 * pop,
            child: _DoneCard(_Done.medal, 'Asha', LudoColor.red.color, 1, true))
        : card(LudoColor.red, 'Asha', true);
    return SizedBox(
      width: side,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(flex: done ? 2 : 3, child: redCard),
          const SizedBox(width: 10),
          Expanded(flex: done ? 3 : 2, child: card(LudoColor.green, 'Ben', done)),
        ]),
        const SizedBox(height: 12),
        SizedBox.square(
          dimension: side,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(
              child: _MockBoard(
                side: side,
                toks: toks,
                fan: _Fan.grid,
                home: _Home.arc,
                active: done ? LudoColor.green : LudoColor.red,
                hide: const {mover},
              ),
            ),
            if (done) _YardAward(LudoColor.red, cell, look, 1, pop),
            Positioned.fill(
                child: CustomPaint(
                    painter: _BurstPainter(slot.at, b, cell, front: false))),
            Positioned.fill(
                child: CustomPaint(
                    painter: _CelebratePainter(yard, cp, cell, front: false))),
            _MockBoard._piece(
              mover,
              (at: at, disc: disc),
              cell,
              pose: TokenPose(
                  lift: 0.55 * arc, scale: 1 + 0.25 * arc, squash: land),
            ),
            Positioned.fill(
                child: CustomPaint(
                    painter: _BurstPainter(slot.at, b, cell, front: true))),
            Positioned.fill(
                child: CustomPaint(
                    painter: _CelebratePainter(yard, cp, cell, front: true))),
          ]),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Round 3 (2026-12-12): ornate medal designs, after the user's reference
// sheet (metallic gold, beaded rims, laurels, a star, octagons, ribbons).
// Original designs in that style; painted, so they scale from the yard (about
// 67 px) down to the card (38 px).
// ---------------------------------------------------------------------------

enum _MShape { round, octagon, scallop }

enum _MRibbon { neck, tails, band }

class _MedalSpec {
  final String name;
  final String sub;
  final _MShape shape;
  final _MRibbon ribbon;
  final bool beads;
  final bool laurel; // inside the rim
  final bool wreath; // laurel outside the medal
  final bool star; // a raised star plaque round the number
  final bool title; // "1ST" with small stars instead of a bare number
  const _MedalSpec(this.name, this.sub, this.shape, this.ribbon,
      {this.beads = false,
      this.laurel = false,
      this.wreath = false,
      this.star = false,
      this.title = false});
}

const _medalSpecs = [
  _MedalSpec('A · Laurel', 'beaded rim, laurel round the number, neck ribbon',
      _MShape.round, _MRibbon.neck,
      beads: true, laurel: true),
  _MedalSpec('B · Star', 'raised star on the disc, neck ribbon',
      _MShape.round, _MRibbon.neck,
      beads: true, star: true),
  _MedalSpec('C · Octagon', 'eight-sided badge, laurel, ribbon band behind',
      _MShape.octagon, _MRibbon.band,
      beads: true, laurel: true),
  _MedalSpec('D · Rosette', 'saw-tooth gold edge, two ribbon tails',
      _MShape.scallop, _MRibbon.tails,
      laurel: true),
  _MedalSpec('E · Seal', '"1ST" under three stars, two ribbon tails',
      _MShape.round, _MRibbon.tails,
      beads: true, title: true),
  _MedalSpec('F · Wreath', 'octagon inside an open laurel wreath, tails',
      _MShape.octagon, _MRibbon.tails,
      wreath: true),
];

/// hi, light, mid, dark, deep.
const _metals = {
  1: [Color(0xFFFFF6C2), Color(0xFFF6D873), Color(0xFFD5A534), Color(0xFF8E6516), Color(0xFF5A400C)],
  2: [Color(0xFFFFFFFF), Color(0xFFE6EBEF), Color(0xFFB3BCC3), Color(0xFF6C767E), Color(0xFF454D54)],
  3: [Color(0xFFFFE3C6), Color(0xFFE9AA73), Color(0xFFBF783C), Color(0xFF7A431E), Color(0xFF512C13)],
};

class _OrnateMedal extends StatelessWidget {
  final _MedalSpec spec;
  final int place;
  final Color ribbon;
  final double size;
  final bool bare; // no ribbon (the card)
  const _OrnateMedal(this.spec, this.place, this.ribbon, this.size,
      {this.bare = false});
  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size.square(size),
      painter: _OrnatePainter(spec, place, ribbon, bare));
}

class _OrnatePainter extends CustomPainter {
  final _MedalSpec spec;
  final int place;
  final Color ribbon;
  final bool bare;
  _OrnatePainter(this.spec, this.place, this.ribbon, this.bare);

  List<Color> get m => _metals[place.clamp(1, 3)]!;

  Shader _sheen(Rect r, {bool flip = false}) {
    final c = [m[2], m[0], m[1], m[2], m[3], m[2], m[1]];
    return LinearGradient(
      begin: flip ? Alignment.bottomRight : Alignment.topLeft,
      end: flip ? Alignment.topLeft : Alignment.bottomRight,
      colors: c,
      stops: const [0, 0.18, 0.32, 0.5, 0.72, 0.88, 1],
    ).createShader(r);
  }

  Path _shape(Offset c, double r) {
    switch (spec.shape) {
      case _MShape.round:
        return Path()..addOval(Rect.fromCircle(center: c, radius: r));
      case _MShape.octagon:
        final p = Path();
        for (var i = 0; i < 8; i++) {
          final a = math.pi / 8 + i * math.pi / 4;
          final q = c + Offset(math.cos(a), math.sin(a)) * r;
          i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
        }
        return p..close();
      case _MShape.scallop:
        final p = Path();
        const n = 40;
        for (var i = 0; i < n; i++) {
          final a = i * 2 * math.pi / n;
          final rr = i.isEven ? r : r * 0.9;
          final q = c + Offset(math.cos(a), math.sin(a)) * rr;
          i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
        }
        return p..close();
    }
  }

  Path _starPath(Offset c, double r, double inner) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final rr = i.isEven ? r : r * inner;
      final q = c + Offset(math.cos(a), math.sin(a)) * rr;
      i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
    }
    return p..close();
  }

  void _laurel(Canvas canvas, Offset c, double r, double leaf,
      {double from = 100, double to = 250}) {
    final fill = Paint()..color = m[3];
    final edge = Paint()
      ..color = m[1]
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.6, leaf * 0.12);
    for (final side in [1.0, -1.0]) {
      // Stem.
      final stem = Path();
      for (var d = from; d <= to; d += 4) {
        final a = (side > 0 ? d : 180 - d) * math.pi / 180;
        final q = c + Offset(math.cos(a), math.sin(a)) * r;
        d == from ? stem.moveTo(q.dx, q.dy) : stem.lineTo(q.dx, q.dy);
      }
      canvas.drawPath(
          stem,
          Paint()
            ..color = m[3]
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(0.8, leaf * 0.18));
      // Leaf pairs pointing up the branch.
      for (var d = from + 8; d <= to; d += 17) {
        final a = (side > 0 ? d : 180 - d) * math.pi / 180;
        final q = c + Offset(math.cos(a), math.sin(a)) * r;
        final tangent = a + (side > 0 ? -math.pi / 2 : math.pi / 2);
        for (final out in [1.0, -1.0]) {
          canvas.save();
          canvas.translate(q.dx, q.dy);
          canvas.rotate(tangent + out * 0.55 * side);
          final rect = Rect.fromCenter(
              center: Offset(leaf * 0.55, 0), width: leaf * 1.1, height: leaf * 0.48);
          canvas.drawOval(rect, fill);
          canvas.drawOval(rect, edge);
          canvas.restore();
        }
      }
    }
  }

  void _text(Canvas canvas, Offset c, String s, double fs, {double dy = 0}) {
    TextPainter tp(Color col) => TextPainter(
          text: TextSpan(
              text: s,
              style: TextStyle(
                  fontFamily: AppTextStyles.fontFamily,
                  fontSize: fs,
                  fontWeight: FontWeight.w900,
                  height: 1,
                  color: col)),
          textDirection: TextDirection.ltr,
        )..layout();
    final light = tp(m[0]);
    final dark = tp(m[4]);
    final at = c + Offset(-dark.width / 2, -dark.height / 2 + dy);
    light.paint(canvas, at + Offset(0, fs * 0.06)); // engraved: light below
    dark.paint(canvas, at);
  }

  void _ribbonBack(Canvas canvas, Size size, Offset c, double r) {
    final main = Paint()..color = ribbon;
    final shade = Paint()..color = Color.lerp(ribbon, Colors.black, 0.28)!;
    final stripe = Paint()
      ..color = Color.lerp(ribbon, Colors.white, 0.35)!
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.8, r * 0.05);
    switch (spec.ribbon) {
      case _MRibbon.neck:
        final w = r * 0.62;
        for (final side in [-1.0, 1.0]) {
          final topX = c.dx + side * r * 0.9;
          final p = Path()
            ..moveTo(topX - w / 2, 0)
            ..lineTo(topX + w / 2, 0)
            ..lineTo(c.dx + side * r * 0.1 + w / 2 * side.sign * 0, c.dy - r * 0.7)
            ..lineTo(c.dx - side * r * 0.35, c.dy - r * 0.7)
            ..close();
          canvas.drawPath(p, side < 0 ? main : shade);
          canvas.drawLine(Offset(topX, 0),
              Offset(c.dx - side * r * 0.12, c.dy - r * 0.7), stripe);
        }
        // The ring the medal hangs from.
        canvas.drawCircle(
            c - Offset(0, r * 1.02),
            r * 0.16,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = r * 0.08
              ..shader = _sheen(Rect.fromCircle(center: c, radius: r)));
      case _MRibbon.tails:
        final w = r * 0.5, len = r * 1.55;
        for (final side in [-1.0, 1.0]) {
          canvas.save();
          canvas.translate(c.dx + side * r * 0.2, c.dy + r * 0.35);
          canvas.rotate(side * 0.42);
          final p = Path()
            ..moveTo(-w / 2, 0)
            ..lineTo(w / 2, 0)
            ..lineTo(w / 2, len)
            ..lineTo(0, len - w * 0.42)
            ..lineTo(-w / 2, len)
            ..close();
          canvas.drawPath(p, side < 0 ? main : shade);
          for (final x in [-w * 0.28, w * 0.28]) {
            canvas.drawLine(Offset(x, 0), Offset(x, len - w * 0.2), stripe);
          }
          canvas.restore();
        }
      case _MRibbon.band:
        final h = r * 0.56, half = r * 1.45;
        final p = Path()
          ..moveTo(c.dx - half, c.dy - h / 2)
          ..lineTo(c.dx + half, c.dy - h / 2)
          ..lineTo(c.dx + half - h * 0.38, c.dy)
          ..lineTo(c.dx + half, c.dy + h / 2)
          ..lineTo(c.dx - half, c.dy + h / 2)
          ..lineTo(c.dx - half + h * 0.38, c.dy)
          ..close();
        canvas.drawPath(p, main);
        // Folds where it tucks behind the medal.
        for (final side in [-1.0, 1.0]) {
          final x = c.dx + side * r * 0.95;
          canvas.drawRect(
              Rect.fromCenter(center: Offset(x, c.dy), width: r * 0.12, height: h),
              shade);
        }
        for (final y in [-h * 0.3, h * 0.3]) {
          canvas.drawLine(Offset(c.dx - half + h * 0.2, c.dy + y),
              Offset(c.dx + half - h * 0.2, c.dy + y), stripe);
        }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    late Offset c;
    late double r;
    if (bare) {
      c = size.center(Offset.zero);
      r = s * (spec.wreath ? 0.36 : 0.48);
    } else {
      switch (spec.ribbon) {
        case _MRibbon.neck:
          c = Offset(s / 2, s * 0.62);
          r = s * 0.34;
        case _MRibbon.tails:
          c = Offset(s / 2, s * 0.38);
          r = s * (spec.wreath ? 0.27 : 0.32);
        case _MRibbon.band:
          c = Offset(s / 2, s / 2);
          r = s * 0.34;
      }
      _ribbonBack(canvas, size, c, r);
    }
    final box = Rect.fromCircle(center: c, radius: r);

    if (spec.wreath) {
      _laurel(canvas, c, r * 1.22, r * 0.34, from: 108, to: 258);
    }
    // Drop shadow, dark edge, sheen face (a bevel), recessed centre.
    canvas.drawPath(_shape(c + Offset(0, r * 0.06), r),
        Paint()..color = Colors.black.withValues(alpha: 0.28));
    canvas.drawPath(_shape(c, r), Paint()..color = m[4]);
    canvas.drawPath(_shape(c, r * 0.95), Paint()..shader = _sheen(box));
    if (spec.shape == _MShape.scallop) {
      canvas.drawCircle(c, r * 0.8, Paint()..color = m[3]);
      canvas.drawCircle(c, r * 0.77, Paint()..shader = _sheen(box));
    }
    if (spec.beads) {
      final n = spec.shape == _MShape.octagon ? 32 : 28;
      for (var i = 0; i < n; i++) {
        final a = i * 2 * math.pi / n;
        final q = c + Offset(math.cos(a), math.sin(a)) * r * 0.83;
        canvas.drawCircle(q, r * 0.04, Paint()..color = m[3]);
        canvas.drawCircle(q - Offset(r * 0.01, r * 0.01), r * 0.025,
            Paint()..color = m[0]);
      }
    }
    final inner = spec.shape == _MShape.scallop ? r * 0.66 : r * 0.72;
    canvas.drawPath(
        _shape(c, inner).shift(Offset.zero),
        Paint()..shader = _sheen(box, flip: true));
    canvas.drawPath(
        _shape(c, inner),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.7, r * 0.035)
          ..color = m[3]);
    if (spec.laurel) {
      _laurel(canvas, c, inner * 0.8, inner * 0.24, from: 115, to: 245);
    }
    if (spec.star) {
      final st = _starPath(c, inner * 0.92, 0.48);
      canvas.drawPath(st.shift(Offset(0, r * 0.04)),
          Paint()..color = m[4].withValues(alpha: 0.6));
      canvas.drawPath(st, Paint()..shader = _sheen(box));
      canvas.drawPath(
          st,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(0.7, r * 0.03)
            ..color = m[3]);
    }
    if (spec.title) {
      for (final dx in [-1.0, 0.0, 1.0]) {
        canvas.drawPath(
            _starPath(c + Offset(dx * inner * 0.3, -inner * 0.5 + dx.abs() * inner * 0.06),
                inner * 0.11, 0.45),
            Paint()..color = m[4]);
      }
      _text(canvas, c, PlaceMedal.ordinal(place).toUpperCase(),
          inner * 0.62, dy: inner * 0.05);
      canvas.drawLine(
          c + Offset(-inner * 0.45, inner * 0.45),
          c + Offset(inner * 0.45, inner * 0.45),
          Paint()
            ..color = m[4]
            ..strokeWidth = math.max(0.7, r * 0.03));
    } else {
      _text(canvas, c, '$place', inner * (spec.star ? 0.7 : 1.0),
          dy: spec.star ? inner * 0.06 : 0);
    }
  }

  @override
  bool shouldRepaint(_OrnatePainter old) => true;
}

/// One design on the board: gold in red's yard, silver in yellow's, bronze
/// in blue's; and on the three finished cards.
class _MedalBoard extends StatelessWidget {
  final _MedalSpec spec;
  const _MedalBoard(this.spec);

  @override
  Widget build(BuildContext context) {
    const side = 336.0, cell = side / 15;
    final skin = context.boardSkin;
    const toks = [
      _Tok(LudoColor.red, 0, 57), _Tok(LudoColor.red, 1, 57),
      _Tok(LudoColor.red, 2, 57), _Tok(LudoColor.red, 3, 57),
      _Tok(LudoColor.yellow, 0, 57), _Tok(LudoColor.yellow, 1, 57),
      _Tok(LudoColor.yellow, 2, 57), _Tok(LudoColor.yellow, 3, 57),
      _Tok(LudoColor.blue, 0, 57), _Tok(LudoColor.blue, 1, 57),
      _Tok(LudoColor.blue, 2, 57), _Tok(LudoColor.blue, 3, 57),
      _Tok(LudoColor.green, 0, 57), _Tok(LudoColor.green, 1, 30),
      _Tok(LudoColor.green, 2, 30), _Tok(LudoColor.green, 3, 0),
    ];
    Widget yard(LudoColor c, int place) {
      final o = _YardAward._box[c]! * cell;
      return Positioned(
        left: o.dx,
        top: o.dy,
        width: 4 * cell,
        height: 4 * cell,
        child: Stack(alignment: Alignment.center, children: [
          Positioned.fill(
              child: DecoratedBox(
                  decoration: BoxDecoration(
                      color: skin.ludoYardBox,
                      borderRadius: BorderRadius.circular(cell * 0.45)))),
          _OrnateMedal(spec, place, skin.tonePlayer(c.color), cell * 3.2),
        ]),
      );
    }

    Widget card(String name, LudoColor c, int place, bool left) {
      final palette = context.palette;
      final metal = _metals[place]![2];
      final row = [
        _OrnateMedal(spec, place, c.color, 40, bare: true),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment:
                left ? CrossAxisAlignment.start : CrossAxisAlignment.end,
            children: [
              Text(name,
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: palette.ink)),
              const SizedBox(height: 4),
              Text('${PlaceMedal.ordinal(place)} place',
                  style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: Color.lerp(metal, Colors.black, 0.35))),
            ],
          ),
        ),
      ];
      return Container(
        height: LudoPlayerCard.minHeight,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: Color.lerp(palette.surface, metal, 0.12),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: metal, width: 1.5),
        ),
        child: Row(children: left ? row : row.reversed.toList()),
      );
    }

    return SizedBox(
      width: side,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(child: card('Asha', LudoColor.red, 1, true)),
          const SizedBox(width: 10),
          Expanded(
              child: LudoPlayerCard(
                  name: 'Ben',
                  isBot: false,
                  color: LudoColor.green.color,
                  active: false,
                  dieOnRight: false,
                  tokensHome: 1)),
        ]),
        const SizedBox(height: 12),
        SizedBox.square(
          dimension: side,
          child: Stack(children: [
            const _MockBoard(
                side: side,
                toks: toks,
                fan: _Fan.grid,
                home: _Home.arc,
                active: LudoColor.green),
            yard(LudoColor.red, 1),
            yard(LudoColor.yellow, 2),
            yard(LudoColor.blue, 3),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: card('Bot 4', LudoColor.blue, 3, true)),
          const SizedBox(width: 10),
          Expanded(child: card('Chen', LudoColor.yellow, 2, false)),
        ]),
      ]),
    );
  }
}

void main() {
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const board = 360.0;
  const boardSize = Size(board, board);
  const panelW = 380.0;

  testWidgets('fan board', (tester) async {
    await _still(
        tester,
        const Size(4 * (panelW + 20) + 20, board + 130),
        _Sheet('F16 · Shared cells: fan out (whole board, red to move after a 6)', [
          for (final f in _Fan.values)
            _Panel(_fanTitle[f]!, _fanSub[f]!, boardSize,
                _MockBoard(side: board, toks: _fanToks, fan: f),
                width: panelW),
        ], columns: 4),
        'fan_board');
  });

  testWidgets('fan zoom', (tester) async {
    // Cells 0..10 x 0..10, i.e. the top-left of the board, 1.6x.
    const cell = board / 15;
    const window = Rect.fromLTWH(0, 0.5 * cell, 10 * cell, 9.5 * cell);
    await _still(
        tester,
        const Size(4 * (10 * cell * 1.6 + 30) + 20, 9.5 * cell * 1.6 + 130),
        _Sheet('F16 · Shared cells, zoomed: 2 red · star with 3 colours · 3 green in the lane · 2 red + 2 blue on a star · 2 yellow', [
          for (final f in _Fan.values)
            _Panel(_fanTitle[f]!, _fanSub[f]!, boardSize,
                _MockBoard(side: board, toks: _fanToks, fan: f),
                window: window, scale: 1.6, width: 10 * cell * 1.6 + 10),
        ], columns: 4),
        'fan_zoom');
  });

  testWidgets('home zoom', (tester) async {
    const cell = board / 15;
    const window = Rect.fromLTWH(4.5 * cell, 4.5 * cell, 6 * cell, 6 * cell);
    const scale = 2.4;
    await _still(
        tester,
        const Size(4 * (6 * cell * scale + 30) + 20, 6 * cell * scale + 130),
        _Sheet('F16 · Home: red 4 home, green 3, blue 2, yellow 1 (green to move)', [
          for (final h in _Home.values)
            _Panel(_homeTitle[h]!, _homeSub[h]!, boardSize,
                _MockBoard(
                    side: board,
                    toks: _homeToks,
                    fan: _Fan.grid,
                    home: h,
                    active: LudoColor.green),
                window: window,
                scale: scale,
                width: 6 * cell * scale + 10),
        ], columns: 4),
        'home_zoom');
  });

  testWidgets('home board', (tester) async {
    await _still(
        tester,
        const Size(4 * (panelW + 20) + 20, board + 130),
        _Sheet('F16 · Home, whole board', [
          for (final h in _Home.values)
            _Panel(_homeTitle[h]!, _homeSub[h]!, boardSize,
                _MockBoard(
                    side: board,
                    toks: _homeToks,
                    fan: _Fan.grid,
                    home: h,
                    active: LudoColor.green),
                width: panelW),
        ], columns: 4),
        'home_board');
  });

  testWidgets('burst frames', (tester) async {
    debugDisableShadows = false;
    try {
      const cell = board / 15;
      const window = Rect.fromLTWH(4.5 * cell, 4.5 * cell, 6 * cell, 6 * cell);
      const scale = 2.2;
      const w = 6 * cell * scale;
      final frame = ValueNotifier<double>(0);
      _surface(tester, const Size(4 * (w + 30) + 20, w + 130));
      final key = GlobalKey();
      await tester.pumpWidget(_app(
        key,
        ValueListenableBuilder<double>(
          valueListenable: frame,
          builder: (context, t, _) => _Sheet(
              'F16 · Home leap: where does the gold burst go? (red\'s 4th token)',
              [
                for (final (h, atSlot) in [
                  (_Home.row, false),
                  (_Home.row, true),
                  (_Home.arc, false),
                  (_Home.arc, true),
                ])
                  _Panel(
                      atSlot ? '2 · On the slot' : '1 · At the medallion',
                      'with ${_homeTitle[h]}',
                      boardSize,
                      _BurstBoard(board, h, atSlot, t),
                      window: window,
                      scale: scale,
                      width: w + 10),
              ],
              columns: 4),
        ),
      ));
      await tester.pump();
      final dir = Directory('$_out/anim/burst')..createSync(recursive: true);
      for (final f in dir.listSync().whereType<File>()) {
        if (f.path.endsWith('.png')) f.deleteSync();
      }
      const fps = 25;
      final frames = (_BurstBoard._loop * fps).round();
      for (var i = 0; i < frames; i++) {
        frame.value = i / fps;
        await tester.pump(const Duration(milliseconds: 40));
        await tester.runAsync(() => _snap(
            key, '${dir.path}/f_${i.toString().padLeft(3, '0')}.png',
            ratio: 1.25));
      }
      print('burst: $frames frames → ${dir.path}');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 12));
    } finally {
      debugDisableShadows = true;
    }
  });

  testWidgets('placements', (tester) async {
    const phone = Size(360, 800);
    const scale = 0.8;
    Widget phoneView(Widget screen) => MediaQuery(
          data: const MediaQueryData(size: phone),
          child: screen,
        );
    await _still(
        tester,
        Size(4 * (phone.width * scale + 30) + 20, phone.height * scale + 130),
        _Sheet('F16 · Play on: Asha (red) finished 1st, Chen (yellow) 2nd; Ben and Bot 4 play on', [
          for (final d in _Done.values)
            _Panel(_doneTitle[d]!, _doneSub[d]!, phone,
                phoneView(_PlayOnScreen(d, _Home.row)),
                scale: scale, width: phone.width * scale + 10),
          _Panel('Results', 'ranked by finish order, then tokens home', phone,
              phoneView(const _ResultsScreen()),
              scale: scale, width: phone.width * scale + 10),
        ], columns: 4),
        'placements');
  });

  testWidgets('themes', (tester) async {
    // Every theme (so every token style): small fan, arc home, award in the
    // yard (both looks: medal on red, trophy on yellow).
    const cell = board / 15;
    const fanWin = Rect.fromLTWH(0, 0.5 * cell, 10 * cell, 9.5 * cell);
    const homeWin = Rect.fromLTWH(4.5 * cell, 4.5 * cell, 6 * cell, 6 * cell);
    const pw = 10 * cell * 1.1;
    const awardToks = [
      ..._homeToks,
    ];
    Widget themed(String id, Brightness b, Widget child) => Theme(
        data: _themeFor(id, b),
        child: Builder(builder: (_) => child));
    await _still(
        tester,
        Size(_themes.length * (pw + 30) + 20, 3 * (pw + 110) + 60),
        _Sheet('F16 · Picks on every theme: small fan · arc home · award in the yard', [
          for (final (id, b, name) in _themes)
            _Panel(name, 'small fan', boardSize,
                themed(id, b, const _MockBoard(side: board, toks: _fanToks, fan: _Fan.grid)),
                window: fanWin, scale: 1.1, width: pw + 10),
          for (final (id, b, name) in _themes)
            _Panel(name, 'arc home', boardSize,
                themed(
                    id,
                    b,
                    const _MockBoard(
                        side: board,
                        toks: _homeToks,
                        fan: _Fan.grid,
                        home: _Home.arc,
                        active: LudoColor.green)),
                window: homeWin, scale: pw / (6 * cell), width: pw + 10),
          for (final (id, b, name) in _themes)
            _Panel(name, 'red: medal 1st · yellow: trophy 2nd', boardSize,
                themed(
                    id,
                    b,
                    Stack(children: [
                      _MockBoard(
                          side: board,
                          toks: [
                            for (final t in awardToks)
                              if (t.color == LudoColor.red ||
                                  t.color == LudoColor.yellow)
                                _Tok(t.color, t.id, 57)
                              else
                                t
                          ],
                          fan: _Fan.grid,
                          home: _Home.arc,
                          active: LudoColor.green),
                      const _YardAward(LudoColor.red, cell, _Award.medal, 1, 1),
                      const _YardAward(
                          LudoColor.yellow, cell, _Award.trophy, 2, 1),
                    ])),
                scale: pw / board, width: pw + 10),
        ], columns: _themes.length),
        'themes');
  });

  testWidgets('finish frames', (tester) async {
    debugDisableShadows = false;
    try {
      const scale = 1.25;
      const w = _FinishDemo.side * scale;
      const h = (_FinishDemo.side + 92) * scale;
      final frame = ValueNotifier<double>(0);
      _surface(tester, const Size(2 * (w + 30) + 20, h + 130));
      final key = GlobalKey();
      await tester.pumpWidget(_app(
        key,
        ValueListenableBuilder<double>(
          valueListenable: frame,
          builder: (context, t, _) => _Sheet(
              'F16 · Red finishes 1st: award pops into the yard and stays',
              [
                for (final a in _Award.values)
                  _Panel(_awardTitle[a]!, 'card takes the medal look',
                      const Size(_FinishDemo.side, _FinishDemo.side + 92),
                      Material(
                        type: MaterialType.transparency,
                        child: Align(
                            alignment: Alignment.topCenter,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: _FinishDemo(a, t),
                            )),
                      ),
                      scale: scale,
                      width: w + 10),
              ],
              columns: 2),
        ),
      ));
      await tester.pump();
      final dir = Directory('$_out/anim/finish')..createSync(recursive: true);
      for (final f in dir.listSync().whereType<File>()) {
        if (f.path.endsWith('.png')) f.deleteSync();
      }
      const fps = 25;
      final frames = (_FinishDemo.loop * fps).round();
      for (var i = 0; i < frames; i++) {
        frame.value = i / fps;
        await tester.pump(const Duration(milliseconds: 40));
        await tester.runAsync(() => _snap(
            key, '${dir.path}/f_${i.toString().padLeft(3, '0')}.png',
            ratio: 1.5));
      }
      print('finish: $frames frames → ${dir.path}');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 12));
    } finally {
      debugDisableShadows = true;
    }
  });

  // After coding: the REAL screens from lib/ (no mock overlay), to check the
  // shipped look. Red 1st, yellow 2nd, green to move with fanned tokens; then
  // blue's last token rolling home mid-celebration.
  for (final (id, b, name) in [
    ('classic', Brightness.light, 'classic'),
    ('neon', Brightness.light, 'neon'),
  ]) {
    testWidgets('real $name', (tester) async {
      debugDisableShadows = false;
      try {
        _surface(tester, const Size(2 * 390 + 40, 800 + 140));
        final key = GlobalKey();
        LudoGame playOn({required bool blueToFinish}) {
          final g = LudoGame(_players4,
              dice: Dice(seed: _seedFor(blueToFinish ? 1 : 3)));
          for (final p in ['p0', 'p2']) {
            for (final t in g.tokens[p]!) {
              t.steps = 57;
            }
          }
          g.finishOrder.addAll(['p0', 'p2']);
          g.homeOrder['p0']!.addAll([1, 3, 0, 2]);
          g.homeOrder['p2']!.addAll([0, 1, 2, 3]);
          final green = g.tokens['p1']!;
          green[0].steps = 57;
          g.homeOrder['p1']!.add(0);
          green[1].steps = 20;
          green[2].steps = 20;
          green[3].steps = 20;
          final blue = g.tokens['p3']!;
          if (blueToFinish) {
            for (final t in blue.take(3)) {
              t.steps = 57;
            }
            g.homeOrder['p3']!.addAll([0, 1, 2]);
            blue[3].steps = 56;
            g.currentPlayerIndex = 3;
          } else {
            blue[0].steps = 57;
            g.homeOrder['p3']!.add(0);
            blue[1].steps = 8;
            g.currentPlayerIndex = 1;
          }
          return g;
        }

        await tester.pumpWidget(_app(
          key,
          Theme(
            data: _themeFor(id, b),
            child: _Sheet('F16 · real screens ($name)', [
              _Panel('Play on', 'red 1st, yellow 2nd · green to move',
                  const Size(360, 800),
                  LudoScreen(
                      players: _players4,
                      existingGame: playOn(blueToFinish: false)),
                  width: 370),
              _Panel('Blue finishes', 'last of 3 left: match ends after',
                  const Size(360, 800),
                  LudoScreen(
                      players: [
                        for (final p in _players4)
                          Player(id: p.id, name: p.name, color: p.color),
                      ],
                      existingGame: playOn(blueToFinish: true)),
                  width: 370),
            ], columns: 2),
          ),
        ));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.runAsync(() => _snap(key, '$_out/real_${name}_a.png'));
        // Roll on every screen: green's 3, blue's 1 (home → 3rd place).
        final dice = find.byKey(const ValueKey('dice-tap'));
        for (var i = 0; i < dice.evaluate().length; i++) {
          tester.widget<GestureDetector>(dice.at(i)).onTap!();
        }
        await tester.pump();
        // Reveal (950 ms) + home leap (360 ms) + into the celebration.
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.runAsync(() => _snap(key, '$_out/real_${name}_b.png'));
        print('real $name → $_out/real_${name}_a/b.png');
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 15));
      } finally {
        debugDisableShadows = true;
      }
    });
  }

  testWidgets('medal designs', (tester) async {
    // Close-ups: each design in gold, silver, bronze on a dark plate.
    const tile = 132.0;
    await _still(
        tester,
        const Size(3 * (3 * tile + 60) + 80, 2 * (tile + 120) + 120),
        _Sheet('F16 · Medal designs (close-up, gold / silver / bronze)', [
          for (final spec in _medalSpecs)
            SizedBox(
              width: 3 * tile + 40,
              child: Column(children: [
                Text(spec.name,
                    style: const TextStyle(
                        fontFamily: AppTextStyles.fontFamily,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: _ink)),
                Text(spec.sub,
                    style: const TextStyle(
                        fontFamily: AppTextStyles.fontFamily,
                        fontSize: 12,
                        color: _soft)),
                const SizedBox(height: 6),
                Container(
                  color: const Color(0xFF15131A),
                  padding: const EdgeInsets.all(8),
                  child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        for (final (place, c) in [
                          (1, LudoColor.red),
                          (2, LudoColor.yellow),
                          (3, LudoColor.blue),
                        ])
                          _OrnateMedal(spec, place, c.color, tile),
                      ]),
                ),
              ]),
            ),
        ], columns: 3),
        'medals_closeup');
  });

  testWidgets('medal designs on the board', (tester) async {
    const w = 336.0, h = 336.0 + 2 * 68 + 24;
    await _still(
        tester,
        const Size(3 * (w + 40) + 80, 2 * (h + 120) + 80),
        _Sheet('F16 · Medal designs at real size: yards (1st red, 2nd yellow, 3rd blue) and cards', [
          for (final spec in _medalSpecs)
            _Panel(spec.name, spec.sub, const Size(w, h),
                Material(
                    type: MaterialType.transparency,
                    child: _MedalBoard(spec)),
                width: w + 10),
        ], columns: 3),
        'medals_board');
  });
}


int _seedFor(int face) {
  for (var s = 0; s < 100000; s++) {
    if (Dice(seed: s).roll() == face) return s;
  }
  throw StateError('no seed rolls a $face first');
}
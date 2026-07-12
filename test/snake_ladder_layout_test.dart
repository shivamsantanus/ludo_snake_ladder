import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_board.dart';

void main() {
  test('random boards obey the fairness rules across many seeds', () {
    for (var seed = 0; seed < 80; seed++) {
      final board = BoardLayout.random(Random(seed));
      final endpoints = <int>[];

      board.snakes.forEach((head, tail) {
        expect(head > tail, isTrue, reason: 'snakes must go down (seed $seed)');
        expect(head, inInclusiveRange(2, 99));
        expect(tail, inInclusiveRange(2, 99));
        endpoints
          ..add(head)
          ..add(tail);
      });

      board.ladders.forEach((foot, top) {
        expect(top > foot, isTrue, reason: 'ladders must go up (seed $seed)');
        expect(foot, inInclusiveRange(2, 99));
        expect(top, inInclusiveRange(2, 99));
        endpoints
          ..add(foot)
          ..add(top);
      });

      // No cell is used twice → no shared cells, no head-on-foot chains.
      expect(endpoints.toSet().length, endpoints.length,
          reason: 'endpoints must be unique (seed $seed)');
      // Never on START (1) or FINISH (100).
      expect(endpoints.contains(1), isFalse);
      expect(endpoints.contains(100), isFalse);

      // At least 2 snakes threaten the home stretch (heads in 91..99).
      final homeStretch =
          board.snakes.keys.where((h) => h >= 91 && h <= 99).length;
      expect(homeStretch, greaterThanOrEqualTo(2),
          reason: 'need >=2 home-stretch snakes (seed $seed)');
    }
  });

  test('random boards are populated', () {
    final board = BoardLayout.random(Random(1));
    expect(board.snakes, isNotEmpty);
    expect(board.ladders, isNotEmpty);
  });

  test('no two pieces overlap on any board', () {
    // Mirror the board view's boustrophedon mapping (1 at bottom-left, snaking
    // up) so this test measures the geometry as it is actually drawn.
    ({double x, double y}) gridXY(int cell) {
      final n = cell - 1;
      final rowFromBottom = n ~/ 10;
      final posInRow = n % 10;
      final gridRow = (9 - rowFromBottom).toDouble();
      final gridCol =
          (rowFromBottom.isEven ? posInRow : 9 - posInRow).toDouble();
      return (x: gridCol, y: gridRow);
    }

    // Footprint half-widths must match BoardLayout.random's model.
    const snakeRadius = 0.46;
    const ladderRadius = 0.20;

    double orient(double px, double py, double qx, double qy, double rx,
            double ry) =>
        (qx - px) * (ry - py) - (qy - py) * (rx - px);
    bool cross(List<double> a, List<double> b) {
      final d1 = orient(a[0], a[1], a[2], a[3], b[0], b[1]);
      final d2 = orient(a[0], a[1], a[2], a[3], b[2], b[3]);
      final d3 = orient(b[0], b[1], b[2], b[3], a[0], a[1]);
      final d4 = orient(b[0], b[1], b[2], b[3], a[2], a[3]);
      return ((d1 > 0) != (d2 > 0)) && ((d3 > 0) != (d4 > 0));
    }
    double ptSeg(double px, double py, double ax, double ay, double bx,
        double by) {
      final dx = bx - ax, dy = by - ay;
      final len2 = dx * dx + dy * dy;
      final t = (len2 == 0 ? 0.0 : ((px - ax) * dx + (py - ay) * dy) / len2)
          .clamp(0.0, 1.0);
      final ex = px - (ax + t * dx), ey = py - (ay + t * dy);
      return sqrt(ex * ex + ey * ey);
    }
    double segDist(List<double> a, List<double> b) => [
          ptSeg(a[0], a[1], b[0], b[1], b[2], b[3]),
          ptSeg(a[2], a[3], b[0], b[1], b[2], b[3]),
          ptSeg(b[0], b[1], a[0], a[1], a[2], a[3]),
          ptSeg(b[2], b[3], a[0], a[1], a[2], a[3]),
        ].reduce(min);

    for (var seed = 0; seed < 80; seed++) {
      final board = BoardLayout.random(Random(seed));
      // (segment, radius) for every piece on the board.
      final pieces = <(List<double>, double)>[];
      board.snakes.forEach((h, t) {
        final a = gridXY(h), b = gridXY(t);
        pieces.add(([a.x, a.y, b.x, b.y], snakeRadius));
      });
      board.ladders.forEach((f, t) {
        final a = gridXY(f), b = gridXY(t);
        pieces.add(([a.x, a.y, b.x, b.y], ladderRadius));
      });

      for (var i = 0; i < pieces.length; i++) {
        for (var j = i + 1; j < pieces.length; j++) {
          final (segA, rA) = pieces[i];
          final (segB, rB) = pieces[j];
          expect(cross(segA, segB), isFalse,
              reason: 'pieces $i and $j cross (seed $seed)');
          expect(segDist(segA, segB), greaterThanOrEqualTo(rA + rB),
              reason: 'pieces $i and $j are too close (seed $seed)');
        }
      }
    }
  });
}

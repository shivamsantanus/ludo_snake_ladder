import 'dart:math';

const int boardSize = 100;

/// A snakes-and-ladders board: which cells hold snake heads / ladder feet and
/// where they lead. Snakes go DOWN (head high → tail low); ladders go UP
/// (foot low → top high).
class BoardLayout {
  /// Cell a snake's head is on -> the tail cell it drops the player to.
  final Map<int, int> snakes;

  /// Cell a ladder's foot is on -> the top cell it lifts the player to.
  final Map<int, int> ladders;

  const BoardLayout({required this.snakes, required this.ladders});

  /// The classic fixed board — used as a deterministic layout in tests.
  factory BoardLayout.classic() =>
      const BoardLayout(snakes: _classicSnakes, ladders: _classicLadders);

  /// Serialize for a saved game. JSON object keys must be strings, so the
  /// int cell numbers are stringified and parsed back in [fromJson].
  Map<String, dynamic> toJson() => {
        'snakes': {for (final e in snakes.entries) '${e.key}': e.value},
        'ladders': {for (final e in ladders.entries) '${e.key}': e.value},
      };

  factory BoardLayout.fromJson(Map<String, dynamic> json) {
    Map<int, int> parse(String key) {
      final m = (json[key] as Map).cast<String, dynamic>();
      return {for (final e in m.entries) int.parse(e.key): e.value as int};
    }

    return BoardLayout(snakes: parse('snakes'), ladders: parse('ladders'));
  }

  /// A freshly randomised board. Rules so every board is sane, solvable AND
  /// uncluttered:
  /// - snakes only go down, ladders only go up;
  /// - all endpoints are in 2..99 (never on START/1 or FINISH/100), so entering
  ///   on square 1 never auto-triggers a ladder;
  /// - every endpoint cell is unique, so no snake head sits on a ladder foot
  ///   (and there are no direct head↔foot chains);
  /// - each snake/ladder is SHORT and LOCAL — it spans only 1–3 board rows and
  ///   stays within ~4 columns;
  /// - NOTHING overlaps: no piece crosses another, and each piece is modelled by
  ///   its true drawn footprint (a fat capsule for the wavy snakes, a thin one
  ///   for ladders) so two pieces can never visually touch, only sit clear of
  ///   each other;
  /// - at least 2 snakes have heads in the home stretch (91..99) so a near-win
  ///   can still be undone.
  factory BoardLayout.random(Random rng,
      {int snakeCount = 8, int ladderCount = 8}) {
    // Half-width of each piece's drawn footprint, in cell units, used to keep
    // pieces from touching. A snake is drawn as a wave (amplitude ~0.30 cell)
    // with a body and a bulging head, so its true reach from the centreline is
    // far wider than a ladder's; see _drawSnake/_drawLadder in the board view.
    const snakeRadius = 0.46;
    const ladderRadius = 0.20;
    const clearMargin = 0.10; // breathing room between two footprints
    double radiusOf(bool snake) => snake ? snakeRadius : ladderRadius;
    double gapBetween(bool aSnake, bool bSnake) =>
        radiusOf(aSnake) + radiusOf(bSnake) + clearMargin;

    final used = <int>{};
    final snakes = <int, int>{};
    final ladders = <int, int>{};
    // Each placed piece as a straight segment [ax, ay, bx, by] in grid coords,
    // plus a 5th element (1.0 = snake, 0.0 = ladder) marking its footprint size.
    final placed = <List<double>>[];

    bool free(int c) => c >= 2 && c <= 99 && !used.contains(c);

    // Visual grid position (x = column, y = row-from-top) for the boustrophedon
    // numbering — the same mapping the board painter uses to place cells.
    (double, double) gridXY(int cell) {
      final n = cell - 1;
      final rowFromBottom = n ~/ 10;
      final posInRow = n % 10;
      final gridRow = (9 - rowFromBottom).toDouble();
      final gridCol =
          (rowFromBottom.isEven ? posInRow : 9 - posInRow).toDouble();
      return (gridCol, gridRow);
    }

    // Whether cells [a],[b] span between [minR] and [maxR] board rows and stay
    // within 4 columns — used to control each piece's size band.
    bool withinRows(int a, int b, int minR, int maxR) {
      final (ax, ay) = gridXY(a);
      final (bx, by) = gridXY(b);
      final dr = (ay - by).abs();
      return dr >= minR && dr <= maxR && (ax - bx).abs() <= 4;
    }

    // Proper segment-intersection test (ignores shared endpoints/collinear —
    // endpoints are unique cells anyway).
    double orient(
            double px, double py, double qx, double qy, double rx, double ry) =>
        (qx - px) * (ry - py) - (qy - py) * (rx - px);
    bool segsCross(List<double> s, double ax, double ay, double bx, double by) {
      final d1 = orient(s[0], s[1], s[2], s[3], ax, ay);
      final d2 = orient(s[0], s[1], s[2], s[3], bx, by);
      final d3 = orient(ax, ay, bx, by, s[0], s[1]);
      final d4 = orient(ax, ay, bx, by, s[2], s[3]);
      return ((d1 > 0) != (d2 > 0)) && ((d3 > 0) != (d4 > 0));
    }

    // Distance from point to segment, and min distance between two segments.
    double ptSeg(
        double px, double py, double ax, double ay, double bx, double by) {
      final dx = bx - ax, dy = by - ay;
      final len2 = dx * dx + dy * dy;
      final t = (len2 == 0 ? 0.0 : (((px - ax) * dx + (py - ay) * dy) / len2))
          .clamp(0.0, 1.0)
          .toDouble();
      final ex = px - (ax + t * dx), ey = py - (ay + t * dy);
      return sqrt(ex * ex + ey * ey);
    }

    double segDist(
            List<double> s, double ax, double ay, double bx, double by) =>
        [
          ptSeg(ax, ay, s[0], s[1], s[2], s[3]),
          ptSeg(bx, by, s[0], s[1], s[2], s[3]),
          ptSeg(s[0], s[1], ax, ay, bx, by),
          ptSeg(s[2], s[3], ax, ay, bx, by),
        ].reduce(min);

    // Placeable only if it touches NO existing piece: never crosses one, and
    // never comes closer than the two footprints' combined half-widths. A
    // crossing is rejected outright because segDist (endpoint-based) can't see
    // the interior intersection of two crossing segments.
    bool placeable(double ax, double ay, double bx, double by, bool isSnake) {
      for (final s in placed) {
        if (segsCross(s, ax, ay, bx, by)) return false;
        if (segDist(s, ax, ay, bx, by) < gapBetween(isSnake, s[4] == 1.0)) {
          return false;
        }
      }
      return true;
    }

    void take(int a, int b, Map<int, int> into, bool isSnake) {
      into[a] = b;
      used
        ..add(a)
        ..add(b);
      final (ax, ay) = gridXY(a);
      final (bx, by) = gridXY(b);
      placed.add([ax, ay, bx, by, isSnake ? 1.0 : 0.0]);
    }

    // Grow [into] up to [target] pieces of a given size band ([minR]..[maxR]
    // rows). Ladders go up (foot < top), snakes go down (head > tail).
    void grow(Map<int, int> into, bool ladder, int target, int minR, int maxR) {
      var attempts = 0;
      while (into.length < target && attempts++ < 8000) {
        int a, b;
        if (ladder) {
          final foot = 2 + rng.nextInt(96);
          a = foot;
          b = foot + 3 + rng.nextInt(maxR * 11);
        } else {
          final head = 8 + rng.nextInt(92);
          a = head;
          b = head - (3 + rng.nextInt(maxR * 11));
        }
        final lo = ladder ? a : b;
        final hi = ladder ? b : a;
        if (lo < 2 || hi > 99 || !free(a) || !free(b)) continue;
        if (!withinRows(a, b, minR, maxR)) continue;
        final (ax, ay) = gridXY(a);
        final (bx, by) = gridXY(b);
        if (!placeable(ax, ay, bx, by, !ladder)) continue;
        take(a, b, into, !ladder);
      }
    }

    // First (on an empty board, so it reliably fits): guarantee a couple of
    // snakes threatening the home stretch (heads in 91..99) so a near-win can
    // still be undone — keeps the endgame tense.
    const homeStretchSnakes = 2;
    var attempts = 0;
    while (snakes.length < homeStretchSnakes && attempts++ < 12000) {
      final head = 91 + rng.nextInt(9); // 91..99
      final tail = head - (3 + rng.nextInt(20));
      if (tail < 2 ||
          !free(head) ||
          !free(tail) ||
          !withinRows(head, tail, 1, 4)) {
        continue;
      }
      final (ax, ay) = gridXY(head);
      final (bx, by) = gridXY(tail);
      if (!placeable(ax, ay, bx, by, true)) continue;
      take(head, tail, snakes, true);
    }

    // A deliberate mix of sizes: some large (3–5 rows), the rest small (1–2).
    grow(ladders, true, (ladderCount * 0.4).round(), 3, 5); // large ladders
    grow(ladders, true, ladderCount, 1, 2); // fill with small ladders
    grow(snakes, false, snakes.length + (snakeCount * 0.4).round(), 3,
        5); // large
    grow(snakes, false, snakeCount, 1, 2); // fill with small snakes

    return BoardLayout(snakes: snakes, ladders: ladders);
  }
}

const Map<int, int> _classicSnakes = {
  16: 6,
  47: 26,
  49: 11,
  56: 53,
  62: 19,
  64: 60,
  87: 24,
  93: 73,
  95: 75,
  98: 78,
};

const Map<int, int> _classicLadders = {
  1: 38,
  4: 14,
  9: 31,
  21: 42,
  28: 84,
  36: 44,
  51: 67,
  71: 91,
  80: 100,
};

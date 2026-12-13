import 'package:flutter/widgets.dart';

import '../../core/models/player.dart';
import '../../core/player_colors.dart';
import '../../theme/app_theme.dart';
import 'ludo_models.dart';

/// How ONE device shows a Ludo match (F18). Display only: the engine, the
/// moves and the online log work on seats, and a [LudoColor] in the engine
/// IS a seat (its entry cell and home lane). This says what each seat looks
/// like here:
///
///  * [paint]: the colour each seat is drawn in (yard, lane, tokens, card,
///    die, medal). A player's colour is their own pick, not their seat's.
///  * [quarterTurns]: the board turned so this device's own player has the
///    bottom-left yard. The layout turns, not the picture: stars, tokens and
///    shading stay upright.
///
/// Unturned, the seats sit red top-left, green top-right, yellow
/// bottom-right, blue bottom-left (clockwise, the order of
/// [LudoColor.values]).
@immutable
class LudoView {
  /// Seat → the colour it is painted in. A seat not in here keeps its own.
  final Map<LudoColor, LudoColor> paint;

  /// Clockwise quarter turns of the board, 0–3.
  final int quarterTurns;

  const LudoView({this.paint = const {}, this.quarterTurns = 0});

  /// Every seat in its own colour, red top-left.
  static const LudoView standard = LudoView();

  /// The view for a match of [players] seated as [seats] (player id → seat,
  /// `LudoGame.playerColors`).
  ///
  /// [me] is the player this device belongs to: an online device's own seat.
  /// Null (one shared phone) takes the first human, or the first seat if all
  /// are bots; the board then stays put all game. That player's yard goes
  /// bottom-left and their colour pick wins any clash (see
  /// [resolvePlayerColors]). Seats nobody holds take the colours left over,
  /// so the board always shows all four.
  factory LudoView.forMatch(
    List<Player> players,
    Map<String, LudoColor> seats, {
    String? me,
  }) {
    if (players.isEmpty) return standard;
    var mine = players.indexWhere((p) => p.id == me);
    if (mine < 0) mine = players.indexWhere((p) => !p.isBot);
    if (mine < 0) mine = 0;
    final colors = resolvePlayerColors(
      [for (final p in players) p.color],
      me: mine,
    );
    final paint = <LudoColor, LudoColor>{};
    for (var i = 0; i < players.length; i++) {
      final seat = seats[players[i].id];
      final at = AppColors.players.indexOf(colors[i]);
      if (seat != null && at >= 0) paint[seat] = LudoColor.values[at];
    }
    final spare = [
      for (final c in LudoColor.values)
        if (!paint.containsValue(c)) c,
    ];
    for (final seat in LudoColor.values) {
      if (!paint.containsKey(seat)) paint[seat] = spare.removeAt(0);
    }
    final home = seats[players[mine].id] ?? LudoColor.blue;
    return LudoView(
      paint: paint,
      quarterTurns: (LudoColor.blue.index - home.index) % 4,
    );
  }

  /// The colour [seat] is painted in, as a [LudoColor].
  LudoColor paintOf(LudoColor seat) => paint[seat] ?? seat;

  /// The colour [seat] is painted in.
  Color colorOf(LudoColor seat) => paintOf(seat).color;

  static const List<Alignment> _corners = [
    Alignment.topLeft,
    Alignment.topRight,
    Alignment.bottomRight,
    Alignment.bottomLeft,
  ];

  /// The corner [seat]'s yard (and player card) is in.
  Alignment cornerOf(LudoColor seat) =>
      _corners[(seat.index + quarterTurns) % 4];

  /// The seat whose yard is in [corner] (one of the four corner alignments).
  LudoColor seatAt(Alignment corner) =>
      LudoColor.values[(_corners.indexOf(corner) - quarterTurns) % 4];

  /// A point on the unturned 15×15 board (in cells) → where it is shown.
  Offset turn(Offset p) {
    for (var i = 0; i < quarterTurns % 4; i++) {
      p = Offset(15 - p.dy, p.dx);
    }
    return p;
  }

  /// A direction on the unturned board → the direction it is shown in.
  Offset turnDir(Offset d) {
    for (var i = 0; i < quarterTurns % 4; i++) {
      d = Offset(-d.dy, d.dx);
    }
    return d;
  }

  @override
  bool operator ==(Object other) =>
      other is LudoView &&
      other.quarterTurns == quarterTurns &&
      LudoColor.values.every((s) => other.paintOf(s) == paintOf(s));

  @override
  int get hashCode => Object.hash(
      quarterTurns, Object.hashAll(LudoColor.values.map(paintOf)));
}

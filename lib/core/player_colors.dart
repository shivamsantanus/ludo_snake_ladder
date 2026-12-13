import 'package:flutter/painting.dart';

import '../theme/app_theme.dart';
import 'models/player.dart';

/// The colour each seat is painted in **on this device** (F18).
///
/// A colour is paint, not a seat: online, each player picks their own and two
/// may pick the same. Every device then shows its own player ([me], an index
/// into [picks]) in their pick. The others keep theirs unless it clashes with
/// one already given out (the own player first, then seat order); a seat that
/// loses a clash gets the first [palette] colour nobody on this device has.
/// A pick from outside [palette] counts as a clash.
///
/// The result has one distinct colour per seat (for up to `palette.length`
/// seats). Rules, moves and the online log never see it.
List<Color> resolvePlayerColors(
  List<Color> picks, {
  int me = 0,
  List<Color> palette = AppColors.players,
}) {
  final result = List<Color?>.filled(picks.length, null);
  final taken = <Color>{};
  void claim(int i) {
    if (i < 0 || i >= picks.length || result[i] != null) return;
    final pick = picks[i];
    if (palette.contains(pick) && taken.add(pick)) result[i] = pick;
  }

  claim(me);
  for (var i = 0; i < picks.length; i++) {
    claim(i);
  }
  for (var i = 0; i < picks.length; i++) {
    if (result[i] != null) continue;
    final free = palette.firstWhere((c) => !taken.contains(c),
        orElse: () => picks[i]);
    taken.add(free);
    result[i] = free;
  }
  return result.cast<Color>();
}

/// [players] recoloured for this device: see [resolvePlayerColors]. [me] is
/// the id of this device's own player (null: the first seat wins clashes).
List<Player> playersAsSeenBy(List<Player> players, String? me) {
  final mine = players.indexWhere((p) => p.id == me);
  final colors = resolvePlayerColors(
    [for (final p in players) p.color],
    me: mine < 0 ? 0 : mine,
  );
  return [
    for (var i = 0; i < players.length; i++)
      players[i].copyWith(color: colors[i]),
  ];
}

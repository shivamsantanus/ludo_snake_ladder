import '../core/models/player.dart';
import 'reward_rules.dart';
import 'wallet_controller.dart';

/// Pays this device for a finished match (F11) and returns what it paid, or
/// null when it pays nothing.
///
/// * [localPlayerId]: this device's seat online; null on a shared phone,
///   where every human seat is this device's.
/// * Pays nothing when no seat is this device's, or (online) when this
///   device's player had left the match before it ended.
/// * A win is any of this device's seats coming 1st.
/// * Half pay when the match had at most one human in it, i.e. every
///   opponent was a bot (pass-and-play with friends, and online, pay full).
MatchReward? payMatch(
  WalletController? wallet, {
  required List<Player> players,
  required String winnerId,
  required String? localPlayerId,
  bool localPlayerLeft = false,
}) {
  if (wallet == null || localPlayerLeft) return null;
  final mine = localPlayerId == null
      ? {for (final p in players) if (!p.isBot) p.id}
      : {localPlayerId};
  if (mine.isEmpty || !players.any((p) => mine.contains(p.id))) return null;
  final humans = players.where((p) => !p.isBot).length;
  return wallet.earnMatch(
    won: mine.contains(winnerId),
    opponents: players.length - 1,
    botsOnly: humans <= 1,
  );
}

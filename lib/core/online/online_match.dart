import '../dice.dart';
import 'match_sync.dart';
import 'network_session.dart';
import 'online_backend.dart';
import 'room.dart';

/// Everything a game screen needs to play a started room online: the backend,
/// the room as it was when the host started it, and which device this is.
class OnlineMatch {
  final OnlineBackend backend;
  final Room room;
  final String uid;

  /// The host's die. Null → real randomness; tests pass a seeded one.
  final Dice? dice;

  OnlineMatch({
    required this.backend,
    required this.room,
    required this.uid,
    this.dice,
  }) : assert(room.seatOf(uid) != null, 'this device holds no seat');

  /// What a match screen pops with when the host called a rematch (F5): the
  /// room screen underneath then stays open for the next round instead of
  /// leaving the room.
  static const String rematchResult = 'rematch';

  NetworkSession get session => NetworkSession.forUid(room, uid)!;

  /// Build and start the sync loop for [engine].
  MatchSync connect(
    MatchEngine engine, {
    Duration? humanAutoPick,
    Duration? botAutoPick,
  }) =>
      MatchSync(
        backend: backend,
        code: room.code,
        session: session,
        engine: engine,
        localUid: uid,
        seatOwners: room.seatOwners,
        hostUid: room.hostUid,
        round: room.round,
        dice: dice,
        humanAutoPick: humanAutoPick ?? const Duration(seconds: 5),
        botAutoPick: botAutoPick ?? const Duration(milliseconds: 700),
      )..start();
}

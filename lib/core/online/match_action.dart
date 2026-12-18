import 'package:flutter/foundation.dart';

import '../emotes.dart';

/// What a log entry does. Both games roll; only Ludo also picks a token.
/// [forfeit] (F15) is never a turn: the host appends it when a guest's device
/// has been away too long, and every device removes that seat at the same
/// point in the log. Guests can't send it (the host drops such an intent).
///
/// Older app versions don't know [forfeit]: their `tryParse` returns null for
/// it, so they drop the entry rather than crash.
enum MatchActionType { roll, select, forfeit }

/// One settled step of an online match, as the **host** decided it and
/// broadcast it to every device (host included).
///
/// A forfeit names the removed seat in [playerId], with [value] 0.
///
/// Actions form an append-only log numbered from 0 by [seq]. Every device
/// replays the log, in order, into its own engine copy — so the same
/// step-by-step animations and `GameEvent`s (sound, haptics) play on every
/// phone, and all engines stay identical. A roll carries the host's real die
/// face in [value]; a select carries the chosen token's id.
@immutable
class MatchAction {
  final int seq;
  final String playerId;
  final MatchActionType type;
  final int value;

  const MatchAction({
    required this.seq,
    required this.playerId,
    required this.type,
    required this.value,
  });

  Map<String, dynamic> toJson() => {
        'seq': seq,
        'playerId': playerId,
        'type': type.name,
        'value': value,
      };

  /// Null for anything malformed — a bad remote payload is dropped, never
  /// thrown at the game screen.
  static MatchAction? tryParse(Object? raw) {
    if (raw is! Map) return null;
    try {
      final type = MatchActionType.values
          .firstWhere((t) => t.name == raw['type'] as String);
      return MatchAction(
        seq: raw['seq'] as int,
        playerId: raw['playerId'] as String,
        type: type,
        value: raw['value'] as int,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  String toString() => 'MatchAction#$seq($playerId ${type.name} $value)';
}

/// A guest asking the host to play its turn: "roll for me" or "move token N".
///
/// A guest never supplies a die value — the host rolls. [basedOn] is how many
/// actions the guest had applied when it asked; the host only honours an
/// intent made against its own current log length, which drops both duplicate
/// taps and requests that went stale while the network caught up.
@immutable
class MatchIntent {
  /// The sending device. The backend rules pin this to the signed-in user, and
  /// the host checks it actually holds [playerId]'s seat.
  final String uid;
  final String playerId;
  final MatchActionType type;

  /// The token id for a select; unused for a roll.
  final int? tokenId;
  final int basedOn;

  const MatchIntent({
    required this.uid,
    required this.playerId,
    required this.type,
    required this.basedOn,
    this.tokenId,
  });

  Map<String, dynamic> toJson() => {
        'uid': uid,
        'playerId': playerId,
        'type': type.name,
        'basedOn': basedOn,
        if (tokenId != null) 'tokenId': tokenId,
      };

  static MatchIntent? tryParse(Object? raw) {
    if (raw is! Map) return null;
    try {
      final type = MatchActionType.values
          .firstWhere((t) => t.name == raw['type'] as String);
      return MatchIntent(
        uid: raw['uid'] as String,
        playerId: raw['playerId'] as String,
        type: type,
        basedOn: raw['basedOn'] as int,
        tokenId: raw['tokenId'] as int?,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  String toString() =>
      'MatchIntent($uid/$playerId ${type.name}${tokenId == null ? '' : ' $tokenId'} @$basedOn)';
}

/// A quick emote one player sent the table (F5). Not part of the move log:
/// it changes nothing in the game, so it travels on its own path and each
/// device just shows it on the sender's card for a moment.
@immutable
class MatchEmote {
  /// The sending device; the rules pin it to the signed-in user, and the
  /// receivers check it holds [playerId]'s seat.
  final String uid;
  final String playerId;
  final Emote emote;

  const MatchEmote({
    required this.uid,
    required this.playerId,
    required this.emote,
  });

  Map<String, dynamic> toJson() => {
        'uid': uid,
        'playerId': playerId,
        'emote': emote.id,
      };

  /// Null for anything malformed or an emote this build doesn't know.
  static MatchEmote? tryParse(Object? raw) {
    if (raw is! Map) return null;
    try {
      final emote = Emote.byId(raw['emote'] as String);
      if (emote == null) return null;
      return MatchEmote(
        uid: raw['uid'] as String,
        playerId: raw['playerId'] as String,
        emote: emote,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  String toString() => 'MatchEmote($uid/$playerId ${emote.id})';
}

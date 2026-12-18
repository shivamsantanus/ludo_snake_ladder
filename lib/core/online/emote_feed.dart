import 'dart:async';

import 'package:flutter/foundation.dart';

import '../emotes.dart';
import 'match_action.dart';
import 'online_backend.dart';

/// One emote on show on a player's card. [serial] tells two of the same
/// emote in a row apart, so the bubble pops again.
@immutable
class ShownEmote {
  final Emote emote;
  final int serial;

  const ShownEmote(this.emote, this.serial);
}

/// Quick emotes for one online match (F5): sends this player's, and keeps
/// track of which emote shows on whose card right now.
///
/// An emote shows on the sender's card for [showFor] (this device's own too:
/// it comes back through the backend like everyone else's). A newer one from
/// the same player replaces it. This device may send one every [cooldown],
/// so nobody floods the table.
class EmoteFeed extends ChangeNotifier {
  final OnlineBackend backend;
  final String code;
  final String localUid;

  /// This device's seat, or null when it has none to speak for.
  final String? localPlayerId;

  /// Which device holds each human seat: an emote claiming a seat its
  /// sender doesn't hold is dropped.
  final Map<String, String> seatOwners;

  final Duration showFor;
  final Duration cooldown;

  EmoteFeed({
    required this.backend,
    required this.code,
    required this.localUid,
    required this.localPlayerId,
    required this.seatOwners,
    this.showFor = const Duration(milliseconds: 2500),
    this.cooldown = const Duration(seconds: 3),
  });

  final Map<String, ShownEmote> _shown = {};
  final Map<String, Timer> _hideTimers = {};
  StreamSubscription<MatchEmote>? _sub;
  Timer? _cooldownTimer;
  int _serial = 0;
  bool _disposed = false;

  /// The emote on [playerId]'s card right now, if any.
  ShownEmote? shownFor(String playerId) => _shown[playerId];

  /// Whether this device may send an emote now.
  bool get canSend =>
      localPlayerId != null && _cooldownTimer == null && !_disposed;

  void start() {
    _sub = backend.watchEmotes(code).listen(_onEmote, onError: (Object e) {
      debugPrint('Emotes: $e');
    });
  }

  void _onEmote(MatchEmote e) {
    if (_disposed || seatOwners[e.playerId] != e.uid) return;
    _shown[e.playerId] = ShownEmote(e.emote, ++_serial);
    _hideTimers[e.playerId]?.cancel();
    _hideTimers[e.playerId] = Timer(showFor, () {
      _hideTimers.remove(e.playerId);
      _shown.remove(e.playerId);
      _notify();
    });
    _notify();
  }

  /// Send [emote] from this device's seat. Ignored while cooling down.
  void send(Emote emote) {
    final me = localPlayerId;
    if (!canSend || me == null) return;
    _cooldownTimer = Timer(cooldown, () {
      _cooldownTimer = null;
      _notify();
    });
    _notify();
    backend
        .sendEmote(code, MatchEmote(uid: localUid, playerId: me, emote: emote))
        .catchError((Object e) => debugPrint('Emote not sent: $e'));
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _sub?.cancel();
    _cooldownTimer?.cancel();
    for (final t in _hideTimers.values) {
      t.cancel();
    }
    super.dispose();
  }
}

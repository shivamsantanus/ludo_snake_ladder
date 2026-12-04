import 'dart:async';

import 'package:flutter/foundation.dart';

import '../dice.dart';
import 'match_action.dart';
import 'network_session.dart';
import 'online_backend.dart';

/// What [MatchSync] needs from a game engine — the narrow surface that lets one
/// sync loop drive both Ludo and Snakes & Ladders. Implemented by a small
/// adapter beside each game (`LudoMatchEngine`, `SnakeLadderMatchEngine`).
abstract class MatchEngine {
  /// Notifies on every engine state change; the sync re-checks readiness then.
  Listenable get listenable;

  String get currentPlayerId;
  bool get currentIsBot;
  bool get isFinished;

  /// Settled and waiting for the current player to roll.
  bool get canRoll;

  /// Settled and waiting for the current player to pick a token (Ludo only).
  bool get awaitingChoice;

  bool isLegalChoice(int tokenId);

  /// The token the shared strategy would play — for bots and idle timeouts.
  int autoPickTokenId();

  void applyRoll(int face);
  void applySelect(int tokenId);
}

/// Keeps this device's engine in lock-step with an online match
/// (host-authoritative — see `ONLINE_MULTIPLAYER.md`, Phase C).
///
/// **Every device, host included, only ever changes its engine by replaying
/// the action log** (`OnlineBackend.watchActions`), strictly in order, and
/// only once the engine has settled from the previous action. That single
/// path is what keeps the engines identical: same inputs, same order, same
/// deterministic rules. Animations, sounds and haptics then play the same on
/// every phone because they come out of the engine as usual.
///
/// Who may *produce* actions:
/// - The **host** rolls its own real die and publishes the result — for its own
///   seat, for bot seats, and on behalf of guests.
/// - A **guest** sends an intent ("roll" / "move token 2"). The host checks it
///   (right device for the seat, that seat's turn, the move is legal, and made
///   against the current log length) and publishes it, or drops it.
///
/// Ludo's "pick a token after a pause" also lives here rather than in the
/// engine: each device's engine would otherwise fire its own timer. Only the
/// device that owns the turn runs it, and broadcasts the pick like a tap.
class MatchSync extends ChangeNotifier {
  final OnlineBackend backend;
  final String code;
  final NetworkSession session;
  final MatchEngine engine;

  /// This device's uid, captured up front (not read from the backend each
  /// time) so one in-memory backend can stand in for several devices in tests.
  final String localUid;

  /// Which device holds each human seat (`playerId` → uid). The host checks a
  /// guest intent against it so nobody can play someone else's turn.
  final Map<String, String> seatOwners;

  /// The host's real die. Guests never roll.
  final Dice dice;

  /// How long a human may leave a token choice before it's auto-picked, and a
  /// bot's shorter "thinking" beat. Mirror `LudoGame.autoMoveAfter` /
  /// `botMoveDelay`. Mutable so tests can shorten them.
  Duration humanAutoPick;
  Duration botAutoPick;

  /// How long a guest waits for the host to answer an intent before letting
  /// the player try again (the host drops a stale intent silently).
  Duration intentTimeout;

  MatchSync({
    required this.backend,
    required this.code,
    required this.session,
    required this.engine,
    required this.localUid,
    required this.seatOwners,
    Dice? dice,
    this.humanAutoPick = const Duration(seconds: 5),
    this.botAutoPick = const Duration(milliseconds: 700),
    this.intentTimeout = const Duration(seconds: 4),
  }) : dice = dice ?? Dice();

  final Map<int, MatchAction> _pending = {};
  final List<MatchIntent> _inbox = [];
  int _applied = 0;
  int _published = 0;
  bool _awaitingHost = false;
  int _rollSignal = 0;

  StreamSubscription<MatchAction>? _actionsSub;
  StreamSubscription<MatchIntent>? _intentsSub;
  Timer? _autoPickTimer;
  int? _autoPickFor;
  Timer? _intentTimer;
  bool _pumping = false;
  bool _pumpAgain = false;
  bool _disposed = false;

  /// Something went wrong talking to the backend, in player-readable words.
  String? error;

  /// How many actions this engine has replayed — its position in the log.
  int get appliedCount => _applied;

  /// Bumps once per replayed roll, so the die can animate a roll this device
  /// didn't tap (see `DiceWidget.rollSignal`).
  int get rollSignal => _rollSignal;

  bool get _isMine => session.isMyTurn(engine.currentPlayerId);

  /// An action this device produced hasn't come back through the log yet.
  bool get _inFlight => session.isHost ? _published > _applied : _awaitingHost;

  bool get _settled => _pending.isEmpty && !_inFlight;

  /// The die may be rolled from this device right now.
  bool get canRoll => _isMine && _settled && engine.canRoll;

  /// A token may be picked from this device right now.
  bool get canSelect => _isMine && _settled && engine.awaitingChoice;

  /// True while this device has asked and is waiting for the host.
  bool get isWaitingForHost => _awaitingHost;

  void start() {
    engine.listenable.addListener(_pump);
    _actionsSub = backend.watchActions(code).listen(_onAction);
    if (session.isHost) {
      _intentsSub = backend.watchIntents(code).listen(_onIntent);
    }
    _pump();
  }

  // --- Asking ----------------------------------------------------------------

  void requestRoll() {
    if (!canRoll) return;
    _request(MatchActionType.roll);
  }

  void requestSelect(int tokenId) {
    if (!canSelect || !engine.isLegalChoice(tokenId)) return;
    _request(MatchActionType.select, tokenId: tokenId);
  }

  void _request(MatchActionType type, {int? tokenId}) {
    _cancelAutoPick();
    final playerId = engine.currentPlayerId;
    if (session.isHost) {
      _publish(
        type,
        playerId,
        type == MatchActionType.roll ? dice.roll() : tokenId!,
      );
    } else {
      _awaitingHost = true;
      _intentTimer?.cancel();
      _intentTimer = Timer(intentTimeout, () {
        // No answer — most likely the host dropped it as stale. Let the
        // player try again rather than freezing their die.
        if (_awaitingHost) {
          _awaitingHost = false;
          _notify();
        }
      });
      backend
          .sendIntent(
            code,
            MatchIntent(
              uid: localUid,
              playerId: playerId,
              type: type,
              tokenId: tokenId,
              basedOn: _applied,
            ),
          )
          .catchError((Object e) => _fail(e));
    }
    _notify();
  }

  /// Host only: append the next action to the log. It is applied here only
  /// when it comes back through [watchActions], same as on every guest.
  void _publish(MatchActionType type, String playerId, int value) {
    final action = MatchAction(
      seq: _published,
      playerId: playerId,
      type: type,
      value: value,
    );
    _published++;
    backend.publishAction(code, action).catchError((Object e) {
      // Roll the counter back so the turn can be retried.
      _published = _applied;
      _fail(e);
    });
  }

  void _fail(Object e) {
    _awaitingHost = false;
    error = e is OnlineException ? e.message : 'Lost touch with the match.';
    _notify();
  }

  // --- Receiving -------------------------------------------------------------

  void _onAction(MatchAction action) {
    if (action.seq < _applied) return; // already replayed (a re-delivery)
    _pending[action.seq] = action;
    if (session.isHost && action.seq >= _published) {
      _published = action.seq + 1; // e.g. the host rejoining an existing log
    }
    _pump();
  }

  void _onIntent(MatchIntent intent) {
    if (intent.basedOn < _applied) return; // already stale
    _inbox.add(intent);
    _pump();
  }

  /// The engine has settled at a point where the next action can land.
  bool get _atDecision =>
      engine.isFinished || engine.canRoll || engine.awaitingChoice;

  /// Replay every action that's ready, then (host) answer intents and (owner
  /// of the turn) arm the auto-pick. Re-entrant safe: applying an action makes
  /// the engine notify, which calls back in here synchronously.
  void _pump() {
    if (_disposed) return;
    if (_pumping) {
      _pumpAgain = true;
      return;
    }
    _pumping = true;
    try {
      do {
        _pumpAgain = false;
        _replayReady();
        if (session.isHost) _serveIntents();
      } while (_pumpAgain);
    } finally {
      _pumping = false;
    }
    _syncAutoPick();
    _notify();
  }

  void _replayReady() {
    while (true) {
      final next = _pending[_applied];
      if (next == null || !_atDecision) return;
      _pending.remove(_applied);
      _applied++;
      _awaitingHost = false;
      _intentTimer?.cancel();
      _apply(next);
    }
  }

  /// Apply [action] if it fits the engine's current decision point; otherwise
  /// consume it and do nothing. Every device makes the same call on the same
  /// log, so even a bad entry can't split the engines apart.
  void _apply(MatchAction action) {
    if (engine.isFinished || action.playerId != engine.currentPlayerId) return;
    switch (action.type) {
      case MatchActionType.roll:
        if (!engine.canRoll || !Dice.isValidFace(action.value)) return;
        _rollSignal++;
        engine.applyRoll(action.value);
      case MatchActionType.select:
        if (!engine.awaitingChoice || !engine.isLegalChoice(action.value)) {
          return;
        }
        engine.applySelect(action.value);
    }
  }

  /// Host only: turn the first valid guest intent into an action. Only when
  /// fully caught up, so it's judged against exactly the state it was made in.
  void _serveIntents() {
    if (!_settled || !_atDecision || engine.isFinished) return;
    while (_inbox.isNotEmpty) {
      final intent = _inbox.removeAt(0);
      if (!_isValidIntent(intent)) continue;
      _publish(
        intent.type,
        intent.playerId,
        intent.type == MatchActionType.roll ? dice.roll() : intent.tokenId!,
      );
      return; // one action per decision point; the rest go stale
    }
  }

  bool _isValidIntent(MatchIntent intent) {
    if (intent.basedOn != _applied) return false;
    if (intent.playerId != engine.currentPlayerId) return false;
    if (seatOwners[intent.playerId] != intent.uid) return false;
    return switch (intent.type) {
      MatchActionType.roll => engine.canRoll,
      MatchActionType.select => engine.awaitingChoice &&
          intent.tokenId != null &&
          engine.isLegalChoice(intent.tokenId!),
    };
  }

  // --- Auto-pick (Ludo) ------------------------------------------------------

  /// Arm the "pick a token for them" timer only on the device that owns the
  /// turn, once per decision point.
  void _syncAutoPick() {
    if (!canSelect) {
      _cancelAutoPick();
      return;
    }
    if (_autoPickFor == _applied) return; // already armed for this choice
    _autoPickFor = _applied;
    _autoPickTimer?.cancel();
    _autoPickTimer = Timer(
      engine.currentIsBot ? botAutoPick : humanAutoPick,
      () {
        if (canSelect) requestSelect(engine.autoPickTokenId());
      },
    );
  }

  void _cancelAutoPick() {
    _autoPickTimer?.cancel();
    _autoPickTimer = null;
    _autoPickFor = null;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    engine.listenable.removeListener(_pump);
    _actionsSub?.cancel();
    _intentsSub?.cancel();
    _autoPickTimer?.cancel();
    _intentTimer?.cancel();
    super.dispose();
  }
}

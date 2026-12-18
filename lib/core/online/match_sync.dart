import 'dart:async';

import 'package:flutter/foundation.dart';

import '../dice.dart';
import 'match_action.dart';
import 'network_session.dart';
import 'online_backend.dart';
import 'room.dart';

/// What [MatchSync] needs from a game engine — the narrow surface that lets one
/// sync loop drive both Ludo and Snakes & Ladders. Implemented by a small
/// adapter beside each game (`LudoMatchEngine`, `SnakeLadderMatchEngine`).
abstract class MatchEngine {
  /// Notifies on every engine state change; the sync re-checks readiness then.
  Listenable get listenable;

  String get currentPlayerId;
  String get currentPlayerName;
  bool get currentIsBot;
  bool get isFinished;

  /// Play moves with every animation delay at zero — for a (re)joining device
  /// replaying a log it missed, so it catches up at once instead of
  /// re-watching the whole match. Turning it off restores the normal pacing.
  set fastForward(bool on);

  /// Settled and waiting for the current player to roll.
  bool get canRoll;

  /// Settled and waiting for the current player to pick a token (Ludo only).
  bool get awaitingChoice;

  bool isLegalChoice(int tokenId);

  /// The token the shared strategy would play — for bots and idle timeouts.
  int autoPickTokenId();

  void applyRoll(int face);
  void applySelect(int tokenId);

  /// Whether [playerId]'s seat no longer plays: finished (Ludo places) or
  /// removed ([hasLeft]). Nobody waits on such a seat.
  bool isOut(String playerId);

  /// Whether [playerId] was removed from the match by a forfeit (F15).
  bool hasLeft(String playerId);

  /// Remove [playerId] from the match: their pieces leave the board, the turn
  /// order skips them, and the match ends if one player is left.
  void applyForfeit(String playerId);
}

/// Keeps this device's engine in lock-step with an online match
/// (host-authoritative — see `ONLINE_MULTIPLAYER.md`, Phases C and D).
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
///   seat, for bot seats, for players who are away, and on behalf of guests.
/// - A **guest** sends an intent ("roll" / "move token 2"). The host checks it
///   (right device for the seat, that seat's turn, the move is legal, and made
///   against the current log length) and publishes it, or drops it.
///
/// Ludo's "pick a token after a pause" also lives here rather than in the
/// engine: each device's engine would otherwise fire its own timer. Only the
/// device that owns the turn runs it, and broadcasts the pick like a tap.
///
/// **Robustness (Phase D):**
/// - On start it reads how long the log already is and replays up to there
///   with the engine fast-forwarded ([isCatchingUp]) — that's what makes
///   rejoining a match after the app was killed work.
/// - Each device marks itself present; when a human seat's device is away on
///   its turn, the host plays that turn like a bot after [proxyDelay], so one
///   dropped phone can't freeze everyone. They take over again on return.
/// - If the room disappears (the host closed it), [roomClosed] flips.
///
/// **Gone for good (F15):** every device times how long each other seat's
/// device has been away without a break ([awayLeft]: any return resets it).
/// - A guest away for [forfeitAfter]: the host appends a forfeit to the log,
///   so every device removes that seat at the same point. That player's own
///   device, when it comes back, sees [removed].
/// - The host away for [forfeitAfter]: nobody else may write the log, so the
///   match ends for every guest with no winner ([hostLeft]).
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

  /// The room's host device. Defaults to seat 0's occupant (the host always
  /// holds seat 0).
  final String? hostUid;

  /// The room's [Room.round] when this match started. A room on another
  /// round, or back to waiting, means the host called a rematch (F5).
  final int round;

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

  /// How long the host waits on an away player's turn before playing it.
  Duration proxyDelay;

  /// A seat whose device has never shown up counts as away only after this
  /// long — players open the board a beat apart, and the first few seconds
  /// shouldn't hand someone's turn to the host. A device seen once and then
  /// gone is away immediately.
  Duration absentGrace;

  /// How long a seat's device may be away, without a break, before it is out
  /// of the match (F15). Mutable so tests can shorten it.
  Duration forfeitAfter;

  MatchSync({
    required this.backend,
    required this.code,
    required this.session,
    required this.engine,
    required this.localUid,
    required this.seatOwners,
    this.hostUid,
    this.round = 1,
    Dice? dice,
    this.humanAutoPick = const Duration(seconds: 5),
    this.botAutoPick = const Duration(milliseconds: 700),
    this.intentTimeout = const Duration(seconds: 4),
    this.proxyDelay = const Duration(seconds: 3),
    this.absentGrace = const Duration(seconds: 15),
    this.forfeitAfter = const Duration(minutes: 2),
  }) : dice = dice ?? Dice();

  final Map<int, MatchAction> _pending = {};
  final List<MatchIntent> _inbox = [];
  int _applied = 0;
  int _published = 0;
  bool _awaitingHost = false;
  int _rollSignal = 0;

  /// Log length when this device joined; null until it's been read.
  int? _catchUpTo;

  /// Devices currently present; null until the first presence report (until
  /// then nobody is treated as away).
  Set<String>? _present;
  final Set<String> _everSeen = {};
  bool _graceOver = false;
  bool _roomClosed = false;
  bool _hostLeft = false;
  bool _rematched = false;
  bool _finishSent = false;

  /// When each away seat's device went away (playerId → time), for seats
  /// still in the match. Cleared the moment it comes back.
  final Map<String, DateTime> _awaySince = {};

  /// Fires when the next away seat runs out of time.
  Timer? _deadlineTimer;

  /// Repaints the away countdowns once a second.
  Timer? _countdownTicker;

  StreamSubscription<MatchAction>? _actionsSub;
  StreamSubscription<MatchIntent>? _intentsSub;
  StreamSubscription<Set<String>>? _presenceSub;
  StreamSubscription<Room?>? _roomSub;
  Timer? _autoPickTimer;
  int? _autoPickFor;
  Timer? _proxyTimer;
  int? _proxyFor;
  Timer? _intentTimer;
  Timer? _graceTimer;
  bool _pumping = false;
  bool _pumpAgain = false;
  bool _disposed = false;

  /// Something went wrong talking to the backend, in player-readable words.
  String? error;

  /// How many actions this engine has replayed — its position in the log.
  int get appliedCount => _applied;

  /// Bumps once per replayed roll, so the die can animate a roll this device
  /// didn't tap (see `DiceWidget.rollSignal`). Not bumped while catching up.
  int get rollSignal => _rollSignal;

  /// Still replaying the moves that happened before this device (re)joined.
  /// Screens mute sounds/haptics meanwhile — they'd all fire at once.
  bool get isCatchingUp => _catchUpTo == null || _applied < _catchUpTo!;

  /// The host closed the room; nothing more will happen in this match.
  bool get roomClosed => _roomClosed;

  /// The host called a rematch (F5): the room is on a new round, so this
  /// board is done and the screen goes back to the room.
  bool get rematched => _rematched;

  /// Guest only: the host's device was away for [forfeitAfter], so the match
  /// is over for everyone, with no winner (F15).
  bool get hostLeft => _hostLeft;

  /// This device's player was removed for being away too long (F15). The
  /// screen shows that and sends them home; the others play on.
  bool get removed => engine.hasLeft(session.localPlayerId);

  /// Nothing more will happen in this match on this device without a result
  /// screen: [roomClosed], [hostLeft] or [removed]. The screen lets the
  /// player leave freely.
  bool get endedHere => _roomClosed || _hostLeft || removed || _rematched;

  /// How long [playerId]'s seat has left before it is out of the match while
  /// its device is away (counts down from [forfeitAfter], stops at zero);
  /// null when that seat isn't away. Every device shows it on the seat's card.
  Duration? awayLeft(String playerId) {
    final since = _awaySince[playerId];
    if (since == null) return null;
    final left = forfeitAfter - DateTime.now().difference(since);
    return left.isNegative ? Duration.zero : left;
  }

  String get _hostUid => hostUid ?? seatOwners['p0'] ?? '';

  bool get _isMine => session.isMyTurn(engine.currentPlayerId);

  /// An action this device produced hasn't come back through the log yet.
  bool get _inFlight => session.isHost ? _published > _applied : _awaitingHost;

  bool get _settled => _pending.isEmpty && !_inFlight;

  bool get _live =>
      !isCatchingUp && !_roomClosed && !_hostLeft && !removed && !_rematched;

  /// The die may be rolled from this device right now.
  bool get canRoll => _live && _isMine && _settled && engine.canRoll;

  /// A token may be picked from this device right now.
  bool get canSelect => _live && _isMine && _settled && engine.awaitingChoice;

  /// True while this device has asked and is waiting for the host.
  bool get isWaitingForHost => _awaitingHost;

  /// Whether device [uid] counts as away (never for this device itself).
  bool _uidAway(String? uid) {
    final present = _present;
    if (uid == null || uid == localUid || present == null) return false;
    if (present.contains(uid)) return false;
    return _graceOver || _everSeen.contains(uid);
  }

  /// Whether [playerId]'s seat is a human whose device is away. Bots never
  /// are — the host always plays them.
  bool isAway(String playerId) => _uidAway(seatOwners[playerId]);

  /// One line telling this player what the match is waiting on, or null when
  /// nothing needs saying (e.g. it's their own turn).
  String? get statusText {
    if (_roomClosed) return 'The host closed the room.';
    if (_hostLeft) return 'The host left.';
    if (isCatchingUp) return 'Catching up…';
    if (engine.isFinished) return null;
    if (!session.isHost && _uidAway(_hostUid)) {
      return 'Lost touch with the host — waiting for them to come back…';
    }
    if (_isMine) return null;
    final name = engine.currentPlayerName;
    if (isAway(engine.currentPlayerId)) {
      return session.isHost
          ? '$name is away — playing for them'
          : '$name is away — the host is playing for them';
    }
    return 'Waiting for $name…';
  }

  void start() {
    engine.listenable.addListener(_pump);
    _actionsSub = backend.watchActions(code).listen(_onAction);
    if (session.isHost) {
      _intentsSub = backend.watchIntents(code).listen(_onIntent);
    }
    _presenceSub = backend.watchPresence(code).listen(_onPresence);
    _roomSub = backend.watchRoom(code).listen((room) {
      if (room == null && !_roomClosed) {
        _roomClosed = true;
        _cancelTimers();
        _notify();
      } else if (room != null &&
          !_rematched &&
          (room.round != round || room.status == RoomStatus.waiting)) {
        _rematched = true;
        _cancelTimers();
        _notify();
      }
    });
    _graceTimer = Timer(absentGrace, () {
      _graceOver = true;
      _pump();
    });
    backend
        .setPresence(code, localUid, online: true)
        .catchError((Object e) => _fail(e));
    backend.actionCount(code).then((n) {
      _catchUpTo = n;
      _pump();
    }, onError: (Object e) {
      // Can't tell how far behind we are — just replay at normal speed.
      _catchUpTo = 0;
      _fail(e);
      _pump();
    });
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
      // ...and let the away-cover and auto-pick timers arm again for this
      // same decision: they arm once per log position, so without this a
      // failed cover write (a network blip) froze the match until the away
      // player came back (R1 two-phone pass, 2026-12-11).
      _proxyFor = null;
      _autoPickFor = null;
      _fail(e);
      _pump();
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

  void _onPresence(Set<String> present) {
    _present = present;
    _everSeen.addAll(present);
    _pump();
  }

  /// The engine has settled at a point where the next action can land.
  bool get _atDecision =>
      engine.isFinished || engine.canRoll || engine.awaitingChoice;

  /// Replay every action that's ready, then (host) answer intents and cover
  /// for away players, and (owner of the turn) arm the auto-pick. Re-entrant
  /// safe: applying an action makes the engine notify, which calls back in
  /// here synchronously.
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
        _trackAway();
        if (session.isHost && _live) {
          if (!_serveForfeit()) _serveIntents();
        }
      } while (_pumpAgain);
    } finally {
      _pumping = false;
    }
    _syncAutoPick();
    _syncProxy();
    _sendFinish();
    _notify();
  }

  /// Host only: once the match has a result, mark the room finished, so a
  /// guest leaving from the result screen frees its seat (F5). Once.
  void _sendFinish() {
    if (_finishSent || !session.isHost || !engine.isFinished) return;
    if (isCatchingUp || _roomClosed || _rematched) return;
    _finishSent = true;
    backend.finishMatch(code).catchError((Object _) {});
  }

  void _replayReady() {
    // Wait to learn the log length first, so we know which moves to skip
    // through and which to animate.
    if (_catchUpTo == null) return;
    while (true) {
      final next = _pending[_applied];
      if (next == null || !_atDecision) break;
      _pending.remove(_applied);
      final catchingUp = _applied < _catchUpTo!;
      engine.fastForward = catchingUp;
      _applied++;
      _awaitingHost = false;
      _intentTimer?.cancel();
      error = null; // a move came through, so we're in touch again
      _apply(next, catchingUp: catchingUp);
    }
    // Caught up and the last fast move has settled → back to normal pacing.
    if (!isCatchingUp && _atDecision) engine.fastForward = false;
  }

  /// Apply [action] if it fits the engine's current decision point; otherwise
  /// consume it and do nothing. Every device makes the same call on the same
  /// log, so even a bad entry can't split the engines apart.
  void _apply(MatchAction action, {required bool catchingUp}) {
    if (engine.isFinished) return;
    if (action.type == MatchActionType.forfeit) {
      if (!engine.isOut(action.playerId)) engine.applyForfeit(action.playerId);
      return;
    }
    if (action.playerId != engine.currentPlayerId) return;
    switch (action.type) {
      case MatchActionType.roll:
        if (!engine.canRoll || !Dice.isValidFace(action.value)) return;
        if (!catchingUp) _rollSignal++;
        engine.applyRoll(action.value);
      case MatchActionType.select:
        if (!engine.awaitingChoice || !engine.isLegalChoice(action.value)) {
          return;
        }
        engine.applySelect(action.value);
      case MatchActionType.forfeit:
        return; // handled above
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
      // Only the host decides who's out.
      MatchActionType.forfeit => false,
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

  // --- Covering for away players (host) --------------------------------------

  bool get _shouldProxy =>
      session.isHost &&
      _live &&
      _settled &&
      !engine.isFinished &&
      (engine.canRoll || engine.awaitingChoice) &&
      isAway(engine.currentPlayerId);

  /// Arm the host's "play this away player's turn" timer once per decision
  /// point. It re-checks on firing, so a player who comes back in the
  /// meantime plays their own turn.
  void _syncProxy() {
    if (!_shouldProxy) {
      _proxyTimer?.cancel();
      _proxyTimer = null;
      _proxyFor = null;
      return;
    }
    if (_proxyFor == _applied) return;
    _proxyFor = _applied;
    _proxyTimer?.cancel();
    _proxyTimer = Timer(proxyDelay, () {
      if (!_shouldProxy) return;
      final playerId = engine.currentPlayerId;
      if (engine.canRoll) {
        _publish(MatchActionType.roll, playerId, dice.roll());
      } else {
        _publish(MatchActionType.select, playerId, engine.autoPickTokenId());
      }
      _notify();
    });
  }

  // --- Gone for good (F15) ---------------------------------------------------

  /// The seat held by the host's device.
  String? get _hostSeat {
    for (final e in seatOwners.entries) {
      if (e.value == _hostUid) return e.key;
    }
    return null;
  }

  /// Start or stop each seat's away clock from the latest presence, arm the
  /// timer for the next one to run out, and (guest) end the match once the
  /// host's has.
  void _trackAway() {
    if (_disposed || _roomClosed || _hostLeft || removed || isCatchingUp) {
      _stopAwayClocks();
      return;
    }
    final now = DateTime.now();
    final hostSeat = _hostSeat;
    for (final MapEntry(key: playerId, value: uid) in seatOwners.entries) {
      // The host's seat counts even once it has finished: the host still
      // runs the match.
      final counts = !engine.isFinished &&
          (playerId == hostSeat || !engine.isOut(playerId)) &&
          _uidAway(uid);
      if (counts) {
        _awaySince.putIfAbsent(playerId, () => now);
      } else {
        _awaySince.remove(playerId);
      }
    }

    if (!session.isHost && hostSeat != null) {
      final left = awayLeft(hostSeat);
      if (left != null && left == Duration.zero) {
        _hostLeft = true;
        _cancelTimers();
        return;
      }
    }

    if (_awaySince.isEmpty) {
      _stopAwayClocks();
      return;
    }
    _countdownTicker ??=
        Timer.periodic(const Duration(seconds: 1), (_) => _notify());
    // Wake for the next clock to run out. One that already has is served by
    // the host at its next settled point (the engine settling pumps), so it
    // needs no timer of its own; re-arming a zero timer here would spin
    // while that forfeit is in flight.
    final upcoming = [
      for (final since in _awaySince.values)
        if (since.add(forfeitAfter).difference(now) case final d
            when d > Duration.zero)
          d
    ];
    _deadlineTimer?.cancel();
    _deadlineTimer = upcoming.isEmpty
        ? null
        : Timer(upcoming.reduce((a, b) => a < b ? a : b), _pump);
  }

  void _stopAwayClocks() {
    _awaySince.clear();
    _deadlineTimer?.cancel();
    _deadlineTimer = null;
    _countdownTicker?.cancel();
    _countdownTicker = null;
  }

  /// Host only: append a forfeit for the first guest seat whose time is up.
  /// Only at a settled decision point, so it lands between two moves on every
  /// device. Returns whether it published one.
  bool _serveForfeit() {
    if (!_settled || !_atDecision || engine.isFinished) return false;
    for (final playerId in _awaySince.keys) {
      if (playerId == session.localPlayerId) continue;
      if (awayLeft(playerId) != Duration.zero) continue;
      _publish(MatchActionType.forfeit, playerId, 0);
      return true;
    }
    return false;
  }

  void _cancelTimers() {
    _stopAwayClocks();
    _cancelAutoPick();
    _proxyTimer?.cancel();
    _intentTimer?.cancel();
    _graceTimer?.cancel();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// The app went to the background (screen locked, another app opened) or
  /// came back. A locked phone can keep its connection open for minutes while
  /// its app is frozen, so its own auto-roll never fires and everyone waits on
  /// a die nobody can roll (R1 device pass, 2026-12-11). So say "away" at
  /// once: the host covers this seat's turns after [proxyDelay], and a host
  /// going away shows guests "Lost touch with the host". Back in the
  /// foreground → present again, and this device plays its own turns.
  void setForeground(bool foreground) {
    if (_disposed || _roomClosed || _rematched) return;
    backend
        .setPresence(code, localUid, online: foreground)
        .catchError((Object _) {});
  }

  @override
  void dispose() {
    if (_disposed) return; // idempotent — a screen and a test may both call it
    _disposed = true;
    engine.listenable.removeListener(_pump);
    _actionsSub?.cancel();
    _intentsSub?.cancel();
    _presenceSub?.cancel();
    _roomSub?.cancel();
    _cancelTimers();
    // Going away on purpose: say so now rather than waiting for the server to
    // notice the connection is gone. Errors don't matter at this point.
    backend
        .setPresence(code, localUid, online: false)
        .catchError((Object _) {});
    super.dispose();
  }
}

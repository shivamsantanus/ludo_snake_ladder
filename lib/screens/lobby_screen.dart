import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/game_storage.dart';
import '../core/online/firebase_online_backend.dart';
import '../core/online/network_probe.dart';
import '../core/online/online_backend.dart';
import '../core/online/online_bootstrap.dart';
import '../core/online/online_match.dart';
import '../core/online/room.dart';
import '../games/ludo/ludo_screen.dart';
import '../games/snake_and_ladder/snake_ladder_screen.dart';
import '../theme/app_theme.dart';
import '../widgets/game_dock.dart';
import 'home_screen.dart';

/// Entry point for online play: pick a game and a name, then either open a new
/// room (and share its code) or join someone else's by code.
///
/// The backend is resolved lazily via [resolveOnlineBackend] — Firebase when
/// it's configured, an in-memory stand-in otherwise — and can be injected
/// outright, which is how every test runs this flow without a network. When
/// the backend isn't networked a prominent notice says so, because a lobby
/// that looks like it works but reaches nobody is worse than no lobby at all.
class OnlineLobbyScreen extends StatefulWidget {
  /// Overrides the resolved backend. Tests pass one in; the app leaves it null.
  final OnlineBackend? backend;

  const OnlineLobbyScreen({super.key, this.backend});

  @override
  State<OnlineLobbyScreen> createState() => _OnlineLobbyScreenState();
}

class _OnlineLobbyScreenState extends State<OnlineLobbyScreen> {
  /// Null until the backend has been resolved (Firebase init is async and can
  /// fail over to the in-memory stand-in), which the build treats as loading.
  OnlineBackend? _backend;

  final TextEditingController _name = TextEditingController(text: 'Player 1');
  final TextEditingController _code = TextEditingController();

  GameType _gameType = GameType.ludo;
  bool _busy = false;
  String? _error;

  /// Technical cause of [_error], for the test-build connection check.
  String? _errorDetail;

  final GameStorage _storage = GameStorage();

  @override
  void initState() {
    super.initState();
    // Pre-fill the last room this device was in: if the app was killed
    // mid-match, rejoining is just "Join room" (a seated device gets its seat
    // back and the board catches up).
    _storage.loadLastRoom().then((code) {
      if (mounted && code != null && _code.text.isEmpty) {
        setState(() => _code.text = code);
      }
    });
    final injected = widget.backend;
    if (injected != null) {
      _backend = injected;
      injected.signIn().ignore();
      return;
    }
    resolveOnlineBackend().then((backend) {
      if (!mounted) return;
      setState(() => _backend = backend);
      // A head start only — Create/Join sign in again (sharing this attempt
      // if it's still running) and surface any failure there.
      backend.signIn().ignore();
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    // The resolved backend is process-wide and cached (and an injected one
    // belongs to the caller), so this screen never disposes it — signing out
    // on leaving the lobby would cost a returning player their seat.
    super.dispose();
  }

  String get _playerName {
    final typed = _name.text.trim();
    return typed.isEmpty ? 'Player 1' : typed;
  }

  /// Run a backend call with the busy/error plumbing every action shares, and
  /// open the room lobby on success. Actions are only reachable from a built
  /// UI, which requires a resolved backend, so [backend] is non-null here.
  Future<void> _run(
    OnlineBackend backend,
    Future<Room> Function() action,
  ) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _errorDetail = null;
    });
    final navigator = Navigator.of(context);
    try {
      final room = await action();
      _storage.saveLastRoom(room.code);
      if (!mounted) return;
      await navigator.push(MaterialPageRoute(
        builder: (_) => RoomLobbyScreen(backend: backend, code: room.code),
      ));
    } on OnlineException catch (e) {
      debugPrint('Online lobby error: $e');
      if (mounted) {
        setState(() {
          _error = e.message;
          _errorDetail = e.detail;
        });
      }
    } catch (e) {
      // Anything the backend didn't translate (a raw Firebase/platform error).
      // Without this the spinner just stopped and the player saw nothing at
      // all — exactly what a second test phone reported on first go-live.
      debugPrint('Online lobby error: $e');
      if (mounted) {
        setState(() {
          _error = OnlineException.unexpected.message;
          _errorDetail = '$e';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create(OnlineBackend backend) => _run(backend, () async {
        await backend.signIn();
        return backend.createRoom(
          gameType: _gameType == GameType.ludo
              ? GameStorage.ludo
              : GameStorage.snakeLadder,
          hostName: _playerName,
        );
      });

  Future<void> _join(OnlineBackend backend) {
    if (!RoomCode.isValid(_code.text)) {
      setState(() =>
          _error = 'Room codes are ${RoomCode.length} letters and numbers.');
      return Future.value();
    }
    return _run(backend, () async {
      await backend.signIn();
      return backend.joinRoom(
        code: RoomCode.normalize(_code.text),
        name: _playerName,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final backend = _backend;
    return Scaffold(
      appBar: AppBar(title: const Text('Play online')),
      body: PaperBackground(
        child: SafeArea(
          // Null while the backend is still resolving (Firebase init is async).
          child: backend == null
              ? const Center(child: CircularProgressIndicator())
              : _buildForm(context, backend),
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context, OnlineBackend backend) {
    final palette = context.palette;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        if (!backend.isNetworked) const _PreviewNotice(),
        Text('Your name',
            style:
                AppTextStyles.title.copyWith(fontSize: 18, color: palette.ink)),
        const SizedBox(height: 10),
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'Player 1'),
        ),
        const SizedBox(height: 26),
        Text('Which game?',
            style:
                AppTextStyles.title.copyWith(fontSize: 18, color: palette.ink)),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _GameChoice(
                label: 'Ludo',
                accent: AppColors.primary,
                selected: _gameType == GameType.ludo,
                onTap: () => setState(() => _gameType = GameType.ludo),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _GameChoice(
                label: 'Snakes & Ladders',
                accent: AppColors.playerGreen,
                selected: _gameType == GameType.snakeAndLadder,
                onTap: () =>
                    setState(() => _gameType = GameType.snakeAndLadder),
              ),
            ),
          ],
        ),
        const SizedBox(height: 26),
        SizedBox(
          height: 58,
          child: ElevatedButton.icon(
            onPressed: _busy ? null : () => _create(backend),
            icon: const Icon(Icons.add_rounded, size: 26),
            label: const Text('Create a room'),
          ),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(child: Divider(color: palette.surfaceLine)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text('or join one',
                  style: AppTextStyles.body
                      .copyWith(fontSize: 13, color: palette.inkSoft)),
            ),
            Expanded(child: Divider(color: palette.surfaceLine)),
          ],
        ),
        const SizedBox(height: 22),
        TextField(
          controller: _code,
          textCapitalization: TextCapitalization.characters,
          inputFormatters: [
            LengthLimitingTextInputFormatter(RoomCode.length),
          ],
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: 6,
          ),
          textAlign: TextAlign.center,
          decoration: const InputDecoration(hintText: 'ROOM CODE'),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 52,
          child: OutlinedButton.icon(
            onPressed: _busy ? null : () => _join(backend),
            icon: const Icon(Icons.login_rounded),
            label: const Text('Join room'),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 16),
          _ErrorText(_error!),
        ],
        // Test builds only: lets a tester screenshot the real cause instead of
        // needing USB debugging to read logs.
        if (!kReleaseMode && backend is FirebaseOnlineBackend) ...[
          const SizedBox(height: 20),
          _ConnectionCheck(backend: backend, detail: _errorDetail),
        ],
      ],
    );
  }
}

/// Test-build-only panel: is this phone signed in, is its live database link
/// open, and what exactly did the last failure say. Built after a OnePlus
/// Nord couldn't create or join rooms while another phone on the same build
/// could, with no way to read its logs.
class _ConnectionCheck extends StatefulWidget {
  final FirebaseOnlineBackend backend;
  final String? detail;

  const _ConnectionCheck({required this.backend, required this.detail});

  @override
  State<_ConnectionCheck> createState() => _ConnectionCheckState();
}

class _ConnectionCheckState extends State<_ConnectionCheck> {
  /// Null until the network test has run; empty while it's running.
  List<String>? _probe;

  Future<void> _runProbe() async {
    setState(() => _probe = const []);
    final lines = await NetworkProbe.run();
    if (mounted) setState(() => _probe = lines);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final style =
        AppTextStyles.body.copyWith(fontSize: 12, color: palette.inkSoft);
    final probe = _probe;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: palette.surfaceLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StreamBuilder<bool>(
            stream: widget.backend.connected,
            builder: (context, snapshot) {
              final uid = widget.backend.currentUid;
              final linked = snapshot.data;
              return SelectableText.rich(
                TextSpan(style: style, children: [
                  TextSpan(
                    text: 'Connection check (test build)\n',
                    style: style.copyWith(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(
                    text:
                        'Signed in: ${uid == null ? 'NO' : 'yes (${uid.substring(0, 6)}…)'}\n',
                  ),
                  TextSpan(
                    text: 'Database link: ${switch (linked) {
                      true => 'open',
                      false => 'NOT open',
                      null => 'checking…',
                    }}\n',
                  ),
                  if (snapshot.hasError)
                    TextSpan(text: 'Link error: ${snapshot.error}\n'),
                  TextSpan(text: 'Last error: ${widget.detail ?? '—'}'),
                ]),
              );
            },
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: probe != null && probe.isEmpty ? null : _runProbe,
            child: Text(probe != null && probe.isEmpty
                ? 'Testing… (up to a minute)'
                : 'Run network test'),
          ),
          if (probe != null && probe.isNotEmpty)
            SelectableText(probe.join('\n'), style: style),
        ],
      ),
    );
  }
}

/// The room itself: the code to share, who's in, and the host's controls.
class RoomLobbyScreen extends StatefulWidget {
  final OnlineBackend backend;
  final String code;

  const RoomLobbyScreen({
    super.key,
    required this.backend,
    required this.code,
  });

  @override
  State<RoomLobbyScreen> createState() => _RoomLobbyScreenState();
}

class _RoomLobbyScreenState extends State<RoomLobbyScreen> {
  String? _error;

  /// The match screen has been opened for this room. Room updates keep
  /// arriving while it's up; this stops each of them opening another one.
  bool _launched = false;

  /// The room as last seen, so a board closing for a rematch can check
  /// whether the host has already started the next round.
  Room? _latest;

  String? get _uid => widget.backend.currentUid;

  /// Once the host has started (and fixed the shared seed), every seated
  /// device opens the board — roster from the room, session from this device's
  /// seat. Leaving the board leaves the room too, unless the host called a
  /// rematch (F5): then this room stays open for the next round.
  void _maybeLaunch(Room room) {
    final uid = _uid;
    if (_launched ||
        uid == null ||
        room.status != RoomStatus.inProgress ||
        room.matchSeed == null ||
        room.seatOf(uid) == null) {
      return;
    }
    _launched = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final online = OnlineMatch(backend: widget.backend, room: room, uid: uid);
      // Each device paints its own player in their pick; a clashing seat
      // gets a free colour here only (F18).
      final players = room.playersAsSeenBy(uid);
      final result = await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => room.gameType == GameStorage.ludo
            ? LudoScreen(players: players, online: online)
            : SnakeLadderScreen(players: players, online: online),
      ));
      if (!mounted) return;
      if (result == OnlineMatch.rematchResult) {
        setState(() => _launched = false);
        // The host may already have started the next round.
        if (_latest case final latest?) _maybeLaunch(latest);
        return;
      }
      await _leave();
    });
  }

  Future<void> _act(Future<void> Function() action) async {
    setState(() => _error = null);
    try {
      await action();
    } on OnlineException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      debugPrint('Online room error: $e');
      if (mounted) setState(() => _error = OnlineException.unexpected.message);
    }
  }

  Future<void> _copyCode() async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: widget.code));
    messenger.showSnackBar(
      const SnackBar(content: Text('Room code copied')),
    );
  }

  Future<void> _leave() async {
    final navigator = Navigator.of(context);
    await widget.backend.leaveRoom(widget.code);
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Room')),
        body: PaperBackground(
          child: SafeArea(
            child: StreamBuilder<Room?>(
              stream: widget.backend.watchRoom(widget.code),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final room = snapshot.data;
                if (room == null) return _RoomEnded(onBack: _leave);
                _latest = room;
                _maybeLaunch(room);
                return _buildRoom(context, room);
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRoom(BuildContext context, Room room) {
    final palette = context.palette;
    final uid = _uid;
    final isHost = uid != null && room.isHost(uid);
    final mySeat = uid == null ? null : room.seatOf(uid);
    final started = room.status != RoomStatus.waiting;
    // The colours as this device will show them in the match.
    final shown = room.playersAsSeenBy(uid);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        if (!widget.backend.isNetworked) const _PreviewNotice(),
        if (room.round > 1 && room.status == RoomStatus.waiting) ...[
          _RoundBanner(room: room, isHost: isHost),
          const SizedBox(height: 14),
        ],
        _CodeCard(code: room.code, onCopy: _copyCode),
        const SizedBox(height: 24),
        Row(
          children: [
            Text('Players',
                style: AppTextStyles.title
                    .copyWith(fontSize: 18, color: palette.ink)),
            const Spacer(),
            Text('${room.seats.length} / ${Room.maxSeats}',
                style: AppTextStyles.body
                    .copyWith(fontSize: 14, color: palette.inkSoft)),
          ],
        ),
        const SizedBox(height: 12),
        for (final seat in room.seats)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _SeatTile(
              seat: seat,
              color: shown[seat.index].color,
              isHostSeat: seat.index == 0,
              isYou: mySeat != null && seat.index == mySeat.index,
              onColor: !started && mySeat != null && seat.index == mySeat.index
                  ? (c) => _act(() => widget.backend
                      .setSeatColor(room.code, seat.index, c.toARGB32()))
                  : null,
              onRemove: isHost && !started && seat.index != 0
                  ? () => _act(
                      () => widget.backend.removeSeat(room.code, seat.index))
                  : null,
            ),
          ),
        if (isHost && !started && !room.isFull) ...[
          const SizedBox(height: 4),
          OutlinedButton.icon(
            onPressed: () => _act(() => widget.backend.addBot(room.code)),
            icon: const Icon(Icons.smart_toy_rounded),
            label: const Text('Add a bot'),
          ),
        ],
        const SizedBox(height: 26),
        if (started)
          _MatchStartedPanel(finished: room.status == RoomStatus.finished)
        else if (isHost)
          SizedBox(
            height: 58,
            child: ElevatedButton.icon(
              onPressed: room.canStart
                  ? () => _act(() => widget.backend.startMatch(room.code))
                  : null,
              icon: const Icon(Icons.play_arrow_rounded, size: 26),
              label: Text(room.canStart
                  ? 'Start match'
                  : 'Waiting for one more player'),
            ),
          )
        else
          _WaitingForHost(hostName: room.seats.first.name),
        if (_error != null) ...[
          const SizedBox(height: 16),
          _ErrorText(_error!),
        ],
        const SizedBox(height: 12),
        TextButton.icon(
          onPressed: _leave,
          icon: const Icon(Icons.logout_rounded, size: 20),
          label: Text(isHost ? 'Close room' : 'Leave room'),
        ),
      ],
    );
  }
}

/// The share code, big and legible — this is the one thing a player has to
/// read out to someone across a table.
class _CodeCard extends StatelessWidget {
  final String code;
  final VoidCallback onCopy;

  const _CodeCard({required this.code, required this.onCopy});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.12),
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.4)),
        boxShadow: kSoftShadow,
      ),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Column(
        children: [
          Text('Share this code',
              style: AppTextStyles.body
                  .copyWith(fontSize: 13, color: palette.inkSoft)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                code,
                style: const TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 8,
                  color: AppColors.primaryDeep,
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                onPressed: onCopy,
                icon: const Icon(Icons.copy_rounded),
                color: AppColors.primaryDeep,
                tooltip: 'Copy room code',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One row of the player list. Your own seat also has a "Your colour" row
/// while the room is waiting (F18): pick any colour, even one someone else
/// has.
class _SeatTile extends StatelessWidget {
  final RoomSeat seat;

  /// The seat's colour as this device shows it (see `Room.playersAsSeenBy`).
  final Color color;
  final bool isHostSeat;
  final bool isYou;
  final VoidCallback? onRemove;

  /// Non-null on your own seat before the match starts: pick a colour.
  final ValueChanged<Color>? onColor;

  const _SeatTile({
    required this.seat,
    required this.color,
    required this.isHostSeat,
    required this.isYou,
    this.onRemove,
    this.onColor,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: palette.surfaceLine),
        boxShadow: kSoftShadow,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        children: [
          _who(palette),
          if (onColor case final pick?) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text('Your colour',
                      style: AppTextStyles.body
                          .copyWith(fontSize: 13, color: palette.inkSoft)),
                ),
                for (final c in AppColors.players)
                  _Swatch(
                    key:
                        ValueKey('seat-colour-${AppColors.players.indexOf(c)}'),
                    color: c,
                    selected: c == color,
                    onTap: () => pick(c),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _who(AppPalette palette) => Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
            alignment: Alignment.center,
            child: seat.isBot
                ? const Icon(Icons.smart_toy_rounded,
                    color: Colors.white, size: 20)
                : Text('${seat.index + 1}',
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              seat.name,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.ink,
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
            ),
          ),
          if (isYou) const _Tag('You', AppColors.playerBlue),
          if (isHostSeat) const _Tag('Host', AppColors.primary),
          if (seat.isBot) const _Tag('Bot', AppColors.playerGreen),
          if (onRemove != null)
            IconButton(
              onPressed: onRemove,
              icon: Icon(Icons.close_rounded, color: palette.inkSoft),
              tooltip: 'Remove ${seat.name}',
            ),
        ],
      );
}

/// One dot of the "Your colour" row, as on the local setup screen: the
/// picked one is ringed and checked. The tap area is a full 40 dp.
class _Swatch extends StatelessWidget {
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _Swatch({
    super.key,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'Colour ${AppColors.players.indexOf(color) + 1}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? context.palette.ink : Colors.white,
                  width: selected ? 2 : 1.5,
                ),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: color.withValues(alpha: 0.5),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              alignment: Alignment.center,
              child: selected
                  ? const Icon(Icons.check_rounded,
                      color: Colors.white, size: 15)
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String label;
  final Color color;

  const _Tag(this.label, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _GameChoice extends StatelessWidget {
  final String label;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;

  const _GameChoice({
    required this.label,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
        decoration: BoxDecoration(
          color: selected ? accent : palette.surface,
          borderRadius: AppRadii.cardRadius,
          border: Border.all(
            color: selected ? accent : palette.surfaceLine,
          ),
          boxShadow: selected ? kSoftShadow : null,
        ),
        child: Column(
          children: [
            Icon(Icons.casino_rounded,
                color: selected ? Colors.white : accent, size: 24),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: selected ? Colors.white : palette.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown while the backend can't actually reach other devices, so a
/// walkthrough of this flow is never mistaken for working online play.
class _PreviewNotice extends StatelessWidget {
  const _PreviewNotice();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.playerAmber.withValues(alpha: 0.14),
        borderRadius: AppRadii.cardRadius,
        border:
            Border.all(color: AppColors.playerAmber.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          const Icon(Icons.construction_rounded,
              color: AppColors.playerAmber, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Preview only — this device is not connected to the internet '
              'lobby yet, so other phones cannot see your room.',
              style:
                  AppTextStyles.body.copyWith(fontSize: 13, color: palette.ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown behind the board while the match runs (the board opens on top of
/// this screen as soon as the host starts).
class _MatchStartedPanel extends StatelessWidget {
  /// The match is over: the room waits for the host's rematch or close.
  final bool finished;

  const _MatchStartedPanel({this.finished = false});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: palette.surfaceLine),
        boxShadow: kSoftShadow,
      ),
      child: Column(
        children: [
          Icon(
              finished
                  ? Icons.emoji_events_rounded
                  : Icons.hourglass_top_rounded,
              color: AppColors.primary,
              size: 32),
          const SizedBox(height: 10),
          Text(finished ? 'Match over' : 'Match in progress',
              style: AppTextStyles.title
                  .copyWith(fontSize: 18, color: palette.ink)),
          const SizedBox(height: 6),
          Text(
            finished
                ? 'Waiting for the host to call a rematch…'
                : 'Opening the board…',
            textAlign: TextAlign.center,
            style: AppTextStyles.body
                .copyWith(fontSize: 13, color: palette.inkSoft),
          ),
        ],
      ),
    );
  }
}

/// "Round 2": shown in the room after the host called a rematch (F5).
class _RoundBanner extends StatelessWidget {
  final Room room;
  final bool isHost;

  const _RoundBanner({required this.room, required this.isHost});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final winner = room.lastWinner;
    final last = winner == null ? '' : '$winner won round ${room.round - 1}. ';
    final next = isHost
        ? 'Change colours or bots, then start.'
        : 'Pick your colour while ${room.seats.first.name} gets ready.';
    return Container(
      key: const ValueKey('room-round-banner'),
      padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(
            color: AppColors.primary.withValues(alpha: 0.5), width: 1.5),
        boxShadow: kSoftShadow,
      ),
      child: Row(
        children: [
          const Icon(Icons.emoji_events_rounded,
              color: AppColors.primary, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Round ${room.round}',
                    style: AppTextStyles.title
                        .copyWith(fontSize: 16, color: palette.ink)),
                const SizedBox(height: 2),
                Text('$last$next',
                    style: AppTextStyles.body
                        .copyWith(fontSize: 13, color: palette.inkSoft)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WaitingForHost extends StatelessWidget {
  final String hostName;

  const _WaitingForHost({required this.hostName});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            color: palette.inkSoft,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            'Waiting for $hostName to start…',
            style: AppTextStyles.body
                .copyWith(fontSize: 14, color: palette.inkSoft),
          ),
        ),
      ],
    );
  }
}

class _RoomEnded extends StatelessWidget {
  final VoidCallback onBack;

  const _RoomEnded({required this.onBack});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.link_off_rounded, size: 44, color: palette.inkSoft),
            const SizedBox(height: 14),
            Text('This room has closed',
                style: AppTextStyles.title
                    .copyWith(fontSize: 18, color: palette.ink)),
            const SizedBox(height: 6),
            Text(
              'The host left, so the room is gone.',
              textAlign: TextAlign.center,
              style: AppTextStyles.body
                  .copyWith(fontSize: 13, color: palette.inkSoft),
            ),
            const SizedBox(height: 20),
            ElevatedButton(onPressed: onBack, child: const Text('Back')),
          ],
        ),
      ),
    );
  }
}

class _ErrorText extends StatelessWidget {
  final String message;

  const _ErrorText(this.message);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.error_outline_rounded,
            color: AppColors.playerRed, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: AppTextStyles.body.copyWith(
              fontSize: 13,
              color: AppColors.playerRed,
            ),
          ),
        ),
      ],
    );
  }
}

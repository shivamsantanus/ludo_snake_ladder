import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/ads_service.dart';
import '../../core/audio_service.dart';
import '../../core/game_event.dart';
import '../../core/game_session.dart';
import '../../core/game_storage.dart';
import '../../core/haptics_service.dart';
import '../../core/models/player.dart';
import '../../core/screen_awake.dart';
import '../../core/online/match_sync.dart';
import '../../core/online/online_match.dart';
import '../../cosmetics/backdrops.dart';
import '../../screens/home_screen.dart' show GameType;
import '../../screens/how_to_play_screen.dart';
import '../../theme/app_theme.dart' show SkinChrome;
import '../../widgets/banner_ad_slot.dart';
import '../../widgets/dice_widget.dart';
import '../../widgets/exit_game_dialog.dart';
import '../../widgets/game_dock.dart' show GameDock;
import '../../widgets/game_header.dart';
import '../../widgets/game_result_view.dart';
import '../../widgets/online_status_bar.dart';
import '../../widgets/turn_banner.dart';
import 'snake_ladder_board.dart';
import 'snake_ladder_board_view.dart';
import 'snake_ladder_game.dart';
import 'snake_ladder_match_engine.dart';

/// How long a human may leave the die untouched before it auto-rolls (the
/// anti-stall so a match never freezes on someone not tapping).
const Duration _humanAutoRollDelay = Duration(seconds: 5);

/// A bot's much shorter "thinking" pause before it rolls itself. S&L has no
/// token choice, so a fast auto-roll is all a bot seat needs.
const Duration _botRollDelay = Duration(milliseconds: 900);

class SnakeLadderScreen extends StatefulWidget {
  final List<Player> players;

  /// A restored in-progress game to resume; null starts a fresh match.
  final SnakeLadderGame? existingGame;

  /// Who may act on this device. Defaults to hotseat (every seat is local);
  /// online multiplayer plugs in a `NetworkSession` here later.
  final GameSession session;

  /// Set for an online match: every roll then goes through the room's action
  /// log (see `MatchSync`), the board comes from the room's shared seed, and
  /// [session] is replaced by the room's own.
  final OnlineMatch? online;

  const SnakeLadderScreen({
    super.key,
    required this.players,
    this.existingGame,
    this.session = const LocalSession(),
    this.online,
  });

  @override
  State<SnakeLadderScreen> createState() => _SnakeLadderScreenState();
}

class _SnakeLadderScreenState extends State<SnakeLadderScreen>
    with WidgetsBindingObserver {
  late final SnakeLadderGame game;
  late final StreamSubscription<GameEvent> _audioSub;
  final GameStorage _storage = GameStorage();

  // Fires the post-match interstitial once per finished match (the game notifies
  // many times after a win); re-armed when a rematch clears the winner.
  bool _matchEndAdShown = false;

  /// Online only: keeps this engine in lock-step with the room.
  MatchSync? _sync;

  GameSession get _session => widget.online?.session ?? widget.session;

  @override
  void initState() {
    super.initState();
    final online = widget.online;
    // Online, every device must draw the SAME random board: seed it from the
    // room rather than this device's own randomness.
    final seed = online?.room.matchSeed;
    game = widget.existingGame ??
        SnakeLadderGame(widget.players, rng: seed == null ? null : Random(seed));
    if (online != null) {
      _sync = online.connect(SnakeLadderMatchEngine(game));
      ScreenAwake.keepOn(true); // a timed-out screen would pause the room
    }
    _audioSub = game.events.listen(_onEvent);
    game.addListener(_onGameChanged);
    WidgetsBinding.instance.addObserver(this);
    // A match is starting — get a post-match interstitial ready.
    AdsService.instance.loadInterstitial();
    // Claim the single resume slot immediately, so starting a new game replaces
    // any older save even before the first roll.
    _persist();
    // Play full-screen: hide the status/navigation bars; they reappear when the
    // player swipes from an edge (immersive "sticky" mode).
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  /// Save at stable points so the match survives a background/kill; clear the
  /// slot once it's won. Mid-animation states (`isMoving`) are skipped so a
  /// resumed game never restarts from a half-finished move.
  void _persist() {
    // An online match lives in the room, not the local resume slot.
    if (_sync != null) return;
    if (game.winnerId != null) {
      _storage.clear();
    } else if (!game.isMoving) {
      _storage.save(game.toEnvelope());
    }
  }

  /// Game-state listener: persist, and fire the one-per-match interstitial the
  /// moment a winner is decided (it shows full-screen over the results view).
  void _onGameChanged() {
    _persist();
    if (game.winnerId != null) {
      if (!_matchEndAdShown) {
        _matchEndAdShown = true;
        AdsService.instance.maybeShowInterstitial();
      }
    } else {
      _matchEndAdShown = false; // rematch/reset re-arms it
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Backgrounding is the moment Android may later kill us — save now.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _persist();
      _sync?.setForeground(false); // online: let the host cover our turns
    } else if (state == AppLifecycleState.resumed) {
      _sync?.setForeground(true);
    }
  }

  void _onEvent(GameEvent event) {
    // A rejoining device replays the missed moves at once — stay quiet.
    if (_sync?.isCatchingUp ?? false) return;
    // Snake/ladder play as a "whoosh" that lasts the slide/climb: the game set
    // [tokenAnimDuration] to the span-proportional slide time just before
    // emitting, so the sound runs exactly as long as the token is moving.
    if (event == GameEvent.snakeBite || event == GameEvent.ladderClimb) {
      AudioService.instance.playSlide(event, game.tokenAnimDuration);
    } else {
      AudioService.instance.play(event);
    }
    HapticsService.instance.feedback(event);
  }

  /// Guard against a mis-tapped back destroying an in-progress match. A finished
  /// game (winner shown), or an online one that ended for this device (room
  /// closed, host left, this player removed), exits freely.
  /// Returns whether it's OK to leave.
  Future<bool> _confirmLeave() async {
    if (game.winnerId != null || (_sync?.endedHere ?? false)) return true;
    // A local match holds still while the player decides (no auto-roll or bot
    // roll behind the dialog). Online keeps running for the other seats.
    final hold = _sync == null;
    if (hold) setState(() => _onHold = true);
    try {
      return await confirmExitGame(
        context,
        accent: game.turnManager.currentPlayer.color,
        resumable: hold,
      );
    } finally {
      if (hold && mounted) setState(() => _onHold = false);
    }
  }

  /// True while the "Leave the game?" dialog (or How to play) has a local
  /// match on hold.
  bool _onHold = false;

  /// Opens How to play, holding a local match meanwhile (no auto-roll or bot
  /// roll behind it). Online keeps running for the other seats.
  Future<void> _openHelp() async {
    final hold = _sync == null && game.winnerId == null && !_onHold;
    if (hold) setState(() => _onHold = true);
    try {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) =>
            const HowToPlayScreen(gameType: GameType.snakeAndLadder),
      ));
    } finally {
      if (hold && mounted) setState(() => _onHold = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    game.removeListener(_onGameChanged);
    _audioSub.cancel();
    if (_sync != null) ScreenAwake.keepOn(false);
    _sync?.dispose();
    game.dispose();
    // Restore the normal system bars for the rest of the app.
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  Player _player(String id) => widget.players.firstWhere((p) => p.id == id);

  /// Online (F15): "Gus · Away · 1:45 · Ann left", or null when every seat
  /// is here.
  String? _seatsNote(MatchSync sync) {
    final notes = [
      for (final p in widget.players)
        if (game.hasLeft(p.id))
          '${p.name} left'
        else if (sync.awayLeft(p.id) case final left?)
          '${p.name} · ${awayLabel(left)}',
    ];
    return notes.isEmpty ? null : notes.join('  ·  ');
  }

  // The board skin may give this screen its own light/dark look, and the
  // backdrop (F17) its panels' look; build below both so `context`
  // (palette, theme) sees them.
  @override
  Widget build(BuildContext context) => SkinChrome(
        child: GameBackdrop(child: Builder(builder: _buildScreen)),
      );

  Widget _buildScreen(BuildContext context) {
    return PopScope(
      canPop: game.winnerId != null,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _confirmLeave()) {
          navigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        // The dice tray runs to the bottom edge and pads itself.
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              GameHeader(title: 'Snakes & Ladders', onHelp: _openHelp),
              Expanded(child: _buildBody()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    return ListenableBuilder(
      listenable: Listenable.merge([game, if (_sync case final s?) s]),
      builder: (context, _) {
        final sync = _sync;
        if (sync != null) {
          void back() => Navigator.of(context).pop();
          // F15: this player was away too long and is out, even if the
          // match then ended (2 players: the other one won).
          if (sync.removed) return RoomClosedView.removed(onBack: back);
          if (game.winnerId == null) {
            if (sync.roomClosed) return RoomClosedView(onBack: back);
            if (sync.hostLeft) return RoomClosedView.hostLeft(onBack: back);
          }
        }
        if (game.winnerId != null) {
          // Furthest along first; anyone who left (F15) last, the last to
          // leave first.
          final ranked = [
            ...[
              for (final p in widget.players)
                if (!game.hasLeft(p.id)) p
            ]..sort((a, b) =>
                game.positions[b.id]!.compareTo(game.positions[a.id]!)),
            for (final id in game.forfeited.reversed) _player(id),
          ];
          final winner = _player(game.winnerId!);
          return GameResultView(
            winnerName: winner.name,
            accent: winner.color,
            standings: [
              for (int i = 0; i < ranked.length; i++)
                ResultStanding(
                  rank: i + 1,
                  name: ranked[i].name,
                  color: ranked[i].color,
                  detail: game.hasLeft(ranked[i].id)
                      ? 'Left'
                      : game.positions[ranked[i].id] == boardSize
                          ? 'Finished'
                          : 'Square ${game.positions[ranked[i].id]}',
                  isWinner: ranked[i].id == game.winnerId,
                ),
            ],
            onRematch: _sync == null ? game.reset : null,
            onBackToMenu: () => Navigator.of(context).pop(),
          );
        }
        final player = game.turnManager.currentPlayer;
        final inHouse = (game.positions[player.id] ?? 0) == 0;
        return Column(
          children: [
            const BannerAdSlot(),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: TurnBanner(
                text: inHouse
                    ? "${player.name}: roll a 1 to start"
                    : "${player.name}'s turn",
                accent: player.color,
              ),
            ),
            if (sync != null) ...[
              OnlineStatusBar(text: sync.statusText, error: sync.error),
              // F15: no player cards here, so away countdowns and who has
              // left share one line.
              OnlineStatusBar(text: _seatsNote(sync)),
            ],
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Center(
                  child: SnakeLadderBoardView(
                    positions: game.positions,
                    // A seat that left (F15) has no piece on the board.
                    players: [
                      for (final p in widget.players)
                        if (!game.hasLeft(p.id)) p
                    ],
                    snakes: game.snakes,
                    ladders: game.ladders,
                    moveDuration: game.tokenAnimDuration,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            GameDock(
              child: DiceWidget(
                value: game.lastRoll,
                accent: player.color,
                onRoll: _sync != null
                    ? (_sync!.canRoll ? _sync!.requestRoll : null)
                    : (_session.isMyTurn(player.id) && !game.isMoving
                        ? game.rollAndMove
                        : null),
                rollSignal: _sync?.rollSignal,
                // A bot rolls itself after a short beat; a human keeps the
                // longer inactivity anti-stall timeout.
                autoRollAfter: _onHold
                    ? null
                    : player.isBot
                        ? _botRollDelay
                        : _humanAutoRollDelay,
                size: 54,
              ),
            ),
          ],
        );
      },
    );
  }
}

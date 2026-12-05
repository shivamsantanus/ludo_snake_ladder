import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/ads_service.dart';
import '../../core/audio_service.dart';
import '../../core/game_event.dart';
import '../../core/game_session.dart';
import '../../core/game_storage.dart';
import '../../core/haptics_service.dart';
import '../../core/models/player.dart';
import '../../core/online/match_sync.dart';
import '../../core/online/online_match.dart';
import '../../widgets/banner_ad_slot.dart';
import '../../widgets/dice_widget.dart';
import '../../widgets/exit_game_dialog.dart';
import '../../widgets/game_dock.dart';
import '../../widgets/game_result_view.dart';
import '../../widgets/online_status_bar.dart';
import 'ludo_board.dart';
import 'ludo_game.dart';
import 'ludo_match_engine.dart';
import 'ludo_models.dart';

/// How long a human may leave the die untouched before it auto-rolls (the
/// anti-stall so a match never freezes on someone not tapping).
const Duration _humanAutoRollDelay = Duration(seconds: 5);

/// A bot's much shorter "thinking" pause before it rolls itself.
const Duration _botRollDelay = Duration(milliseconds: 900);

/// Ludo board view: a classic cross-shaped board (see [LudoBoard]) with tokens
/// positioned from their model state. Tap a highlighted token to move it when
/// the roll leaves more than one choice; single-choice moves resolve
/// automatically in [LudoGame].
class LudoScreen extends StatefulWidget {
  final List<Player> players;

  /// A restored in-progress game to resume; null starts a fresh match.
  final LudoGame? existingGame;

  /// Who may act on this device. Defaults to hotseat (every seat is local);
  /// online multiplayer plugs in a `NetworkSession` here later.
  final GameSession session;

  /// Set for an online match: every move then goes through the room's action
  /// log (see `MatchSync`), and [session] is replaced by the room's own.
  final OnlineMatch? online;

  const LudoScreen({
    super.key,
    required this.players,
    this.existingGame,
    this.session = const LocalSession(),
    this.online,
  });

  @override
  State<LudoScreen> createState() => _LudoScreenState();
}

class _LudoScreenState extends State<LudoScreen> with WidgetsBindingObserver {
  late final LudoGame game;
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
    game = widget.existingGame ?? LudoGame(widget.players);
    final online = widget.online;
    if (online != null) {
      _sync = online.connect(
        LudoMatchEngine(game),
        humanAutoPick: game.autoMoveAfter,
        botAutoPick: game.botMoveDelay,
      );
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
  /// slot once it's won. Skips the mid-roll pause (`isResolving`) and the
  /// waiting-for-token-choice state (`movableTokens`) — a resumed game just
  /// rolls again from the last settled turn.
  void _persist() {
    // An online match lives in the room, not the local resume slot — resuming
    // it offline would fork a private copy of a shared game.
    if (_sync != null) return;
    if (game.winnerId != null) {
      _storage.clear();
    } else if (!game.isResolving && !game.isAnimating && game.movableTokens.isEmpty) {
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
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _persist();
    }
  }

  void _onEvent(GameEvent event) {
    // A rejoining device replays the missed moves at once — don't fire every
    // capture sound of the last ten minutes in one burst.
    if (_sync?.isCatchingUp ?? false) return;
    AudioService.instance.play(event);
    HapticsService.instance.feedback(event);
  }

  /// Guard against a mis-tapped back destroying an in-progress match. A finished
  /// game (winner shown), or an online one whose room closed, exits freely.
  /// Returns whether it's OK to leave.
  Future<bool> _confirmLeave() async {
    if (game.winnerId != null || (_sync?.roomClosed ?? false)) return true;
    // A local match holds still while the player decides: no auto-roll, no
    // auto-pick, no bot moves behind the dialog. Online keeps running — the
    // other seats are still playing and this device's timers are their
    // anti-stall.
    final hold = _sync == null;
    if (hold) _setOnHold(true);
    try {
      return await confirmExitGame(
        context,
        accent: game.currentColor.color,
        resumable: hold,
      );
    } finally {
      if (hold && mounted) _setOnHold(false);
    }
  }

  /// True while the "Leave the game?" dialog has a local match on hold.
  bool _onHold = false;

  void _setOnHold(bool value) {
    setState(() => _onHold = value);
    game.autoMovePaused = value;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    game.removeListener(_onGameChanged);
    _audioSub.cancel();
    _sync?.dispose();
    game.dispose();
    // Restore the normal system bars for the rest of the app.
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  /// What a die tap does right now, or null when this device may not roll.
  VoidCallback? get _rollHandler {
    final sync = _sync;
    if (sync != null) return sync.canRoll ? sync.requestRoll : null;
    return _session.isMyTurn(game.currentPlayer.id) && game.canRoll
        ? game.rollDice
        : null;
  }

  void _onTokenTap(LudoToken token) {
    final sync = _sync;
    if (sync != null) {
      sync.requestSelect(token.id);
    } else if (_session.isMyTurn(game.currentPlayer.id)) {
      game.selectToken(token);
    }
  }

  @override
  Widget build(BuildContext context) {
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
        appBar: AppBar(title: const Text('Ludo')),
        body: PaperBackground(
          child: ListenableBuilder(
            listenable: Listenable.merge([game, if (_sync case final s?) s]),
            builder: (context, _) {
              final sync = _sync;
              if (sync != null && sync.roomClosed && game.winnerId == null) {
                return RoomClosedView(
                    onBack: () => Navigator.of(context).pop());
              }
              if (game.winnerId != null) {
                final ranked = [...widget.players]..sort((a, b) =>
                    game.tokensHome(b.id).compareTo(game.tokensHome(a.id)));
                final winner =
                    widget.players.firstWhere((p) => p.id == game.winnerId);
                return GameResultView(
                  winnerName: winner.name,
                  accent: game.playerColors[game.winnerId]!.color,
                  standings: [
                    for (int i = 0; i < ranked.length; i++)
                      ResultStanding(
                        rank: i + 1,
                        name: ranked[i].name,
                        color: game.playerColors[ranked[i].id]!.color,
                        detail: '${game.tokensHome(ranked[i].id)} / 4 home',
                        isWinner: ranked[i].id == game.winnerId,
                      ),
                  ],
                  onRematch: _sync == null ? game.reset : null,
                  onBackToMenu: () => Navigator.of(context).pop(),
                );
              }

              return Column(
                children: [
                  const BannerAdSlot(),
                  if (sync != null)
                    OnlineStatusBar(text: sync.statusText, error: sync.error),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Center(
                        child: LudoBoard(
                          game: game,
                          onTokenTap: _onTokenTap,
                          activeColor: game.currentColor,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  GameDock(
                    child: DiceWidget(
                      value: game.lastRoll,
                      accent: game.currentColor.color,
                      onRoll: _rollHandler,
                      rollSignal: _sync?.rollSignal,
                      // A bot rolls itself after a short "thinking" beat; a
                      // human keeps the longer inactivity anti-stall timeout.
                      autoRollAfter: _onHold
                          ? null
                          : game.currentPlayer.isBot
                              ? _botRollDelay
                              : _humanAutoRollDelay,
                      size: 54,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

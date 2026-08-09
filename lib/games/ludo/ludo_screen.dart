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
import '../../widgets/banner_ad_slot.dart';
import '../../widgets/dice_widget.dart';
import '../../widgets/exit_game_dialog.dart';
import '../../widgets/game_dock.dart';
import '../../widgets/game_result_view.dart';
import 'ludo_board.dart';
import 'ludo_game.dart';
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

  const LudoScreen({
    super.key,
    required this.players,
    this.existingGame,
    this.session = const LocalSession(),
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

  @override
  void initState() {
    super.initState();
    game = widget.existingGame ?? LudoGame(widget.players);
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
    AudioService.instance.play(event);
    HapticsService.instance.feedback(event);
  }

  /// Guard against a mis-tapped back destroying an in-progress match. A finished
  /// game (winner shown) exits freely. Returns whether it's OK to leave.
  Future<bool> _confirmLeave() async {
    if (game.winnerId != null) return true;
    return confirmExitGame(context, accent: game.currentColor.color);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    game.removeListener(_onGameChanged);
    _audioSub.cancel();
    game.dispose();
    // Restore the normal system bars for the rest of the app.
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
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
            listenable: game,
            builder: (context, _) {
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
                  onRematch: game.reset,
                  onBackToMenu: () => Navigator.of(context).pop(),
                );
              }

              return Column(
                children: [
                  const BannerAdSlot(),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Center(
                        child: LudoBoard(
                          game: game,
                          onTokenTap: widget.session.isMyTurn(game.currentPlayer.id)
                              ? game.selectToken
                              : (_) {},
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
                      onRoll: widget.session.isMyTurn(game.currentPlayer.id) &&
                              game.movableTokens.isEmpty &&
                              !game.isResolving &&
                              !game.isAnimating
                          ? game.rollDice
                          : null,
                      // A bot rolls itself after a short "thinking" beat; a
                      // human keeps the longer inactivity anti-stall timeout.
                      autoRollAfter: game.currentPlayer.isBot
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

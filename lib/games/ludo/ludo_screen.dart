import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/ads_service.dart';
import '../../core/audio_service.dart';
import '../../core/game_event.dart';
import '../../core/game_session.dart';
import '../../core/game_storage.dart';
import '../../core/haptics_service.dart';
import '../../core/music_service.dart';
import '../../core/models/player.dart';
import '../../core/screen_awake.dart';
import '../../core/online/match_sync.dart';
import '../../core/emotes.dart';
import '../../core/online/emote_feed.dart';
import '../../core/online/online_match.dart';
import '../../cosmetics/backdrops.dart';
import '../../cosmetics/dice_styles.dart';
import '../../core/rewarded_ads.dart';
import '../../economy/match_coins.dart';
import '../../economy/rewarded_offers.dart';
import '../../economy/wallet_controller.dart';
import '../../screens/home_screen.dart' show GameType;
import '../../screens/how_to_play_screen.dart';
import '../../theme/app_theme.dart' show SkinChrome;
import '../../theme/board_skin.dart';
import '../../widgets/banner_ad_slot.dart';
import '../../widgets/dice_widget.dart';
import '../../widgets/emotes.dart';
import '../../widgets/exit_game_dialog.dart';
import '../../widgets/flanked_board.dart';
import '../../widgets/game_header.dart';
import '../../widgets/game_result_view.dart';
import '../../widgets/online_result.dart';
import '../../widgets/online_status_bar.dart';
import '../../widgets/pause_card.dart';
import 'ludo_board.dart';
import 'ludo_game.dart';
import 'ludo_match_engine.dart';
import 'ludo_models.dart';
import 'ludo_player_card.dart';
import 'ludo_view.dart';

/// How long a human may leave the die untouched before it auto-rolls (the
/// anti-stall so a match never freezes on someone not tapping). Matches
/// [LudoGame.autoMoveAfter], so the card-edge timer runs at one pace.
const Duration _humanAutoRollDelay = Duration(seconds: 10);

/// A bot's much shorter "thinking" pause before it rolls itself.
const Duration _botRollDelay = Duration(milliseconds: 900);

/// Ludo board view: a classic cross-shaped board (see [LudoBoard]) with tokens
/// positioned from their model state. Tap a highlighted token to move it when
/// the roll leaves more than one choice; single-choice moves resolve
/// automatically in [LudoGame].
///
/// Layout (F12): four corner player cards ([LudoPlayerCard]), two above and
/// two below the board, each beside its own yard. Which yard is where, and
/// what colour each is, is this device's [LudoView] (F18): the board is
/// turned so its own player sits bottom-left, and every player is painted in
/// the colour they picked. Two players sit on opposite corners (you
/// bottom-left, the other top-right). The card of the player
/// whose turn it is widens and holds the one shared die, which moves between
/// cards with a [GlobalKey] so its roll and auto-roll state survive the move.
/// On a turn change it pops across (F14): a copy shrinks out of the old card,
/// then the die pops into the new one. Its idle timer runs round that card's
/// edge.
///
/// F17: the equipped backdrop runs behind the whole screen, under a slim
/// header (back · Ludo · pause · How to play · settings gear). On a tall phone the
/// cards grow (68 → 96) into the room the width-bound board leaves, showing
/// token slots and captures; the cards and board together are centred in
/// what is left under the ad (F18).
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

class _LudoScreenState extends State<LudoScreen>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  late final LudoGame game;

  /// How this device shows the seats: colours and the board's turn (F18).
  late final LudoView _view;

  /// The one die. It reparents into whichever card is active, keeping its
  /// state (roll animation, auto-roll countdown, online roll signal).
  final GlobalKey _diceKey = GlobalKey(debugLabel: 'ludo-dice');

  /// Time left on the die's auto-roll (written by the die), null when idle.
  final ValueNotifier<double?> _rollCountdown = ValueNotifier(null);

  /// Runs down (1 → 0) over a human's "pick a token" wait. Visual only: the
  /// pick itself is timed by [LudoGame] (or `MatchSync` online) on the same
  /// duration.
  late final AnimationController _pickTimer;
  bool _pickRunning = false;

  /// The die's handoff on a turn change (F14 "Pop"): over the first
  /// [_popOutShare] a blank copy shrinks out of [_handoffFrom]'s card, then
  /// the real die pops into the new card with a small overshoot. Rests at 1.
  late final AnimationController _handoff;
  LudoColor? _handoffFrom;
  late LudoColor _lastColor;
  static const double _popOutShare = 0.3; // 130 ms of 430 ms

  /// The system's "remove animations" setting; the die then just moves.
  bool _reduceMotion = false;

  /// What the active card's edge shows: the roll countdown or the pick one.
  final ValueNotifier<double?> _turnTimer = ValueNotifier(null);

  /// The face the die last settled on for the current roll; 0 until it lands.
  /// Keeps the "Again!" tag from showing before the die does.
  int _shownRoll = 0;
  late final StreamSubscription<GameEvent> _audioSub;
  final GameStorage _storage = GameStorage();

  // The post-match interstitial: armed once per finished match (the game
  // notifies many times after a win), shown when the player leaves the
  // results (rematch or back), and skipped when they took the "Get 2×"
  // video (F7, user: no ad stacking). Re-armed when a rematch clears the
  // winner.
  bool _matchEndAdArmed = false;
  bool _matchEndAdPending = false;

  /// The match's coins were paid twice by a rewarded video (F7).
  bool _coinsDoubled = false;

  /// Coins this match paid (F11): set once when the winner is decided, null
  /// again on a rematch. Null also when it paid nothing.
  int? _coinsEarned;
  bool _matchPaid = false;

  /// Online only: keeps this engine in lock-step with the room.
  MatchSync? _sync;

  GameSession get _session => widget.online?.session ?? widget.session;

  @override
  void initState() {
    super.initState();
    game = widget.existingGame ?? LudoGame(widget.players);
    _shownRoll = game.lastRoll; // a restored roll is already on the die
    final online = widget.online;
    // Online: this device's own seat. One shared phone: the first human, and
    // the board stays put all game (user's pick, F18).
    _view = LudoView.forMatch(
      game.players,
      game.playerColors,
      me: online?.session.localPlayerId ?? widget.session.localPlayerId,
    );
    if (online != null) {
      _sync = online.connect(
        LudoMatchEngine(game),
        humanAutoPick: game.autoMoveAfter,
        botAutoPick: game.botMoveDelay,
      );
      ScreenAwake.keepOn(true); // a timed-out screen would pause the room
      _sync!.addListener(_watchRematch);
      _emotes = online.emotes();
    }
    _lastColor = game.currentColor;
    _handoff = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 430))
      ..value = 1;
    _pickTimer = AnimationController(vsync: this, duration: game.autoMoveAfter)
      ..addListener(_updateTurnTimer);
    _rollCountdown.addListener(_updateTurnTimer);
    _sync?.addListener(_syncPickTimer);
    _audioSub = game.events.listen(_onEvent);
    MusicService.instance.enterGame();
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
    } else if (!game.isResolving &&
        !game.isAnimating &&
        game.movableTokens.isEmpty) {
      _storage.save(game.toEnvelope());
    }
  }

  /// Game-state listener: persist, pay the match, and arm the one-per-match
  /// interstitial when a winner is decided (it shows as the results close).
  void _onGameChanged() {
    if (game.lastRoll == 0) _shownRoll = 0; // a new roll is coming
    _watchHandoff();
    _syncPickTimer();
    _persist();
    if (game.winnerId != null) {
      _closePause();
      _payMatch();
      if (!_matchEndAdArmed) {
        _matchEndAdArmed = true;
        _matchEndAdPending = true;
      }
    } else {
      _showMatchEndAd(); // leaving the results for a rematch
      _matchEndAdArmed = false; // rematch/reset re-arms it
      _matchPaid = false;
      _coinsEarned = null;
      _coinsDoubled = false;
    }
  }

  /// Shows the finished match's interstitial, once, unless this device took
  /// the "Get 2×" video for it.
  void _showMatchEndAd() {
    if (!_matchEndAdPending) return;
    _matchEndAdPending = false;
    if (!_coinsDoubled) AdsService.instance.maybeShowInterstitial();
  }

  /// "Get 2×" on the results view (F7): plays a rewarded video and, only
  /// from its reward callback, pays the match's coins again.
  Future<void> _doubleCoins() async {
    final wallet = WalletScope.read(context);
    final coins = _coinsEarned;
    if (wallet == null || coins == null || _coinsDoubled) return;
    final result =
        await watchForCoins(wallet, coins: coins, reason: 'match doubled');
    if (!mounted) return;
    if (result == RewardedResult.rewarded) {
      setState(() => _coinsDoubled = true);
    } else if (result == RewardedResult.unavailable) {
      showRewardedUnavailable(context);
    }
  }

  /// Pays this device's coins for the match, once (F11). A finish replayed
  /// while catching up on rejoin pays nothing: it ended before this device
  /// came back.
  void _payMatch() {
    if (_matchPaid) return;
    _matchPaid = true;
    if (_sync?.isCatchingUp ?? false) return;
    final local = _session.localPlayerId;
    _coinsEarned = payMatch(
      WalletScope.read(context),
      players: game.players,
      winnerId: game.winnerId!,
      localPlayerId: local,
      localPlayerLeft: local != null && game.hasLeft(local),
    )?.total;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  /// Starts the die's pop across when the turn has moved to another colour.
  /// A rejoining device's catch-up and "reduce motion" just move it.
  void _watchHandoff() {
    final now = game.currentColor;
    if (now == _lastColor) return;
    final from = _lastColor;
    _lastColor = now;
    final still = (_sync?.isCatchingUp ?? false) || _reduceMotion;
    if (still) {
      _handoff.value = 1;
      return;
    }
    _handoffFrom = from;
    _handoff.forward(from: 0);
  }

  /// The die's scale in the new card during a handoff.
  double get _popIn {
    final v = _handoff.value;
    if (v >= 1) return 1;
    if (v < _popOutShare) return 0;
    return Curves.easeOutBack
        .transform((v - _popOutShare) / (1 - _popOutShare));
  }

  /// The blank die ([size] across) shrinking out of [color]'s card, or null
  /// when that card isn't the one the die just left.
  Widget? _ghostDie(LudoColor color, double size) {
    final v = _handoff.value;
    if (color != _handoffFrom || v >= _popOutShare) return null;
    return Transform.scale(
      scale: 1 - Curves.easeIn.transform(v / _popOutShare),
      child: CustomPaint(
        size: Size.square(size),
        painter: DicePainter(
          style: context.diceSkin.style,
          color: context.boardSkin.tonePlayer(_view.colorOf(color)),
          face: 0,
        ),
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _persist();
      _sync?.setForeground(false); // online: let the host cover our turns
      _pause(); // local: nobody's turn is played while they're away (F20)
    } else if (state == AppLifecycleState.resumed) {
      _sync?.setForeground(true);
    }
  }

  void _onEvent(GameEvent event) {
    // A rejoining device replays the missed moves at once — don't fire every
    // capture sound of the last ten minutes in one burst.
    if (_sync?.isCatchingUp ?? false) return;
    AudioService.instance.play(event);
    // Routine beats (roll, hops, …) buzz only for a turn played here: a
    // bot's or a remote player's walk would keep the phone humming.
    if (event.turningPoint || _playedHere) {
      HapticsService.instance.feedback(event);
    }
  }

  /// Whether the turn in progress is a human's on this device.
  bool get _playedHere =>
      !game.currentPlayer.isBot && _session.isMyTurn(game.currentPlayer.id);

  /// Guard against a mis-tapped back destroying an in-progress match. A finished
  /// game (winner shown), or an online one that ended for this device (room
  /// closed, host left, this player removed), exits freely.
  /// Returns whether it's OK to leave.
  Future<bool> _confirmLeave() async {
    if (game.winnerId != null || (_sync?.endedHere ?? false)) return true;
    // A local match holds still while the player decides: no auto-roll, no
    // auto-pick, no bot moves behind the dialog. Online keeps running — the
    // other seats are still playing and this device's timers are their
    // anti-stall.
    final hold = _sync == null;
    if (hold) _setOnHold(true);
    try {
      return await confirmExitGame(
        context,
        accent: _view.colorOf(game.currentColor),
        resumable: hold,
      );
    } finally {
      if (hold && mounted) _setOnHold(false);
    }
  }

  /// True while the pause card, the "Leave the game?" dialog or How to play
  /// has a local match on hold.
  bool _onHold = false;

  /// Opens How to play. A local match holds still meanwhile, as it does
  /// behind "Leave the game?" (reading the rules takes longer than the 10 s
  /// auto-roll); online keeps running for the other seats.
  Future<void> _openHelp() async {
    final hold = _sync == null && game.winnerId == null && !_onHold;
    if (hold) _setOnHold(true);
    try {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => const HowToPlayScreen(gameType: GameType.ludo),
      ));
    } finally {
      if (hold && mounted) _setOnHold(false);
    }
  }

  /// The pause card while it is open (F20).
  Route<bool>? _pauseRoute;

  /// Pauses a local match behind the pause card. A move already under way
  /// finishes (the token completes its walk), then everything waits: no
  /// auto-roll, no auto-pick, no bot. Timers restart from full on Resume. The
  /// music keeps playing (user's pick).
  Future<void> _pause() async {
    if (_sync != null || game.winnerId != null || _onHold) return;
    final navigator = Navigator.of(context);
    final route = _pauseRoute = pauseRoute(
      context,
      game: game,
      turn: () => (
        name: game.currentPlayer.name,
        color: _view.colorOf(game.currentColor),
      ),
      // The match is already on hold, so How to play leaves the hold alone
      // and comes back to this card.
      onHelp: _openHelp,
    );
    _setOnHold(true);
    final quit = await navigator.push(route) ?? false;
    _pauseRoute = null;
    if (!mounted) return;
    if (quit) {
      navigator.pop(); // still on hold; the match stays in the resume slot
    } else {
      _setOnHold(false);
    }
  }

  /// The move under way when the match was paused ended it: take the card
  /// away so the results (and the ad after them) aren't behind it.
  void _closePause() {
    final route = _pauseRoute;
    _pauseRoute = null;
    if (route != null && route.isActive) route.navigator?.removeRoute(route);
  }

  void _setOnHold(bool value) {
    setState(() => _onHold = value);
    game.autoMovePaused = value;
    _syncPickTimer();
  }

  /// Run the pick countdown exactly while THIS device's human is choosing a
  /// token (bots choose in a beat; another device's player shows no timer).
  /// A fresh wait (or the end of the hold) restarts it from full, as the
  /// engine's own auto-pick timer does.
  void _syncPickTimer() {
    final run = !_onHold &&
        game.winnerId == null &&
        !(_sync?.endedHere ?? false) &&
        game.awaitingTokenChoice &&
        game.movableTokens.length > 1 &&
        !game.currentPlayer.isBot &&
        _session.isMyTurn(game.currentPlayer.id);
    if (run && !_pickRunning) {
      _pickRunning = true;
      _pickTimer.duration = game.autoMoveAfter;
      _pickTimer.reverse(from: 1);
    } else if (!run && _pickRunning) {
      _pickRunning = false;
      _pickTimer.stop();
      _updateTurnTimer();
    }
  }

  void _updateTurnTimer() {
    _turnTimer.value =
        _rollCountdown.value ?? (_pickRunning ? _pickTimer.value : null);
  }

  void _onDieSettled(int face) {
    if (!mounted) return;
    setState(() => _shownRoll = face);
    // The die's gold burst on a 6: its sound lands with the burst, which
    // the engine's own (longer) roll wait would miss.
    if (face == 6 && game.lastRoll == 6) _onEvent(GameEvent.bonusRoll);
  }

  /// Online: quick emotes (F5).
  EmoteFeed? _emotes;

  /// The header's emote button: online, while this player is in the match.
  ValueChanged<Emote>? get _onEmote {
    final emotes = _emotes;
    if (emotes == null || !_inPlay || (_sync?.removed ?? true)) return null;
    return emotes.send;
  }

  /// [card] with the emote its player just sent hanging off it, online.
  Widget _emoteOn(String playerId, Alignment corner, Color color, Widget card) {
    final emotes = _emotes;
    if (emotes == null) return card;
    return EmoteAnchor(
      shown: emotes.shownFor(playerId),
      corner: corner,
      color: color,
      child: card,
    );
  }

  /// Online: the host's rematch call (F5).
  final RematchCaller _rematch = RematchCaller();
  bool _wentBackForRematch = false;

  /// The host called a rematch: back to the room for the next round. The
  /// room screen underneath stays open on [OnlineMatch.rematchResult].
  void _watchRematch() {
    final sync = _sync;
    if (sync == null || !sync.rematched || _wentBackForRematch) return;
    _wentBackForRematch = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop(OnlineMatch.rematchResult);
    });
  }

  @override
  void dispose() {
    _showMatchEndAd(); // leaving the results for home
    WidgetsBinding.instance.removeObserver(this);
    game.removeListener(_onGameChanged);
    _sync?.removeListener(_syncPickTimer);
    _pickTimer.dispose();
    _handoff.dispose();
    _rollCountdown.dispose();
    _turnTimer.dispose();
    _audioSub.cancel();
    MusicService.instance.leaveGame();
    if (_sync != null) ScreenAwake.keepOn(false);
    _emotes?.dispose();
    _sync?.removeListener(_watchRematch);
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
    // A bot picks its own token (F4).
    if (game.currentPlayer.isBot) return;
    final sync = _sync;
    if (sync != null) {
      sync.requestSelect(token.id);
    } else if (_session.isMyTurn(game.currentPlayer.id)) {
      game.selectToken(token);
    }
  }

  // The board skin may give this screen its own light/dark look, and the
  // backdrop its panels' look; build below both so `context` (palette,
  // theme) sees them.
  @override
  Widget build(BuildContext context) => SkinChrome(
        child: GameBackdrop(deep: true, child: Builder(builder: _buildScreen)),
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
        body: SafeArea(
          child: Column(
            children: [
              // Rebuilt with the game: no pause button on the results.
              ListenableBuilder(
                listenable: Listenable.merge([
                  game,
                  if (_sync case final s?) s,
                  if (_emotes case final e?) e,
                ]),
                builder: (context, _) => GameHeader(
                  title: 'Ludo',
                  onHelp: _openHelp,
                  onPause:
                      _sync == null && game.winnerId == null ? _pause : null,
                  onEmote: _onEmote,
                  emoteReady: _emotes?.canSend ?? false,
                  // Landscape (F6): the ad moves up into the header strip,
                  // while the board is in play.
                  middle: useFlankedLayout(context) && _inPlay
                      ? const BannerAdSlot.strip()
                      : null,
                ),
              ),
              Expanded(child: _buildBody()),
            ],
          ),
        ),
      ),
    );
  }

  /// The board is showing: not the results, nor a closed / left room.
  bool get _inPlay {
    if (game.winnerId != null) return false;
    final sync = _sync;
    return sync == null || !(sync.removed || sync.roomClosed || sync.hostLeft);
  }

  Widget _buildBody() {
    return ListenableBuilder(
      listenable: Listenable.merge([
        game,
        if (_sync case final s?) s,
        if (_emotes case final e?) e,
      ]),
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
          // Finish order, then the rest by tokens home and steps (F16).
          final ranked = game.ranking;
          final winner =
              widget.players.firstWhere((p) => p.id == game.winnerId);
          final online =
              sync == null ? null : OnlineResult.of(widget.online!, sync);
          return GameResultView(
            winnerName: winner.name,
            accent: _view.colorOf(game.playerColors[game.winnerId]!),
            standings: [
              for (int i = 0; i < ranked.length; i++)
                ResultStanding(
                  rank: i + 1,
                  name: ranked[i].name,
                  color: _view.colorOf(game.playerColors[ranked[i].id]!),
                  detail: game.hasLeft(ranked[i].id)
                      ? 'Left'
                      : game.placeOf(ranked[i].id) != null
                          ? 'Finished'
                          : '${game.tokensHome(ranked[i].id)} / 4 home',
                  isWinner: ranked[i].id == game.winnerId,
                ),
            ],
            onRematch: online == null
                ? game.reset
                : online.isHost && online.canRematch
                    ? () => _rematch.call(context, widget.online!,
                        winner: winner.name)
                    : null,
            rematchNote: online?.rematchNote,
            waitingText: online?.waitingText,
            waitingSpinner: online?.waitingSpinner ?? true,
            backLabel: online?.backLabel ?? 'Back to menu',
            backIcon: online?.backIcon ?? Icons.home_rounded,
            onBackToMenu: () => Navigator.of(context).pop(),
            coinsEarned: _coinsEarned,
            coinsDoubled: _coinsDoubled,
            onDoubleCoins: _doubleCoins,
          );
        }

        return _buildPlay(sync);
      },
    );
  }

  /// The active card's status line, or null to show the home dots instead.
  /// Only steady prompts: no "Rolling…" / "Rolled N" while the die rolls and
  /// the token moves (user, 2026-12-11 on the phone: the line flipped too
  /// fast to read). The die itself shows the roll; a 6 still gets its burst
  /// and "Again!" tag.
  String? _status({required bool mine}) {
    if (game.currentPlayer.isBot) return 'Thinking…';
    if (game.canRoll) return mine ? 'Your roll' : 'Their roll';
    if (game.isResolving) return 'No move';
    if (game.awaitingTokenChoice) return mine ? 'Pick a token' : 'Picking…';
    return null;
  }

  Widget _buildPlay(MatchSync? sync) {
    final current = game.currentPlayer;
    final mine = _session.isMyTurn(current.id);

    // [color] is a seat throughout; `_view` says how it looks and where.
    Player? seated(LudoColor color) => [
          for (final p in widget.players)
            if (game.playerColors[p.id] == color) p,
        ].firstOrNull;

    Widget card(LudoColor color, double height, Widget die) {
      final player = seated(color);
      // An empty seat (2–3 players) keeps its space so the board stays put.
      if (player == null) return SizedBox(height: height);
      final active = color == game.currentColor;
      // Only this device's human gets a running edge timer.
      final timed = active && !player.isBot && mine;
      return _emoteOn(
        player.id,
        _view.cornerOf(color),
        _view.colorOf(color),
        LudoPlayerCard(
          key: ValueKey('ludo-card-${color.name}'),
          name: player.name,
          isBot: player.isBot,
          color: _view.colorOf(color),
          active: active,
          dieOnRight: _view.cornerOf(color).x < 0,
          tokensHome: game.tokensHome(player.id),
          tokensInPlay: game.tokensInPlay(player.id),
          captures: game.captures[player.id] ?? 0,
          height: height,
          place: game.placeOf(player.id),
          hasLeft: game.hasLeft(player.id),
          away: switch (sync?.awayLeft(player.id)) {
            final left? => awayLabel(left),
            null => null,
          },
          status: active ? _status(mine: mine) : null,
          showAgain: active && _shownRoll == 6 && game.lastRoll == 6,
          die: active
              ? Transform.scale(
                  key: const ValueKey('ludo-die-pop'),
                  scale: _popIn,
                  child: die,
                )
              : _ghostDie(color, LudoPlayerCard.dieSizeFor(height)),
          timer: timed ? _turnTimer : null,
          timerTotal: game.awaitingTokenChoice
              ? game.autoMoveAfter
              : _humanAutoRollDelay,
        ),
      );
    }

    // The active card takes the larger share (3:2). A card alone in its row
    // (2 players: one in each corner) keeps that share all game, so it
    // doesn't resize when the turn moves.
    int flex(LudoColor color, LudoColor other) {
      if (seated(color) == null) return 2;
      return color == game.currentColor || seated(other) == null ? 3 : 2;
    }

    DiceWidget makeDie(double cardH) => DiceWidget(
          key: _diceKey,
          value: game.lastRoll,
          accent: _view.colorOf(game.currentColor),
          onRoll: _rollHandler,
          // Nobody rolls for a bot (F4): its die rolls itself.
          tapEnabled: !current.isBot,
          rollSignal: sync?.rollSignal,
          // A bot rolls itself after a short "thinking" beat; a human
          // keeps the longer inactivity anti-stall timeout.
          autoRollHeld: () => _onHold,
          autoRollAfter: _onHold
              ? null
              : current.isBot
                  ? _botRollDelay
                  : _humanAutoRollDelay,
          size: LudoPlayerCard.dieSizeFor(cardH),
          rollStyle: DiceRollStyle.toss,
          showTimerRing: false,
          showHint: false,
          countdown: _rollCountdown,
          celebrateSix: true,
          onSettled: _onDieSettled,
        );
    final board = LudoBoard(
      game: game,
      onTokenTap: _onTokenTap,
      activeColor: game.currentColor,
      view: _view,
    );

    // Landscape (F6): board in the middle, two small cards a side; the ad
    // is in the header strip.
    if (useFlankedLayout(context)) {
      const cardH = FlankedBoard.cardHeight;
      final die = makeDie(cardH);
      return Column(
        children: [
          if (sync != null)
            OnlineStatusBar(text: sync.statusText, error: sync.error),
          Expanded(
            // Rebuilt through the die's handoff (pop out, pop in).
            child: AnimatedBuilder(
              animation: _handoff,
              builder: (context, _) => FlankedBoard(
                board: board,
                cardAt: (corner) => card(_view.seatAt(corner), cardH, die),
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        const BannerAdSlot(),
        if (sync != null)
          OnlineStatusBar(text: sync.statusText, error: sync.error),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              const gap = 10.0;
              const top = 6.0;
              const bottom = 6.0;
              final width = math.max(0.0, box.maxWidth - 24);
              // The board is square and as wide as the page. On a tall phone
              // that leaves room above and below: the cards grow into it
              // (F17), and anything past their largest is split above and
              // below (F18).
              final slack = math.max(
                  0.0,
                  box.maxHeight -
                      (width +
                          2 * LudoPlayerCard.minHeight +
                          2 * gap +
                          top +
                          bottom));
              final cardH = (LudoPlayerCard.minHeight + slack / 2)
                  .clamp(LudoPlayerCard.minHeight, LudoPlayerCard.maxHeight)
                  .toDouble();
              // A short screen shrinks the board instead.
              final side = math.max(
                0.0,
                math.min(
                    width, box.maxHeight - 2 * cardH - 2 * gap - top - bottom),
              );
              // Card rows match the board on a phone, but never get so
              // narrow that a card can't fit its avatar, name and die.
              final rows = math.min(width, math.max(side, 340.0));
              final die = makeDie(cardH);
              Widget cardRow(LudoColor left, LudoColor right) =>
                  // Rebuilt through the die's handoff (pop out, pop in).
                  AnimatedBuilder(
                    animation: _handoff,
                    builder: (context, _) => PlayerCardRow(
                      left: card(left, cardH, die),
                      right: card(right, cardH, die),
                      leftFlex: flex(left, right),
                      rightFlex: flex(right, left),
                    ),
                  );
              // Cards + board, centred in the height under the ad (F18).
              return Center(
                child: Padding(
                  padding: const EdgeInsets.only(top: top, bottom: bottom),
                  child: SizedBox(
                    width: rows,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        cardRow(_view.seatAt(Alignment.topLeft),
                            _view.seatAt(Alignment.topRight)),
                        const SizedBox(height: gap),
                        SizedBox.square(
                          dimension: math.min(side, rows),
                          child: board,
                        ),
                        const SizedBox(height: gap),
                        cardRow(_view.seatAt(Alignment.bottomLeft),
                            _view.seatAt(Alignment.bottomRight)),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

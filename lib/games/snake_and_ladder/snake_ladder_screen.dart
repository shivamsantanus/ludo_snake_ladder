import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/ads_service.dart';
import '../../core/audio_service.dart';
import '../../core/game_event.dart';
import '../../core/game_session.dart';
import '../../core/rewarded_ads.dart';
import '../../economy/match_coins.dart';
import '../../economy/rewarded_offers.dart';
import '../../economy/wallet_controller.dart';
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
import '../ludo/ludo_player_card.dart';
import 'snake_ladder_board.dart';
import 'snake_ladder_board_view.dart';
import 'snake_ladder_game.dart';
import 'snake_ladder_match_engine.dart';

/// How long a human may leave the die untouched before it auto-rolls (the
/// anti-stall so a match never freezes on someone not tapping). It runs
/// round the edge of the player's card.
const Duration _humanAutoRollDelay = Duration(seconds: 5);

/// A bot's much shorter "thinking" pause before it rolls itself. S&L has no
/// token choice, so a fast auto-roll is all a bot seat needs.
const Duration _botRollDelay = Duration(milliseconds: 900);

/// The roll that earns another roll here (Ludo's is a 6): it gets the die's
/// gold burst and the card's "Again!" tag.
const int _extraRollFace = 1;

/// Snakes & Ladders, laid out as the Ludo screen (F19): player cards
/// ([LudoPlayerCard]) in the corners, a row above the board and a row below.
/// This device's own player sits bottom-left and the others follow clockwise
/// in turn order (two players sit on opposite corners). The card of the
/// player whose turn it is widens and holds the one die, which pops across
/// on a turn change, tosses when rolled, and bursts gold on a 1 (roll
/// again). That card's edge is the auto-roll timer. A card shows the
/// player's square and, when there is room, how far up the board they are.
/// A player who reaches 100 takes a place (medal + "1st place" on their
/// card) and the rest play on; the results come when one is left.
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
    with WidgetsBindingObserver, TickerProviderStateMixin {
  late final SnakeLadderGame game;

  /// The players in card order: this device's own first (bottom-left), then
  /// clockwise in turn order.
  late final List<Player> _seats;

  /// The one die. It reparents into whichever card is active, keeping its
  /// state (roll animation, auto-roll countdown, online roll signal).
  final GlobalKey _diceKey = GlobalKey(debugLabel: 'snl-dice');

  /// Time left on the die's auto-roll (written by the die), null when idle.
  /// The active card's edge shows it.
  final ValueNotifier<double?> _rollCountdown = ValueNotifier(null);

  /// The die's handoff on a turn change (as Ludo's, F14 "Pop"): over the
  /// first [_popOutShare] a blank copy shrinks out of [_handoffFrom]'s card,
  /// then the real die pops into the new card. Rests at 1.
  late final AnimationController _handoff;
  String? _handoffFrom;
  late String _lastTurn;
  static const double _popOutShare = 0.3; // 130 ms of 430 ms

  /// The system's "remove animations" setting; the die then just moves.
  bool _reduceMotion = false;

  /// The face the die last settled on for the current roll; 0 until it lands.
  /// Keeps the "Again!" tag from showing before the die does.
  int _shownRoll = 0;
  bool _wasMoving = false;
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
    final online = widget.online;
    // Online, every device must draw the SAME random board: seed it from the
    // room rather than this device's own randomness.
    final seed = online?.room.matchSeed;
    game = widget.existingGame ??
        SnakeLadderGame(widget.players,
            rng: seed == null ? null : math.Random(seed));
    _shownRoll = game.lastRoll; // a restored roll is already on the die
    final me = widget.players.indexWhere((p) => p.id == _session.localPlayerId);
    _seats = [
      for (var i = 0; i < widget.players.length; i++)
        widget.players[(i + (me < 0 ? 0 : me)) % widget.players.length],
    ];
    _lastTurn = game.turnManager.currentPlayer.id;
    _handoff = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 430))
      ..value = 1;
    if (online != null) {
      _sync = online.connect(SnakeLadderMatchEngine(game));
      ScreenAwake.keepOn(true); // a timed-out screen would pause the room
      _sync!.addListener(_watchRematch);
      _emotes = online.emotes();
    }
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

  /// Game-state listener: persist, pay the match, and arm the one-per-match
  /// interstitial when a winner is decided (it shows as the results close).
  void _onGameChanged() {
    // A new roll is coming: the tag waits for the die to land again.
    if (game.lastRoll == 0 || (game.isMoving && !_wasMoving)) _shownRoll = 0;
    _wasMoving = game.isMoving;
    _watchHandoff();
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

  /// Starts the die's pop across when the turn has moved to another player.
  /// A rejoining device's catch-up and "reduce motion" just move it.
  void _watchHandoff() {
    final now = game.turnManager.currentPlayer.id;
    if (now == _lastTurn) return;
    final from = _lastTurn;
    _lastTurn = now;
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

  /// The blank die ([size] across) shrinking out of [player]'s card, or null
  /// when that card isn't the one the die just left.
  Widget? _ghostDie(Player player, double size) {
    final v = _handoff.value;
    if (player.id != _handoffFrom || v >= _popOutShare) return null;
    return Transform.scale(
      scale: 1 - Curves.easeIn.transform(v / _popOutShare),
      child: CustomPaint(
        size: Size.square(size),
        painter: DicePainter(
          style: context.diceSkin.style,
          color: context.boardSkin.tonePlayer(player.color),
          face: 0,
        ),
      ),
    );
  }

  void _onDieSettled(int face) {
    if (!mounted) return;
    setState(() => _shownRoll = face);
    // The die's gold burst on a 1 (another roll): its sound lands with it.
    if (face == _extraRollFace && game.lastRoll == _extraRollFace) {
      _onEvent(GameEvent.bonusRoll);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Backgrounding is the moment Android may later kill us — save now.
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
    // A rejoining device replays the missed moves at once — stay quiet.
    if (_sync?.isCatchingUp ?? false) return;
    // Snake/ladder play as a "whoosh" that lasts the slide/climb, so the
    // sound runs exactly as long as the token is moving.
    if (event == GameEvent.snakeBite) {
      AudioService.instance.playSlide(event, game.snakeSlide);
    } else if (event == GameEvent.ladderClimb) {
      AudioService.instance.playSlide(event, game.ladderClimb);
    } else {
      AudioService.instance.play(event);
    }
    // Routine beats (roll, hops, …) buzz only for a turn played here: a
    // bot's or a remote player's walk would keep the phone humming.
    if (event.turningPoint || _playedHere) {
      HapticsService.instance.feedback(event);
    }
  }

  /// Whether the turn in progress is a human's on this device.
  bool get _playedHere {
    final current = game.turnManager.currentPlayer;
    return !current.isBot && _session.isMyTurn(current.id);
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
    if (hold) _setOnHold(true);
    try {
      return await confirmExitGame(
        context,
        accent: game.turnManager.currentPlayer.color,
        resumable: hold,
      );
    } finally {
      if (hold && mounted) _setOnHold(false);
    }
  }

  /// True while the pause card, the "Leave the game?" dialog or How to play
  /// has a local match on hold.
  bool _onHold = false;

  /// Opens How to play, holding a local match meanwhile (no auto-roll or bot
  /// roll behind it). Online keeps running for the other seats.
  Future<void> _openHelp() async {
    final hold = _sync == null && game.winnerId == null && !_onHold;
    if (hold) _setOnHold(true);
    try {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) =>
            const HowToPlayScreen(gameType: GameType.snakeAndLadder),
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
        name: game.turnManager.currentPlayer.name,
        color: game.turnManager.currentPlayer.color,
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

  void _setOnHold(bool value) => setState(() => _onHold = value);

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
    _handoff.dispose();
    _rollCountdown.dispose();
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

  Player _player(String id) => widget.players.firstWhere((p) => p.id == id);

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
                  title: 'Snakes & Ladders',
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
          // Finish order, then the rest furthest up the board first, then
          // anyone who left (F15), the last to leave first.
          final ranked = game.ranking;
          final winner = _player(game.winnerId!);
          final online =
              sync == null ? null : OnlineResult.of(widget.online!, sync);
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
                      : game.placeOf(ranked[i].id) != null
                          ? 'Finished'
                          : 'Square ${game.positions[ranked[i].id]}',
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

  /// What a die tap does right now, or null when this device may not roll.
  VoidCallback? get _rollHandler {
    final sync = _sync;
    if (sync != null) return sync.canRoll ? sync.requestRoll : null;
    return _session.isMyTurn(game.turnManager.currentPlayer.id) &&
            !game.isMoving
        ? game.rollAndMove
        : null;
  }

  /// The active card's status line, or null to show the player's square.
  /// Only steady prompts, as in Ludo: nothing flips while the die rolls and
  /// the token walks.
  String? _status(Player player, {required bool mine}) {
    if (player.isBot) return 'Thinking…';
    if (!game.canRoll) return null;
    if (!mine) return 'Their roll';
    return (game.positions[player.id] ?? 0) == 0 ? 'Roll a 1' : 'Your roll';
  }

  /// The corner [player]'s card is in (the reverse of [_seatAt]).
  Alignment _cornerOf(Player player) => const [
        Alignment.bottomLeft,
        Alignment.topLeft,
        Alignment.topRight,
        Alignment.bottomRight,
      ].firstWhere((c) => _seatAt(c)?.id == player.id,
          orElse: () => Alignment.bottomLeft);

  /// The player whose card is in a corner, or null for an empty one. Own
  /// player bottom-left, then clockwise; two players sit diagonally.
  Player? _seatAt(Alignment corner) {
    final n = _seats.length;
    final i = corner == Alignment.bottomLeft
        ? 0
        : corner == Alignment.topLeft
            ? (n == 2 ? null : 1)
            : corner == Alignment.topRight
                ? (n == 2 ? 1 : 2)
                : 3;
    return i == null || i >= n ? null : _seats[i];
  }

  Widget _buildPlay(MatchSync? sync) {
    final current = game.turnManager.currentPlayer;
    final mine = _session.isMyTurn(current.id);

    Widget card(Player? player, double height, Widget die,
        {required bool dieOnRight}) {
      // An empty corner (2–3 players) keeps its space so the board stays put.
      if (player == null) return SizedBox(height: height);
      final active = player.id == current.id;
      final square = game.positions[player.id] ?? 0;
      return _emoteOn(
        player.id,
        _cornerOf(player),
        player.color,
        LudoPlayerCard(
          key: ValueKey('snl-card-${player.id}'),
          name: player.name,
          isBot: player.isBot,
          color: player.color,
          active: active,
          dieOnRight: dieOnRight,
          tokensHome: 0,
          height: height,
          place: game.placeOf(player.id),
          hasLeft: game.hasLeft(player.id),
          away: switch (sync?.awayLeft(player.id)) {
            final left? => awayLabel(left),
            null => null,
          },
          status: active ? _status(player, mine: mine) : null,
          idleLine: square == 0 ? 'At start' : 'Square $square',
          richRow: _ProgressBar(
            color: player.color,
            value: square / boardSize,
            fromLeft: dieOnRight,
          ),
          showAgain: active &&
              _shownRoll == _extraRollFace &&
              game.lastRoll == _extraRollFace,
          die: active
              ? Transform.scale(
                  key: const ValueKey('snl-die-pop'),
                  scale: _popIn,
                  child: die,
                )
              : _ghostDie(player, LudoPlayerCard.dieSizeFor(height)),
          // Only this device's human gets a running edge timer.
          timer: active && !player.isBot && mine ? _rollCountdown : null,
          timerTotal: _humanAutoRollDelay,
        ),
      );
    }

    // The active card takes the larger share (3:2). A card alone in its row
    // keeps that share all game, so it doesn't resize when the turn moves.
    int flex(Player? player, Player? other) {
      if (player == null) return 2;
      return player.id == current.id || other == null ? 3 : 2;
    }

    DiceWidget makeDie(double cardH) => DiceWidget(
          key: _diceKey,
          value: game.lastRoll,
          accent: current.color,
          onRoll: _rollHandler,
          // Nobody rolls for a bot (F4): its die rolls itself.
          tapEnabled: !current.isBot,
          rollSignal: sync?.rollSignal,
          // A bot rolls itself after a short beat; a human keeps the
          // longer inactivity anti-stall timeout.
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
          celebrateFace: _extraRollFace,
          onSettled: _onDieSettled,
        );
    final board = SnakeLadderBoardView(
      positions: game.positions,
      // A seat that left (F15) has no piece on the board.
      players: [
        for (final p in widget.players)
          if (!game.hasLeft(p.id)) p
      ],
      snakes: game.snakes,
      ladders: game.ladders,
      movingId: game.movingId,
      stepDuration: game.stepDelay,
      ladderDuration: game.ladderClimb,
      snakeDuration: game.snakeSlide,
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
                cardAt: (corner) =>
                    card(_seatAt(corner), cardH, die, dieOnRight: corner.x < 0),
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
              // that leaves room above and below: the cards grow into it,
              // and anything past their largest is split above and below.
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
              Widget cardRow(Player? left, Player? right) =>
                  // Rebuilt through the die's handoff (pop out, pop in).
                  AnimatedBuilder(
                    animation: _handoff,
                    builder: (context, _) => PlayerCardRow(
                      left: card(left, cardH, die, dieOnRight: true),
                      right: card(right, cardH, die, dieOnRight: false),
                      leftFlex: flex(left, right),
                      rightFlex: flex(right, left),
                    ),
                  );
              // Cards + board, centred in the height under the ad.
              return Center(
                child: Padding(
                  padding: const EdgeInsets.only(top: top, bottom: bottom),
                  child: SizedBox(
                    width: rows,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        cardRow(_seatAt(Alignment.topLeft),
                            _seatAt(Alignment.topRight)),
                        const SizedBox(height: gap),
                        SizedBox.square(
                          dimension: math.min(side, rows),
                          child: board,
                        ),
                        const SizedBox(height: gap),
                        cardRow(_seatAt(Alignment.bottomLeft),
                            _seatAt(Alignment.bottomRight)),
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

/// How far up the board a player is (0–1), on their card. It fills from the
/// card's outer edge, like the rest of the mirrored row.
class _ProgressBar extends StatelessWidget {
  final Color color;
  final double value;
  final bool fromLeft;

  const _ProgressBar({
    required this.color,
    required this.value,
    required this.fromLeft,
  });

  @override
  Widget build(BuildContext context) => ClipRRect(
        key: const ValueKey('snl-card-progress'),
        borderRadius: BorderRadius.circular(3),
        child: SizedBox(
          height: 6,
          width: double.infinity,
          child: Stack(
            children: [
              Positioned.fill(
                child: ColoredBox(color: color.withValues(alpha: 0.18)),
              ),
              AnimatedFractionallySizedBox(
                duration: const Duration(milliseconds: 130),
                alignment:
                    fromLeft ? Alignment.centerLeft : Alignment.centerRight,
                widthFactor: value.clamp(0.0, 1.0),
                heightFactor: 1,
                child: ColoredBox(color: color),
              ),
            ],
          ),
        ),
      );
}

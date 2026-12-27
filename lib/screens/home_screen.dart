import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/game_storage.dart';
import '../core/settings_controller.dart';
import '../core/rewarded_ads.dart';
import '../economy/coin_widgets.dart';
import '../economy/daily_bonus_popup.dart';
import '../economy/rewarded_offers.dart';
import '../economy/wallet_controller.dart';
import '../games/ludo/ludo_game.dart';
import '../games/ludo/ludo_screen.dart';
import '../games/snake_and_ladder/snake_ladder_game.dart';
import '../games/snake_and_ladder/snake_ladder_screen.dart';
import '../theme/app_theme.dart';
import 'customize_screen.dart';
import 'lobby_screen.dart';
import 'player_setup_screen.dart';
import 'settings_screen.dart';

enum GameType { ludo, snakeAndLadder }

/// Length of the opening animation, in seconds. Every step of it is placed on
/// this timeline with [_IntroStep] (start + duration, in seconds).
const double _introSeconds = 2.2;

/// Whether the "Play online" card shows on home. OFF for the v1 store release
/// (decided 2026-12-22: the two-phone online test, R1, isn't finished). Flip
/// to true, and bump the version, once R1 passes. The online code stays in
/// the app; only its entry point is hidden.
const bool kOnlinePlayEnabled = false;

class HomeScreen extends StatefulWidget {
  final SettingsController settings;

  /// Show the "Play online" card. Defaults to [kOnlinePlayEnabled]; tests
  /// pass it explicitly.
  final bool showOnline;

  const HomeScreen({
    super.key,
    required this.settings,
    this.showOnline = kOnlinePlayEnabled,
  });

  /// The opening animation runs once per app launch. Later HomeScreens (a
  /// rebuilt route, a hot restart of the widget) show the page at rest.
  static bool _introPlayed = false;

  /// Lets a test see the opening animation again.
  @visibleForTesting
  static void debugResetIntro() => _introPlayed = false;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final GameStorage _storage = GameStorage();

  /// The saved in-progress game, if any. Drives the Resume card.
  SavedGameEnvelope? _saved;

  /// Drives the opening animation, 0 → 1 over [_introSeconds]. Sits at 1
  /// (everything in place) when the intro is skipped.
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (_introSeconds * 1000).round()),
  );
  bool _introDecided = false;

  /// The coin chip, so the daily bonus coins know where to fly.
  final GlobalKey _chipKey = GlobalKey();

  /// Daily bonus coins already in the wallet but not yet shown on the chip
  /// (they're still in the popup). [_chipCount] counts them onto the chip,
  /// 0 → 1, as the flying coins land.
  int _held = 0;
  late final AnimationController _chipCount = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  )..addStatusListener((s) {
      if (s == AnimationStatus.completed) setState(() => _held = 0);
    });
  bool _dailyShowing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _reloadSave();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Left open past midnight: the next day's bonus on coming back.
    if (state == AppLifecycleState.resumed) _maybeDailyBonus();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Decided here, not in initState, because "reduce motion" lives in the
    // MediaQuery. Only the very first home screen of a launch plays it.
    if (_introDecided) return;
    _introDecided = true;
    final play =
        !HomeScreen._introPlayed && !MediaQuery.disableAnimationsOf(context);
    HomeScreen._introPlayed = true;
    if (play) {
      _intro.forward().then((_) => _maybeDailyBonus());
    } else {
      _intro.value = 1;
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _maybeDailyBonus());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _intro.dispose();
    _chipCount.dispose();
    super.dispose();
  }

  /// The first home visit of the day pays the daily bonus and shows it
  /// (F11). Checked once the opening animation ends, on coming back from any
  /// screen opened here, and when the app returns to the foreground.
  Future<void> _maybeDailyBonus() async {
    if (!mounted || _dailyShowing) return;
    // Not while a game or another screen is on top.
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    final wallet = WalletScope.read(context);
    final bonus = wallet?.claimDaily(DateTime.now());
    if (bonus == null) return;
    _dailyShowing = true;
    _chipCount.value = 0;
    setState(() => _held = bonus.amount);
    await showDailyBonus(
      context,
      bonus: bonus,
      chipKey: _chipKey,
      onLanded: _landBonus,
      onDouble: wallet!.canWatchAd(DateTime.now())
          ? () => _doubleBonus(wallet, bonus)
          : null,
    );
    _dailyShowing = false;
    if (mounted && _held > 0 && !_chipCount.isAnimating) _landBonus();
  }

  /// "Get 2×" in the bonus popup (F7): a rewarded video pays the bonus
  /// again, and the chip holds the doubled amount back until it lands.
  Future<RewardedResult> _doubleBonus(
      WalletController wallet, DailyBonus bonus) async {
    final result = await watchForCoins(wallet,
        coins: bonus.amount, reason: 'daily bonus doubled');
    if (result == RewardedResult.rewarded && mounted) {
      setState(() => _held = bonus.amount * 2);
    }
    return result;
  }

  /// The flying coins reached the chip: count them on.
  void _landBonus() {
    if (!mounted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() => _held = 0);
    } else {
      _chipCount.forward(from: 0);
    }
  }

  Future<void> _reloadSave() async {
    final saved = await _storage.load();
    if (mounted) setState(() => _saved = saved);
  }

  Future<void> _open(GameType type) async {
    // Await the whole play session so we can refresh the Resume card (a new
    // game may have been saved, or the finished one cleared) on return.
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PlayerSetupScreen(gameType: type)),
    );
    _reloadSave();
    _maybeDailyBonus();
  }

  Future<void> _resume() async {
    final saved = _saved;
    if (saved == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => _screenFor(saved)),
    );
    _reloadSave();
    _maybeDailyBonus();
  }

  /// Rebuild the correct game + screen from a saved envelope.
  Widget _screenFor(SavedGameEnvelope env) {
    if (env.gameType == GameStorage.ludo) {
      return LudoScreen(
        players: env.players,
        existingGame: LudoGame.fromJson(env.players, env.game),
      );
    }
    return SnakeLadderScreen(
      players: env.players,
      existingGame: SnakeLadderGame.fromJson(env.players, env.game),
    );
  }

  Future<void> _discardSave() async {
    await _storage.clear();
    _reloadSave();
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => SettingsScreen(settings: widget.settings)),
    );
    _maybeDailyBonus();
  }

  Future<void> _openCustomize(WalletController wallet) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            CustomizeScreen(settings: widget.settings, wallet: wallet),
      ),
    );
    _maybeDailyBonus();
  }

  Future<void> _openOnline() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const OnlineLobbyScreen()),
    );
    _maybeDailyBonus();
  }

  /// One step of the opening animation: fades in and rises [dy] px, with a
  /// little easeOutBack overshoot.
  Widget _step(double start, double dur, Widget child, {double dy = 18}) {
    return _IntroStep(
      intro: _intro,
      start: start,
      duration: dur,
      dy: dy,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final wallet = WalletScope.of(context);
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [palette.paper, palette.paperDeep],
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: _FloatingPieces(fadeIn: _intro.value < 1),
            ),
            SafeArea(
              child: Stack(
                children: [
                  // LayoutBuilder here sees the finite SafeArea height;
                  // feeding it as a minHeight lets the Column fill the
                  // viewport (so it can space its sections out) while still
                  // scrolling on short screens.
                  LayoutBuilder(
                    builder: (context, constraints) {
                      return SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
                        child: ConstrainedBox(
                          constraints:
                              BoxConstraints(minHeight: constraints.maxHeight),
                          child: IntrinsicHeight(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  children: [
                                    _LogoDie(intro: _intro),
                                    const SizedBox(height: 10),
                                    _step(
                                      0.75,
                                      0.45,
                                      Text(
                                        'Board Games',
                                        textAlign: TextAlign.center,
                                        style: textTheme.headlineLarge,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    _step(
                                      0.9,
                                      0.45,
                                      Text(
                                        'Grab a friend and roll the dice',
                                        textAlign: TextAlign.center,
                                        style: textTheme.bodyMedium,
                                      ),
                                    ),
                                  ],
                                ),
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 24),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      if (_saved != null) ...[
                                        _step(
                                          1.0,
                                          0.45,
                                          _ResumeCard(
                                            saved: _saved!,
                                            onResume: _resume,
                                            onDiscard: _discardSave,
                                          ),
                                        ),
                                        const SizedBox(height: 24),
                                      ],
                                      _step(
                                        1.05,
                                        0.4,
                                        Text(
                                          'Choose a game',
                                          style: textTheme.titleMedium
                                              ?.copyWith(color: palette.inkSoft),
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      _step(
                                        1.15,
                                        0.55,
                                        dy: 48,
                                        _GameCard(
                                          title: 'Ludo',
                                          subtitle: 'Race all four tokens home',
                                          accent: AppColors.primary,
                                          motif: const _LudoMotif(),
                                          onTap: () => _open(GameType.ludo),
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      _step(
                                        1.3,
                                        0.55,
                                        dy: 48,
                                        _GameCard(
                                          title: 'Snakes & Ladders',
                                          subtitle: 'Climb ladders, dodge snakes',
                                          accent: AppColors.playerGreen,
                                          motif: const _SnakeLadderMotif(),
                                          onTap: () =>
                                              _open(GameType.snakeAndLadder),
                                        ),
                                      ),
                                      if (widget.showOnline) ...[
                                        const SizedBox(height: 16),
                                        _step(
                                          1.45,
                                          0.55,
                                          dy: 48,
                                          _GameCard(
                                            title: 'Play online',
                                            subtitle:
                                                'Create a room, share the code',
                                            accent: AppColors.playerBlue,
                                            motif: const Padding(
                                              padding:
                                                  EdgeInsets.only(bottom: 14),
                                              child: Icon(
                                                Icons.public_rounded,
                                                color: AppColors.playerBlue,
                                                size: 34,
                                              ),
                                            ),
                                            tag: const _PreviewTag(),
                                            onTap: _openOnline,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                _step(
                                  1.7,
                                  0.5,
                                  Center(
                                    child: Text(
                                      widget.showOnline
                                          ? 'Pass-and-play or online · 2–4 players'
                                          : 'Pass-and-play or vs bots · 2–4 players',
                                      textAlign: TextAlign.center,
                                      style: textTheme.bodyMedium
                                          ?.copyWith(color: palette.inkSoft),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  // The balance, top-left opposite the gear (user, F11);
                  // tap for the Customize shop.
                  if (wallet != null)
                    Positioned(
                      top: 10,
                      left: 14,
                      child: _step(
                        1.6,
                        0.4,
                        dy: 0,
                        _BonusChip(
                          key: _chipKey,
                          amount: wallet.coins,
                          held: _held,
                          count: _chipCount,
                          onTap: () => _openCustomize(wallet),
                        ),
                      ),
                    ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: _step(
                      1.6,
                      0.4,
                      dy: 0,
                      IconButton(
                        onPressed: _openSettings,
                        icon: Icon(Icons.settings_rounded,
                            color: palette.inkSoft),
                        tooltip: 'Settings',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The home coin chip. While daily bonus coins are [held] back it shows the
/// balance without them, then [count] (0 → 1) counts them on with a gold
/// glow.
class _BonusChip extends StatelessWidget {
  final int amount;
  final int held;
  final Animation<double> count;
  final VoidCallback onTap;

  const _BonusChip({
    super.key,
    required this.amount,
    required this.held,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: count,
      builder: (context, _) {
        final v = count.value;
        final shown =
            amount - (held * (1 - Curves.easeOut.transform(v))).round();
        final glow = count.isAnimating ? math.sin(v * math.pi) : 0.0;
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: glow <= 0
                ? null
                : [
                    BoxShadow(
                      color: CoinColors.gold.withValues(alpha: 0.6 * glow),
                      blurRadius: 18,
                      spreadRadius: 2,
                    ),
                  ],
          ),
          child: Transform.scale(
            scale: 1 + 0.08 * glow,
            child: CoinChip(amount: shown, onTap: onTap),
          ),
        );
      },
    );
  }
}

/// One element of the opening animation: invisible until [start] seconds into
/// the intro, then fades in and rises [dy] px into place over [duration].
class _IntroStep extends StatelessWidget {
  final Animation<double> intro;
  final double start;
  final double duration;
  final double dy;
  final Widget child;

  const _IntroStep({
    required this.intro,
    required this.start,
    required this.duration,
    required this.dy,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: intro,
      child: child,
      builder: (context, child) {
        final u = _seg(intro.value * _introSeconds, start, duration);
        if (u >= 1) return child!;
        final rise = Curves.easeOutBack.transform(u);
        return Opacity(
          opacity: Curves.easeOut.transform(u),
          child: Transform.translate(
            offset: Offset(0, dy * (1 - rise)),
            child: child,
          ),
        );
      },
    );
  }
}

double _clamp01(double v) => v.clamp(0.0, 1.0).toDouble();

/// 0 → 1 progress through the segment [start, start + dur] at time [t].
double _seg(double t, double start, double dur) => _clamp01((t - start) / dur);

/// The PREVIEW pill on the online card's picture tile (comes off after the
/// two-phone online pass, roadmap R1).
class _PreviewTag extends StatelessWidget {
  const _PreviewTag();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1C9),
        borderRadius: BorderRadius.circular(999),
      ),
      child: const Text(
        'PREVIEW',
        style: TextStyle(
          fontSize: 8.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
          color: AppColors.primaryDeep,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Background: faint dice, tokens and stars drifting slowly upward.
// ---------------------------------------------------------------------------

/// One background piece. Position is a fraction of the screen; [speed] is
/// px/s upward, [spin] rad/s.
class _Piece {
  final double fx, fy, size, rot0, spin, speed;
  final int kind; // 0 die, 1 token, 2 star
  final Color color;

  const _Piece(this.fx, this.fy, this.size, this.rot0, this.spin, this.speed,
      this.kind, this.color);
}

/// ~32 pieces on a jittered 4×8 grid, the same every launch.
final List<_Piece> _pieces = () {
  final rng = math.Random(11);
  const colors = [
    AppColors.playerRed,
    AppColors.playerGreen,
    AppColors.playerAmber,
    AppColors.playerBlue,
    AppColors.primary,
  ];
  const cols = 4, rows = 8;
  return [
    for (var r = 0; r < rows; r++)
      for (var c = 0; c < cols; c++)
        _Piece(
          (c + 0.5 + (rng.nextDouble() - 0.5) * 0.8) / cols,
          (r + 0.5 + (rng.nextDouble() - 0.5) * 0.8) / rows,
          16 + rng.nextDouble() * 18,
          (rng.nextDouble() - 0.5) * 1.2,
          (rng.nextDouble() - 0.5) * 0.4,
          6 + rng.nextDouble() * 4,
          rng.nextInt(3),
          colors[rng.nextInt(colors.length)],
        ),
  ];
}();

/// The floating-pieces layer. One ticker feeds the elapsed time to a single
/// painter (behind a RepaintBoundary, so the page above never repaints). The
/// ticker stops by itself while a game is pushed on top (the Overlay mutes
/// covered routes) and does not run at all with "reduce motion" on.
class _FloatingPieces extends StatefulWidget {
  /// Fade the pieces in over the first ~0.8 s (only with the opening
  /// animation).
  final bool fadeIn;

  const _FloatingPieces({required this.fadeIn});

  @override
  State<_FloatingPieces> createState() => _FloatingPiecesState();
}

class _FloatingPiecesState extends State<_FloatingPieces>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _clock = ValueNotifier(0);
  late final Ticker _ticker;
  late final bool _fadeIn = widget.fadeIn;

  /// Time already run before the ticker was last (re)started.
  double _base = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      _clock.value = _base + elapsed.inMicroseconds / 1e6;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (still && _ticker.isActive) {
      _ticker.stop();
      _base = _clock.value;
    } else if (!still && !_ticker.isActive) {
      _base = _clock.value;
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return RepaintBoundary(
      child: CustomPaint(
        key: const ValueKey('home-floating-pieces'),
        painter: _FloatPainter(
          clock: _clock,
          dark: Theme.of(context).brightness == Brightness.dark,
          fadeIn: _fadeIn && !still,
        ),
      ),
    );
  }
}

class _FloatPainter extends CustomPainter {
  final ValueNotifier<double> clock;
  final bool dark;
  final bool fadeIn;

  _FloatPainter({required this.clock, required this.dark, required this.fadeIn})
      : super(repaint: clock);

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    final fade = fadeIn ? Curves.easeOut.transform(_seg(t, 0, 0.8)) : 1.0;
    final alpha = (dark ? 0.16 : 0.13) * fade;
    if (alpha <= 0) return;
    final knockout =
        (dark ? Colors.black : Colors.white).withValues(alpha: 0.5 * fade);
    // Pieces leave at the top and come back in at the bottom; the 30 px
    // margin keeps them fully off-screen while they jump.
    final wrapH = size.height + 60;
    final fill = Paint();
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final p in _pieces) {
      final y = (p.fy * size.height - p.speed * t + 30) % wrapH - 30;
      final color = p.color.withValues(alpha: alpha);
      final s = p.size;
      canvas.save();
      canvas.translate(p.fx * size.width, y);
      canvas.rotate(p.rot0 + p.spin * t);
      switch (p.kind) {
        case 0: // die outline with three pips
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset.zero, width: s, height: s),
              Radius.circular(s * 0.22),
            ),
            outline..color = color,
          );
          fill.color = color;
          for (final o in const [
            Offset(-.25, -.25),
            Offset(0, 0),
            Offset(.25, .25),
          ]) {
            canvas.drawCircle(o * s, s * 0.08, fill);
          }
        case 1: // token with a star knocked out
          canvas.drawCircle(Offset.zero, s * 0.45, fill..color = color);
          _drawStar(canvas, s * 0.25, fill..color = knockout);
        default:
          _drawStar(canvas, s * 0.45, fill..color = color);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_FloatPainter old) =>
      old.dark != dark || old.fadeIn != fadeIn || old.clock != clock;
}

/// A five-point star centred on the origin.
void _drawStar(Canvas canvas, double radius, Paint paint) {
  final path = Path();
  for (var i = 0; i < 10; i++) {
    final r = i.isEven ? radius : radius * 0.42;
    final a = -math.pi / 2 + i * math.pi / 5;
    final x = math.cos(a) * r, y = math.sin(a) * r;
    i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
  }
  canvas.drawPath(path..close(), paint);
}

// ---------------------------------------------------------------------------
// Logo die: drops in spinning (faces flicker), squashes, bounces, lands on 5.
// ---------------------------------------------------------------------------
class _LogoDie extends StatelessWidget {
  final Animation<double> intro;

  const _LogoDie({required this.intro});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 100,
      height: 100,
      child: AnimatedBuilder(
        animation: intro,
        builder: (context, _) => _frame(intro.value * _introSeconds),
      ),
    );
  }

  Widget _frame(double t) {
    final u = _seg(t, 0.1, 1.0);
    double y; // px; negative = above the resting spot
    double sx = 1, sy = 1;
    if (u < 0.5) {
      final f = u / 0.5;
      y = -170 * (1 - f * f); // falls under "gravity"
    } else if (u < 0.75) {
      final f = (u - 0.5) / 0.25;
      y = -18 * math.sin(math.pi * f); // one bounce
      if (f < 0.25) {
        sy = 0.86 + 0.14 * (f / 0.25); // squash on landing
        sx = 1.1 - 0.1 * (f / 0.25);
      }
    } else {
      final f = (u - 0.75) / 0.25;
      y = -5 * math.sin(math.pi * f); // tiny settle bounce
    }
    final angle = math.pow(1 - _clamp01(u / 0.75), 2) * 3 * math.pi;
    final face = u < 0.62 ? ((u * 14).floor() % 6) + 1 : 5;
    final opacity = _clamp01(u * 6);
    // The ground shadow only matters while it falls; gone once it lands.
    final shadowOpacity = opacity * 0.9 * (1 - _seg(t, 0.95, 0.3));
    final shadowScale = 0.4 + 0.6 * (1 - (-y / 170));

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        if (shadowOpacity > 0)
          Positioned(
            bottom: 0,
            child: Opacity(
              opacity: shadowOpacity,
              child: Container(
                width: 64 * shadowScale,
                height: 12 * shadowScale,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(40),
                  gradient: const RadialGradient(
                    colors: [Color(0x40000000), Color(0x00000000)],
                  ),
                ),
              ),
            ),
          ),
        Transform.translate(
          offset: Offset(0, y - 6),
          child: Transform.rotate(
            angle: angle,
            child: Transform.scale(
              scaleX: sx,
              scaleY: sy,
              child: Opacity(
                opacity: opacity,
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppColors.primary, AppColors.primaryDeep],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: kSoftShadow,
                  ),
                  padding: const EdgeInsets.all(14),
                  child: CustomPaint(painter: _PipsPainter(face)),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// White pips for die face [value] (1–6).
class _PipsPainter extends CustomPainter {
  final int value;

  _PipsPainter(this.value);

  static const _layouts = {
    1: [Offset(.5, .5)],
    2: [Offset(.12, .12), Offset(.88, .88)],
    3: [Offset(.12, .12), Offset(.5, .5), Offset(.88, .88)],
    4: [Offset(.12, .12), Offset(.88, .12), Offset(.12, .88), Offset(.88, .88)],
    5: [
      Offset(.12, .12),
      Offset(.88, .12),
      Offset(.5, .5),
      Offset(.12, .88),
      Offset(.88, .88),
    ],
    6: [
      Offset(.12, .12),
      Offset(.88, .12),
      Offset(.12, .5),
      Offset(.88, .5),
      Offset(.12, .88),
      Offset(.88, .88),
    ],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final pip = Paint()..color = Colors.white;
    for (final o in _layouts[value]!) {
      canvas.drawCircle(Offset(o.dx * size.width, o.dy * size.height), 5.5, pip);
    }
  }

  @override
  bool shouldRepaint(_PipsPainter old) => old.value != value;
}

/// A prominent card offering to continue the saved in-progress game. Tapping
/// the card resumes; the small × discards the save.
class _ResumeCard extends StatelessWidget {
  final SavedGameEnvelope saved;
  final VoidCallback onResume;
  final VoidCallback onDiscard;

  const _ResumeCard({
    required this.saved,
    required this.onResume,
    required this.onDiscard,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isLudo = saved.gameType == GameStorage.ludo;
    final accent = isLudo ? AppColors.primary : AppColors.playerGreen;
    final name = isLudo ? 'Ludo' : 'Snakes & Ladders';
    final count = saved.players.length;
    return GestureDetector(
      onTap: onResume,
      child: Container(
        decoration: BoxDecoration(
          // Tint over a solid surface, so the floating pieces don't show
          // through.
          color: Color.alphaBlend(
              accent.withValues(alpha: 0.12), palette.surface),
          borderRadius: AppRadii.cardRadius,
          border: Border.all(color: accent.withValues(alpha: 0.4)),
          boxShadow: kSoftShadow,
        ),
        padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
        child: Row(
          children: [
            Icon(Icons.history_rounded, color: accent, size: 28),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Resume game',
                    style:
                        AppTextStyles.title.copyWith(fontSize: 17, color: palette.ink),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$name · $count players',
                    style: AppTextStyles.body
                        .copyWith(fontSize: 13, color: palette.inkSoft),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onDiscard,
              icon: Icon(Icons.close_rounded, color: palette.inkSoft),
              tooltip: 'Discard saved game',
            ),
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: accent,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.4),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(Icons.play_arrow_rounded,
                  color: Colors.white, size: 26),
            ),
          ],
        ),
      ),
    );
  }
}

/// A tactile, tappable card: tinted picture tile, title + subtitle, and a
/// round play button. All three home choices (Ludo, S&L, online) use it.
class _GameCard extends StatefulWidget {
  final String title;
  final String subtitle;
  final Color accent;
  final Widget motif;

  /// Optional pill (e.g. PREVIEW) at the bottom of the picture tile, so the
  /// title never has to share its line with it.
  final Widget? tag;
  final VoidCallback onTap;

  const _GameCard({
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.motif,
    required this.onTap,
    this.tag,
  });

  @override
  State<_GameCard> createState() => _GameCardState();
}

class _GameCardState extends State<_GameCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1,
        duration: const Duration(milliseconds: 110),
        child: Container(
          decoration: BoxDecoration(
            color: context.palette.surface,
            borderRadius: AppRadii.cardRadius,
            border: Border.all(color: context.palette.surfaceLine),
            boxShadow: kSoftShadow,
          ),
          child: Row(
            children: [
              Container(
                width: 88,
                height: 96,
                decoration: BoxDecoration(
                  color: widget.accent.withValues(alpha: 0.12),
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(AppRadii.card),
                  ),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    widget.motif,
                    if (widget.tag != null)
                      Positioned(bottom: 8, child: widget.tag!),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        widget.title,
                        style: AppTextStyles.title
                            .copyWith(color: context.palette.ink),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.subtitle,
                        style: AppTextStyles.body.copyWith(
                          fontSize: 14,
                          color: context.palette.inkSoft,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: widget.accent,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: widget.accent.withValues(alpha: 0.4),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.play_arrow_rounded,
                      color: Colors.white, size: 26),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Four Ludo tokens in the classic colours.
class _LudoMotif extends StatelessWidget {
  const _LudoMotif();

  @override
  Widget build(BuildContext context) {
    Widget token(Color c) => Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: c,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: const [
              BoxShadow(color: Color(0x33000000), blurRadius: 3, offset: Offset(0, 2)),
            ],
          ),
        );
    return SizedBox(
      width: 46,
      height: 46,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [token(AppColors.playerRed), token(AppColors.playerGreen)],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [token(AppColors.playerBlue), token(AppColors.playerAmber)],
          ),
        ],
      ),
    );
  }
}

/// A tiny ladder with a snake curling beside it.
class _SnakeLadderMotif extends StatelessWidget {
  const _SnakeLadderMotif();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(46, 46),
      painter: _SnakeLadderMotifPainter(),
    );
  }
}

class _SnakeLadderMotifPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Ladder on the left.
    final rail = Paint()
      ..color = AppColors.primary
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    const lx1 = 8.0;
    const lx2 = 20.0;
    canvas.drawLine(const Offset(lx1, 2), const Offset(lx1, 44), rail);
    canvas.drawLine(const Offset(lx2, 2), const Offset(lx2, 44), rail);
    for (double y = 8; y <= 40; y += 9) {
      canvas.drawLine(Offset(lx1, y), Offset(lx2, y), rail);
    }

    // Snake curling on the right.
    final body = Paint()
      ..color = AppColors.playerGreen
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..moveTo(30, 44)
      ..cubicTo(44, 36, 26, 26, 38, 18)
      ..cubicTo(46, 12, 30, 8, 34, 3);
    canvas.drawPath(path, body);
    // Snake head + eye.
    canvas.drawCircle(const Offset(34, 4), 4, Paint()..color = AppColors.playerGreen);
    canvas.drawCircle(const Offset(35, 3), 1.3, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

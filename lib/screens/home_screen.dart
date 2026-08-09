import 'package:flutter/material.dart';

import '../core/game_storage.dart';
import '../core/settings_controller.dart';
import '../games/ludo/ludo_game.dart';
import '../games/ludo/ludo_screen.dart';
import '../games/snake_and_ladder/snake_ladder_game.dart';
import '../games/snake_and_ladder/snake_ladder_screen.dart';
import '../theme/app_theme.dart';
import 'lobby_screen.dart';
import 'player_setup_screen.dart';
import 'settings_screen.dart';

enum GameType { ludo, snakeAndLadder }

class HomeScreen extends StatefulWidget {
  final SettingsController settings;

  const HomeScreen({super.key, required this.settings});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GameStorage _storage = GameStorage();

  /// The saved in-progress game, if any. Drives the Resume card.
  SavedGameEnvelope? _saved;

  @override
  void initState() {
    super.initState();
    _reloadSave();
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
  }

  Future<void> _resume() async {
    final saved = _saved;
    if (saved == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => _screenFor(saved)),
    );
    _reloadSave();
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

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => SettingsScreen(settings: widget.settings)),
    );
  }

  void _openOnline() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const OnlineLobbyScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [palette.paper, palette.paperDeep],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              // LayoutBuilder here sees the finite SafeArea height; feeding it
              // as a minHeight lets the Column fill the viewport (so it can
              // space its sections out) while still scrolling on short screens.
              LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const _Brand(),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_saved != null) ...[
                              _ResumeCard(
                                saved: _saved!,
                                onResume: _resume,
                                onDiscard: _discardSave,
                              ),
                              const SizedBox(height: 24),
                            ],
                            Text(
                              'Choose a game',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(color: palette.inkSoft),
                            ),
                            const SizedBox(height: 16),
                            _GameCard(
                              title: 'Ludo',
                              subtitle: 'Race all four tokens home',
                              accent: AppColors.primary,
                              motif: const _LudoMotif(),
                              onTap: () => _open(GameType.ludo),
                            ),
                            const SizedBox(height: 16),
                            _GameCard(
                              title: 'Snakes & Ladders',
                              subtitle: 'Climb ladders, dodge snakes',
                              accent: AppColors.playerGreen,
                              motif: const _SnakeLadderMotif(),
                              onTap: () => _open(GameType.snakeAndLadder),
                            ),
                            const SizedBox(height: 16),
                            _OnlineCard(onTap: _openOnline),
                          ],
                        ),
                        Center(
                          child: Text(
                            'Pass-and-play or online · 2–4 players',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: palette.inkSoft),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
              ),
              Positioned(
                top: 4,
                right: 4,
                child: IconButton(
                  onPressed: _openSettings,
                  icon: Icon(Icons.settings_rounded, color: palette.inkSoft),
                  tooltip: 'Settings',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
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
          color: accent.withValues(alpha: 0.12),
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

/// Entry to online play. Deliberately lighter than the two game cards — it's
/// a way to play them, not a third game — and tagged "Preview" while the
/// cross-device turn sync is still being built.
class _OnlineCard extends StatelessWidget {
  final VoidCallback onTap;

  const _OnlineCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    const accent = AppColors.playerBlue;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.10),
          borderRadius: AppRadii.cardRadius,
          border: Border.all(color: accent.withValues(alpha: 0.35)),
        ),
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
        child: Row(
          children: [
            const Icon(Icons.public_rounded, color: accent, size: 26),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text(
                        'Play online',
                        style: AppTextStyles.title
                            .copyWith(fontSize: 16, color: palette.ink),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.playerAmber.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'PREVIEW',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: AppColors.primaryDeep,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Create a room and share the code',
                    style: AppTextStyles.body
                        .copyWith(fontSize: 13, color: palette.inkSoft),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: palette.inkSoft),
          ],
        ),
      ),
    );
  }
}

/// App title lockup: a little stack of dice pips + wordmark.
class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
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
          child: const _DiePips(),
        ),
        const SizedBox(height: 18),
        Text(
          'Board Games',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineLarge,
        ),
        const SizedBox(height: 6),
        Text(
          'Grab a friend and roll the dice',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }
}

/// The classic five-pip die face, drawn as white dots.
class _DiePips extends StatelessWidget {
  const _DiePips();

  @override
  Widget build(BuildContext context) {
    Widget pip() => Container(
          width: 11,
          height: 11,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
        );
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [pip(), pip()],
          ),
          Center(child: pip()),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [pip(), pip()],
          ),
        ],
      ),
    );
  }
}

/// A tactile, tappable card for one game.
class _GameCard extends StatefulWidget {
  final String title;
  final String subtitle;
  final Color accent;
  final Widget motif;
  final VoidCallback onTap;

  const _GameCard({
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.motif,
    required this.onTap,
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
                child: Center(child: widget.motif),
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

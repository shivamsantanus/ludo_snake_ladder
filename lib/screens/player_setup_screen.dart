import 'package:flutter/material.dart';

import '../core/models/player.dart';
import '../games/ludo/ludo_screen.dart';
import '../games/snake_and_ladder/snake_ladder_screen.dart';
import '../theme/app_theme.dart';
import 'home_screen.dart';
import 'how_to_play_screen.dart';

class PlayerSetupScreen extends StatefulWidget {
  final GameType gameType;

  const PlayerSetupScreen({super.key, required this.gameType});

  @override
  State<PlayerSetupScreen> createState() => _PlayerSetupScreenState();
}

class _PlayerSetupScreenState extends State<PlayerSetupScreen> {
  static const int _maxPlayers = 4;
  int playerCount = 2;
  late final List<TextEditingController> controllers;

  bool get _isLudo => widget.gameType == GameType.ludo;
  Color get _accent => _isLudo ? AppColors.primary : AppColors.playerGreen;
  String get _gameName => _isLudo ? 'Ludo' : 'Snakes & Ladders';

  @override
  void initState() {
    super.initState();
    controllers = List.generate(
      _maxPlayers,
      (i) => TextEditingController(text: 'Player ${i + 1}'),
    );
  }

  @override
  void dispose() {
    for (final c in controllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _start() {
    final players = List.generate(
      playerCount,
      (i) => Player(
        id: 'p$i',
        name: controllers[i].text.trim().isEmpty
            ? 'Player ${i + 1}'
            : controllers[i].text.trim(),
        color: AppColors.players[i],
      ),
    );

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _isLudo
            ? LudoScreen(players: players)
            : SnakeLadderScreen(players: players),
      ),
    );
  }

  void _openHowToPlay() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HowToPlayScreen(gameType: widget.gameType),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Set up players'),
        actions: [
          IconButton(
            onPressed: _openHowToPlay,
            icon: const Icon(Icons.help_outline_rounded),
            tooltip: 'How to play',
          ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [context.palette.paper, context.palette.paperDeep],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                  children: [
                    _GameChip(name: _gameName, accent: _accent),
                    const SizedBox(height: 28),
                    Text('How many players?',
                        style: AppTextStyles.title.copyWith(
                            fontSize: 18, color: context.palette.ink)),
                    const SizedBox(height: 12),
                    _CountSelector(
                      count: playerCount,
                      max: _maxPlayers,
                      accent: _accent,
                      onChanged: (v) => setState(() => playerCount = v),
                    ),
                    const SizedBox(height: 28),
                    Text('Names',
                        style: AppTextStyles.title.copyWith(
                            fontSize: 18, color: context.palette.ink)),
                    const SizedBox(height: 12),
                    ...List.generate(playerCount, (i) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _PlayerNameCard(
                          index: i,
                          color: AppColors.players[i],
                          controller: controllers[i],
                        ),
                      );
                    }),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: SizedBox(
                  height: 58,
                  child: ElevatedButton.icon(
                    onPressed: _start,
                    style: ElevatedButton.styleFrom(backgroundColor: _accent),
                    icon: const Icon(Icons.play_arrow_rounded, size: 26),
                    label: Text('Start $_gameName'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A pill showing which game is being set up.
class _GameChip extends StatelessWidget {
  final String name;
  final Color accent;

  const _GameChip({required this.name, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.14),
            borderRadius: AppRadii.buttonRadius,
            border: Border.all(color: accent.withValues(alpha: 0.35)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.casino_rounded, size: 18, color: accent),
              const SizedBox(width: 8),
              Text(
                name,
                style: TextStyle(
                  color: accent,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Tactile 2 / 3 / 4 segmented selector.
class _CountSelector extends StatelessWidget {
  final int count;
  final int max;
  final Color accent;
  final ValueChanged<int> onChanged;

  const _CountSelector({
    required this.count,
    required this.max,
    required this.accent,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: context.palette.surfaceLine),
      ),
      child: Row(
        children: [
          for (int n = 2; n <= max; n++)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(n),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    color: n == count ? accent : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadii.card - 8),
                    boxShadow: n == count
                        ? [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.35),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    '$n',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color:
                          n == count ? Colors.white : context.palette.inkSoft,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One player row: a coloured token avatar + an inline name field.
class _PlayerNameCard extends StatelessWidget {
  final int index;
  final Color color;
  final TextEditingController controller;

  const _PlayerNameCard({
    required this.index,
    required this.color,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: context.palette.surfaceLine),
        boxShadow: kSoftShadow,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.4),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Text(
              '${index + 1}',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: controller,
              textCapitalization: TextCapitalization.words,
              style: TextStyle(
                color: context.palette.ink,
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
              decoration: InputDecoration(
                isCollapsed: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                hintText: 'Player ${index + 1}',
                hintStyle: TextStyle(color: context.palette.inkSoft),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

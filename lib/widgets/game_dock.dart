import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/board_skin.dart';

/// A themed control panel that sits flush against the bottom of a game screen
/// and houses the dice (or the end-of-game action). Rounded top corners, a warm
/// surface, and an upward shadow make it read as a distinct "controls tray"
/// beneath the board — shared by every game so the chrome stays consistent.
class GameDock extends StatelessWidget {
  final Widget child;

  const GameDock({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: palette.surfaceLine),
          left: BorderSide(color: palette.surfaceLine),
          right: BorderSide(color: palette.surfaceLine),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A3A342B),
            blurRadius: 20,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
          child: Center(child: child),
        ),
      ),
    );
  }
}

/// A soft warm gradient backdrop matching the home and setup screens. Wrap a
/// game screen body in this so every surface feels like one tabletop.
class PaperBackground extends StatelessWidget {
  final Widget child;

  /// A slightly deeper, warmer bottom (the Ludo screen), so the white board
  /// and the player cards stand off the page.
  final bool deep;

  /// A game screen: use the board skin's tabletop colours when it has them.
  final bool table;

  const PaperBackground({
    super.key,
    required this.child,
    this.deep = false,
    this.table = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final skin = context.boardSkin;
    final top = table ? skin.tableTop : null;
    final bottom = table ? skin.tableBottom : null;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            top ?? palette.paper,
            bottom ??
                (deep
                    ? Color.lerp(palette.paperDeep, AppColors.primary, 0.22)!
                    : palette.paperDeep),
          ],
        ),
      ),
      child: child,
    );
  }
}

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/board_skin.dart';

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

import 'package:flutter/material.dart';

import '../games/ludo/ludo_models.dart';
import '../theme/board_skin.dart';
import 'token_piece.dart';
import 'token_skin.dart';

/// A thumbnail of a token style: the four player colours on a patch of
/// [skin]'s track (the theme's board skin when null). Used by the token-style
/// picker; F11's shop can reuse it.
class TokenStylePreview extends StatelessWidget {
  final TokenStyle style;
  final double size;
  final BoardSkin? skin;

  const TokenStylePreview(
      {super.key, required this.style, this.size = 72, this.skin});

  @override
  Widget build(BuildContext context) {
    final disc = size * 0.34;
    final colours = [
      LudoColor.red,
      LudoColor.green,
      LudoColor.blue,
      LudoColor.yellow,
    ];
    return _TrackPatch(
      size: size,
      skin: skin,
      child: Stack(
        children: [
          for (var i = 0; i < 4; i++)
            Positioned(
              left: size * (i.isEven ? 0.27 : 0.73) - disc / 2,
              top: size * (i < 2 ? 0.27 : 0.73) - disc / 2,
              width: disc,
              height: disc,
              child: style.buildDisc(colours[i].color, disc, TokenBoard.ludo),
            ),
        ],
      ),
    );
  }
}

/// A live thumbnail of a "ready to move" highlight: one movable red token,
/// looping its highlight on a patch of [skin]'s track (the theme's board skin
/// when null).
class HighlightPreview extends StatelessWidget {
  final TokenHighlight highlight;
  final double size;
  final BoardSkin? skin;

  /// The token design to animate; the theme's when null.
  final TokenStyle? style;

  const HighlightPreview(
      {super.key,
      required this.highlight,
      this.size = 72,
      this.skin,
      this.style});

  @override
  Widget build(BuildContext context) {
    final disc = size * 0.36;
    final box = disc * 1.34;
    return _TrackPatch(
      size: size,
      skin: skin,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: (size - box) / 2,
            top: (size - box) / 2 + size * 0.06,
            width: box,
            height: box,
            child: TokenPiece(
              color: LudoColor.red.color,
              discSize: disc,
              movable: true,
              highlight: highlight,
              style: style,
              skin: skin,
            ),
          ),
        ],
      ),
    );
  }
}

/// A rounded square of a board skin's track cells (3x3).
class _TrackPatch extends StatelessWidget {
  final double size;
  final BoardSkin? skin;
  final Widget child;

  const _TrackPatch({required this.size, this.skin, required this.child});

  @override
  Widget build(BuildContext context) {
    final skin = this.skin ?? context.boardSkin;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.16),
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _CellsPainter(
              // The track is see-through: show it on the board's surface.
              Color.alphaBlend(skin.ludoTrack, skin.surface.base),
              skin.ludoLine),
          child: child,
        ),
      ),
    );
  }
}

class _CellsPainter extends CustomPainter {
  final Color fill;
  final Color line;

  _CellsPainter(this.fill, this.line);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = fill);
    final paint = Paint()
      ..color = line
      ..strokeWidth = 1;
    for (var i = 1; i < 3; i++) {
      final x = size.width * i / 3, y = size.height * i / 3;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _CellsPainter old) =>
      old.fill != fill || old.line != line;
}

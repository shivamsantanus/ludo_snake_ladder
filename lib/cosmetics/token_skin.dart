import 'package:flutter/material.dart';

/// Which board a token is drawn on. Styles may size details differently on the
/// small Snakes & Ladders cells.
enum TokenBoard { ludo, snakes }

/// How a player's piece looks: the disc both game boards draw for a token.
///
/// A style only draws the still piece. Motion (the hop arc, the contact
/// shadow, the "ready to move" highlight) is added around it by the boards, so
/// every style gets the same feel.
///
/// Never use a blurred shadow or mask filter in [buildDisc]: tokens glide via
/// `AnimatedPositioned`, and a blurred sublayer can get raster-cached and left
/// behind as a ghost at the old cell.
@immutable
abstract class TokenStyle {
  const TokenStyle();

  /// The piece in [color], [size] across, for [board].
  Widget buildDisc(Color color, double size, TokenBoard board);

  /// The F12 glossy disc with a white rim and a white star.
  static const TokenStyle classic = _ClassicTokenStyle();
}

class _ClassicTokenStyle extends TokenStyle {
  const _ClassicTokenStyle();

  @override
  Widget buildDisc(Color color, double size, TokenBoard board) {
    switch (board) {
      case TokenBoard.ludo:
        return SizedBox(
          width: size,
          height: size,
          child: Container(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(-0.35, -0.4),
                radius: 0.95,
                colors: [
                  Color.lerp(color, Colors.white, 0.55)!,
                  color,
                  Color.lerp(color, Colors.black, 0.3)!,
                ],
                stops: const [0.0, 0.55, 1.0],
              ),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: size * 0.06),
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.star_rounded,
              color: Colors.white,
              size: size * 0.58,
            ),
          ),
        );
      case TokenBoard.snakes:
        // Fills the box it's given (the board sizes it to [size]).
        return Container(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(-0.35, -0.4),
              radius: 0.95,
              colors: [
                Color.lerp(color, Colors.white, 0.5)!,
                color,
                Color.lerp(color, Colors.black, 0.25)!,
              ],
              stops: const [0.0, 0.55, 1.0],
            ),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
          ),
          foregroundDecoration: BoxDecoration(
            shape: BoxShape.circle,
            border:
                Border.all(color: Colors.black.withValues(alpha: 0.25), width: 1),
          ),
          alignment: Alignment.center,
          child: Icon(
            Icons.star_rounded,
            color: Colors.white,
            size: size * 0.6,
          ),
        );
    }
  }
}

/// How a Ludo token that can move this turn is marked. Each one loops while
/// the token is movable and eases in when it becomes movable.
enum TokenHighlight {
  /// The token rises and bobs above a landing ring (F12's look).
  lift(Duration(milliseconds: 900), reverse: true),

  /// A dashed ring spins slowly round the token (the pre-F12 look).
  dashed(Duration(milliseconds: 3200)),

  /// A soft halo in the player's colour breathes in and out.
  glow(Duration(milliseconds: 1200), reverse: true),

  /// One bright arc sweeps round a faint track.
  sweep(Duration(milliseconds: 1100)),

  /// Rings ripple out from the token and fade.
  ping(Duration(milliseconds: 1600)),

  /// An arrow bounces above the token.
  pointer(Duration(milliseconds: 650), reverse: true);

  const TokenHighlight(this.period, {this.reverse = false});

  /// One loop of the animation (one way, for a [reverse] loop).
  final Duration period;

  /// Whether the loop runs back and forth rather than round and round.
  final bool reverse;
}

/// The equipped token look, carried on the app theme next to the board skin
/// (read with `context.tokenSkin`).
@immutable
class TokenSkin extends ThemeExtension<TokenSkin> {
  final TokenStyle style;
  final TokenHighlight highlight;

  const TokenSkin({
    this.style = TokenStyle.classic,
    this.highlight = TokenHighlight.lift,
  });

  static const TokenSkin standard = TokenSkin();

  @override
  TokenSkin copyWith({TokenStyle? style, TokenHighlight? highlight}) =>
      TokenSkin(
        style: style ?? this.style,
        highlight: highlight ?? this.highlight,
      );

  /// Swaps the whole look at the halfway point; there's nothing to blend.
  @override
  TokenSkin lerp(TokenSkin? other, double t) =>
      other == null || t < 0.5 ? this : other;

  @override
  bool operator ==(Object other) =>
      other is TokenSkin &&
      other.style == style &&
      other.highlight == highlight;

  @override
  int get hashCode => Object.hash(style, highlight);
}

extension TokenSkinContext on BuildContext {
  /// The equipped token look; the standard one when the theme has none (bare
  /// test apps).
  TokenSkin get tokenSkin =>
      Theme.of(this).extension<TokenSkin>() ?? TokenSkin.standard;
}

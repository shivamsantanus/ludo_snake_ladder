import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'ludo_medal.dart';

/// One corner card on the Ludo screen (F12): the seat's avatar, name and
/// "tokens home" dots. The card of the player whose turn it is widens (the
/// screen gives it more of the row), tints in the player's colour, swaps the
/// dots for a status line ("Your roll", "Pick a token", …) and holds the die.
///
/// While that player's idle timer runs, the card's border is the timer (T2):
/// a faint track with a solid stroke that runs down clockwise from top-centre,
/// orange under half, red under a quarter, and pulsing over the last seconds
/// so it stays visible even on the red player's red card.
///
/// A player who has finished (F16, [place] set) shows a numbered medal in
/// place of the avatar and "1st place" under the name, on a card lightly
/// tinted in the medal's colour.
///
/// Online (F15), a seat whose device is away shows [away] ("Away · 1:45",
/// counting down) in place of its dots or status, and a seat that was away
/// too long and is out of the match ([hasLeft]) shows "Left" on a faded card
/// with no token dots.
///
/// The card grows with the room the screen has (F17), from [minHeight] up
/// to [maxHeight]. From [richFrom] up it shows the "rich" row in place of
/// the home dots: four token slots (filled = home, ring = on the board,
/// faint = in the yard) and a captures tag.
///
/// Snakes & Ladders uses the same card (F19) with [idleLine] ("Square 41")
/// for the dots and [richRow] (a progress bar) for the slots.
class LudoPlayerCard extends StatelessWidget {
  /// The least a card takes (a short screen), and the default.
  static const double minHeight = 68;

  /// The most a card grows on a tall screen.
  static const double maxHeight = 96;

  /// From this height up the card shows its rich row.
  static const double richFrom = 84;

  /// Edge length of the die inside the active card, compact and rich.
  static const double dieSize = 38;
  static const double richDieSize = 46;

  /// The die's size in a card [cardHeight] tall.
  static double dieSizeFor(double cardHeight) =>
      cardHeight >= richFrom ? richDieSize : dieSize;

  static const double _radius = 18;

  final String name;
  final bool isBot;
  final Color color;

  /// Whose turn it is: tinted, status line, die, edge timer.
  final bool active;

  /// Left-column cards put the die on their right (toward the board's centre
  /// line); right-column cards mirror the whole row.
  final bool dieOnRight;

  /// How many of this player's tokens are home (0–4), shown as dots.
  final int tokensHome;

  /// How many are out on the board (0–4); the rich row's ringed slots.
  final int tokensInPlay;

  /// Opponent tokens this player has sent back to the yard; the rich row's
  /// tag.
  final int captures;

  /// The card's height, [minHeight]–[maxHeight]; from [richFrom] it's rich.
  final double height;

  /// The active card's status line; ignored on an inactive card.
  final String? status;

  /// Show the gold "Again!" tag (the player just rolled a 6).
  final bool showAgain;

  /// The shared die, given only to the active card.
  final Widget? die;

  /// Fraction of the idle time left (1 → 0), or null when no timer runs. Null
  /// here (a bot, or another device's player) means a plain solid border.
  final ValueListenable<double?>? timer;

  /// The full length of the running timer, for the last-seconds pulse.
  final Duration timerTotal;

  /// This player's place (1 = first) once they have finished; null while
  /// they are still playing.
  final int? place;

  /// Online: the away countdown line ("Away · 1:45"), or null.
  final String? away;

  /// Online: this seat was removed for being away too long.
  final bool hasLeft;

  /// Snakes & Ladders (F19): a line shown where an idle Ludo card has its
  /// home dots ("Square 41", "At start"), at every height.
  final String? idleLine;

  /// Snakes & Ladders (F19): the rich row, in place of Ludo's token slots
  /// (a progress bar).
  final Widget? richRow;

  const LudoPlayerCard({
    super.key,
    required this.name,
    required this.isBot,
    required this.color,
    required this.active,
    required this.dieOnRight,
    required this.tokensHome,
    this.tokensInPlay = 0,
    this.captures = 0,
    this.height = minHeight,
    this.status,
    this.showAgain = false,
    this.die,
    this.timer,
    this.timerTotal = const Duration(seconds: 10),
    this.place,
    this.away,
    this.hasLeft = false,
    this.idleLine,
    this.richRow,
  });

  static Color _deep(Color c, double t) => Color.lerp(c, Colors.black, t)!;
  static Color _light(Color c, double t) => Color.lerp(c, Colors.white, t)!;

  bool get _rich => height >= richFrom;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final c = color;
    final rich = _rich;
    final avatarSize = rich ? 44.0 : 38.0;

    final place = this.place;
    final medal = place == null ? null : PlaceMedal.metal(place);
    final avatar = place != null
        ? PlaceMedal(
            key: const ValueKey('ludo-card-medal'),
            place: place,
            size: avatarSize)
        : Container(
            width: avatarSize,
            height: avatarSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_light(c, 0.15), _deep(c, 0.15)],
              ),
              border: Border.all(color: Colors.white, width: 2),
            ),
            alignment: Alignment.center,
            child: isBot
                ? const Icon(Icons.smart_toy_rounded,
                    color: Colors.white, size: 20)
                : Text(
                    name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                    ),
                  ),
          );

    final align =
        dieOnRight ? CrossAxisAlignment.start : CrossAxisAlignment.end;
    final textAlign = dieOnRight ? TextAlign.left : TextAlign.right;
    final line = status;
    final info = Expanded(
      child: Column(
        crossAxisAlignment: align,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            name,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            textAlign: textAlign,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: rich ? 16 : 15,
              color: palette.ink,
            ),
          ),
          SizedBox(height: rich ? 5 : 4),
          if (hasLeft)
            Text(
              'Left',
              key: const ValueKey('ludo-card-left'),
              maxLines: 1,
              textAlign: textAlign,
              style: TextStyle(
                fontSize: rich ? 12.5 : 11.5,
                fontWeight: FontWeight.w800,
                color: palette.inkSoft,
              ),
            )
          else if (away != null)
            Text(
              away!,
              key: const ValueKey('ludo-card-away'),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              textAlign: textAlign,
              style: TextStyle(
                fontSize: rich ? 12.5 : 11.5,
                fontWeight: FontWeight.w800,
                color: dark ? const Color(0xFFFFB74D) : const Color(0xFFB45309),
              ),
            )
          else if (place != null)
            // Shrinks a little on a narrow card instead of cutting the word.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${PlaceMedal.ordinal(place)} place',
                key: const ValueKey('ludo-card-place'),
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontSize: rich ? 12.5 : 11.5,
                  fontWeight: FontWeight.w800,
                  color: dark
                      ? _light(medal!, 0.2)
                      : Color.lerp(medal, Colors.black, 0.35),
                ),
              ),
            )
          else if (active && line != null)
            Text(
              line,
              key: const ValueKey('ludo-card-status'),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              textAlign: textAlign,
              style: TextStyle(
                fontSize: rich ? 12.5 : 11.5,
                fontWeight: FontWeight.w700,
                // Legible on the tinted card in both themes (yellow included).
                color: dark ? _light(c, 0.25) : _deep(c, 0.3),
              ),
            )
          else if (idleLine != null)
            // Shrinks a little on a narrow card instead of cutting "Square 81".
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                idleLine!,
                key: const ValueKey('ludo-card-idle'),
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontSize: rich ? 12.5 : 11.5,
                  fontWeight: FontWeight.w700,
                  color: palette.inkSoft,
                ),
              ),
            )
          else if (!rich)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 4; i++)
                    Container(
                      width: 9,
                      height: 9,
                      margin: EdgeInsets.only(
                        right: dieOnRight ? 3 : 0,
                        left: dieOnRight ? 0 : 3,
                      ),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < tokensHome ? c : c.withValues(alpha: 0.18),
                      ),
                    ),
                ],
              ),
            ),
          if (rich && !hasLeft) ...[
            SizedBox(height: richRow != null ? 7 : 6),
            richRow ?? _slots(palette),
          ],
        ],
      ),
    );

    final box = dieSizeFor(height) + 14;
    final children = <Widget>[
      avatar,
      const SizedBox(width: 10),
      info,
      if (die != null)
        SizedBox(width: box, height: box, child: Center(child: die)),
    ];

    Widget card = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: active
            ? Color.lerp(palette.surface, c, 0.14)
            : medal != null
                ? Color.lerp(palette.surface, medal, 0.12)
                : palette.surface,
        borderRadius: BorderRadius.circular(_radius),
        // The active card's border is painted by [_CardEdgePainter].
        border: active
            ? null
            : medal != null
                ? Border.all(color: medal, width: 1.5)
                : Border.all(color: palette.surfaceLine),
        boxShadow: [
          BoxShadow(
            color: active ? c.withValues(alpha: 0.35) : const Color(0x143A342B),
            blurRadius: active ? 16 : 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Opacity(
        opacity: hasLeft
            ? 0.45
            : active || place != null
                ? 1
                : 0.85,
        child: Row(
          children: dieOnRight ? children : children.reversed.toList(),
        ),
      ),
    );

    if (active) {
      card = CustomPaint(
        foregroundPainter: _CardEdgePainter(
          color: c,
          timer: timer,
          total: timerTotal,
          contrast: palette.ink,
        ),
        child: card,
      );
    }

    if (active && showAgain) {
      card = Stack(
        clipBehavior: Clip.none,
        children: [
          card,
          Positioned(
            top: -10,
            right: dieOnRight ? 12 : null,
            left: dieOnRight ? null : 12,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeOutBack,
              builder: (context, t, child) =>
                  Transform.scale(scale: t, child: child),
              child: Container(
                key: const ValueKey('ludo-card-again'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF2B705),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: const Text(
                  'Again!',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }
    return card;
  }

  /// The rich row: one slot per token (filled with a tick = home, ringed =
  /// on the board, faint = in the yard), then the captures tag. Mirrored on
  /// the right-hand cards, like the rest of the row.
  Widget _slots(AppPalette palette) {
    final c = color;
    final home = tokensHome.clamp(0, 4);
    final out = tokensInPlay.clamp(0, 4 - home);
    final items = <Widget>[
      for (var i = 0; i < 4; i++)
        Container(
          width: 13,
          height: 13,
          margin: const EdgeInsets.symmetric(horizontal: 1.5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: i < home
                ? c
                : i < home + out
                    ? c.withValues(alpha: 0.22)
                    : null,
            border: Border.all(
              color: i < home + out ? c : c.withValues(alpha: 0.35),
              width: i >= home && i < home + out ? 1.8 : 1.2,
            ),
          ),
          child: i < home
              ? const Icon(Icons.check_rounded, size: 9, color: Colors.white)
              : null,
        ),
    ];
    final tag = Container(
      key: const ValueKey('ludo-card-captures'),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: palette.ink.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.bolt_rounded, size: 11, color: palette.inkSoft),
          Text(
            '$captures',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: palette.inkSoft,
            ),
          ),
        ],
      ),
    );
    final row = [...items, const SizedBox(width: 4), tag];
    return FittedBox(
      key: const ValueKey('ludo-card-slots'),
      fit: BoxFit.scaleDown,
      alignment: dieOnRight ? Alignment.centerLeft : Alignment.centerRight,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: dieOnRight ? row : row.reversed.toList(),
      ),
    );
  }
}

/// The active card's border. With no [timer] value it is a solid ring in the
/// player's colour. While the timer runs it is a faint track plus a stroke that
/// runs down clockwise from top-centre, coloured by urgency, and pulsing (wider,
/// shifted toward [contrast], with a soft halo) in the last 3 seconds.
class _CardEdgePainter extends CustomPainter {
  final Color color;
  final ValueListenable<double?>? timer;
  final Duration total;
  final Color contrast;

  _CardEdgePainter({
    required this.color,
    required this.timer,
    required this.total,
    required this.contrast,
  }) : super(repaint: timer);

  static const double _inset = 1.25;
  static const double _r = LudoPlayerCard._radius;
  static const Color _orange = Color(0xFFFB8C00);
  static const Color _red = Color(0xFFD32F2F);

  /// The card outline, starting at top-centre and running clockwise, so a
  /// partial extract reads like a clock hand.
  Path _outline(Size size) {
    final w = size.width, h = size.height;
    const i = _inset;
    const corner = Radius.circular(_r - i);
    return Path()
      ..moveTo(w / 2, i)
      ..lineTo(w - _r, i)
      ..arcToPoint(Offset(w - i, _r), radius: corner)
      ..lineTo(w - i, h - _r)
      ..arcToPoint(Offset(w - _r, h - i), radius: corner)
      ..lineTo(_r, h - i)
      ..arcToPoint(Offset(i, h - _r), radius: corner)
      ..lineTo(i, _r)
      ..arcToPoint(const Offset(_r, i), radius: corner)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final outline = _outline(size);
    final left = timer?.value;
    if (left == null) {
      canvas.drawPath(
        outline,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = color,
      );
      return;
    }

    // Track: the whole outline, faint.
    canvas.drawPath(
      outline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = color.withValues(alpha: 0.22),
    );

    final urgency = left > 0.5 ? color : (left > 0.25 ? _orange : _red);
    // Last-seconds pulse at 2 Hz, starting smoothly from rest at 3 s.
    final secondsLeft = left * total.inMilliseconds / 1000;
    final pulse = secondsLeft < 3
        ? 0.5 - 0.5 * math.cos(2 * math.pi * 2 * secondsLeft)
        : 0.0;
    final stroke = Color.lerp(urgency, contrast, 0.45 * pulse)!;

    final metric = outline.computeMetrics().first;
    final run = metric.extractPath(0, metric.length * left.clamp(0.0, 1.0));
    if (pulse > 0) {
      canvas.drawPath(
        run,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..strokeCap = StrokeCap.round
          ..color = urgency.withValues(alpha: 0.35 * pulse)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
    }
    canvas.drawPath(
      run,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5 + 2 * pulse
        ..strokeCap = StrokeCap.round
        ..color = stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _CardEdgePainter old) =>
      old.color != color ||
      old.timer != timer ||
      old.total != total ||
      old.contrast != contrast;
}

/// Two player cards side by side (Ludo and Snakes & Ladders). The active card gets the larger share (3:2)
/// and the split animates as the turn moves, so the die never feels cramped.
class PlayerCardRow extends StatelessWidget {
  final Widget left;
  final Widget right;
  final int leftFlex;
  final int rightFlex;

  const PlayerCardRow({
    super.key,
    required this.left,
    required this.right,
    required this.leftFlex,
    required this.rightFlex,
  });

  static const double _gap = 10;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final share = (box.maxWidth - _gap) * leftFlex / (leftFlex + rightFlex);
        return Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              width: share,
              child: left,
            ),
            const SizedBox(width: _gap),
            Expanded(child: right),
          ],
        );
      },
    );
  }
}

import 'package:flutter/material.dart';

import '../core/emotes.dart';
import '../core/online/emote_feed.dart';
import '../theme/app_theme.dart';

/// Quick emotes on screen (F5, user's picks): a button in the game header
/// opens [EmoteTray] under it; what anyone sends shows as an [EmoteBubble]
/// on their player card, through [EmoteAnchor].

/// Opens [EmoteTray] hanging under [anchor] (the header's emote button),
/// centred on the screen, over a faint scrim. One tap sends and closes it; a
/// tap outside just closes it.
Future<void> showEmoteTray(BuildContext anchor, ValueChanged<Emote> onPick) {
  final navigator = Navigator.of(anchor);
  final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
  final button = anchor.findRenderObject()! as RenderBox;
  final bottom = button
      .localToGlobal(button.size.bottomCenter(Offset.zero), ancestor: overlay)
      .dy;
  final themes = InheritedTheme.capture(from: anchor, to: navigator.context);
  return showGeneralDialog<void>(
    context: anchor,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(anchor).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.12),
    transitionDuration: const Duration(milliseconds: 160),
    pageBuilder: (context, _, __) => themes.wrap(
      Stack(
        children: [
          Positioned(
            top: bottom + 4,
            left: 12,
            right: 12,
            child: Center(
              child: EmoteTray(
                onPick: (emote) {
                  Navigator.of(context).pop();
                  onPick(emote);
                },
              ),
            ),
          ),
        ],
      ),
    ),
    transitionBuilder: (context, animation, _, child) {
      final curved =
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween(begin: 0.94, end: 1.0).animate(curved),
          alignment: Alignment.topCenter,
          child: child,
        ),
      );
    },
  );
}

/// The picker: the six emoji in a row, the four phrases under them.
class EmoteTray extends StatelessWidget {
  final ValueChanged<Emote> onPick;

  static const double width = 318;

  const EmoteTray({super.key, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final emoji = [
      for (final e in Emote.values)
        if (!e.phrase) e
    ];
    final phrases = [
      for (final e in Emote.values)
        if (e.phrase) e
    ];
    return Container(
      key: const ValueKey('emote-tray'),
      constraints: const BoxConstraints(maxWidth: width),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: palette.surfaceLine),
        boxShadow: const [
          BoxShadow(
              color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 6)),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final e in emoji)
                  _Key(
                    emote: e,
                    onTap: () => onPick(e),
                    child: Text(e.text,
                        style: const TextStyle(fontSize: 26, height: 1.15)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                for (final e in phrases)
                  _Key(
                    emote: e,
                    onTap: () => onPick(e),
                    phrase: true,
                    child: Text(
                      e.text,
                      style: TextStyle(
                        fontFamily: AppTextStyles.fontFamily,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: palette.ink,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Key extends StatelessWidget {
  final Emote emote;
  final VoidCallback onTap;
  final bool phrase;
  final Widget child;

  const _Key({
    required this.emote,
    required this.onTap,
    required this.child,
    this.phrase = false,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(phrase ? 18 : 12);
    return Material(
      color: context.palette.paperDeep.withValues(alpha: 0.6),
      borderRadius: radius,
      child: InkWell(
        key: ValueKey('emote-${emote.id}'),
        borderRadius: radius,
        onTap: onTap,
        // No alignment on a phrase: an aligned Container fills the width.
        child: Container(
          constraints: phrase
              ? null
              : const BoxConstraints.tightFor(width: 44, height: 44),
          padding: phrase
              ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
              : null,
          alignment: phrase ? null : Alignment.center,
          child: child,
        ),
      ),
    );
  }
}

/// Wraps a player card: while [shown] is set, an [EmoteBubble] hangs off the
/// card, on top of everything (an overlay that follows the card). A card in
/// a bottom [corner] gets it above, a top one below, toward the board; it
/// lines up with the card's outer edge.
class EmoteAnchor extends StatefulWidget {
  final ShownEmote? shown;
  final Alignment corner;
  final Color color;
  final Widget child;

  const EmoteAnchor({
    super.key,
    required this.shown,
    required this.corner,
    required this.color,
    required this.child,
  });

  @override
  State<EmoteAnchor> createState() => _EmoteAnchorState();
}

class _EmoteAnchorState extends State<EmoteAnchor> {
  final _link = LayerLink();
  final _portal = OverlayPortalController();

  @override
  void initState() {
    super.initState();
    // Up for the card's whole life, drawing nothing until there's an emote:
    // the portal can't be shown or hidden during a build. After this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _portal.show();
    });
  }

  @override
  Widget build(BuildContext context) {
    final below = widget.corner.y < 0; // a top card: toward the board
    final left = widget.corner.x < 0;
    final cardEdge = below
        ? (left ? Alignment.bottomLeft : Alignment.bottomRight)
        : (left ? Alignment.topLeft : Alignment.topRight);
    final bubbleEdge = below
        ? (left ? Alignment.topLeft : Alignment.topRight)
        : (left ? Alignment.bottomLeft : Alignment.bottomRight);
    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (context) {
          final shown = widget.shown;
          if (shown == null) return const SizedBox.shrink();
          // The overlay hands its child the whole screen; the Align lets the
          // follower take the bubble's own size, which its anchors work from.
          return Align(
            alignment: Alignment.topLeft,
            child: CompositedTransformFollower(
              link: _link,
              showWhenUnlinked: false,
              targetAnchor: cardEdge,
              followerAnchor: bubbleEdge,
              offset: Offset(left ? 8 : -8, below ? -6 : 6),
              child: IgnorePointer(
                child: EmoteBubble(
                  key: ValueKey(shown.serial),
                  emote: shown.emote,
                  color: widget.color,
                  tailUp: below,
                  tailLeft: left,
                ),
              ),
            ),
          );
        },
        child: widget.child,
      ),
    );
  }
}

/// A speech bubble holding one emote, edged in the sender's [color], its
/// tail toward their card. Pops in, then fades out near the end of its
/// time on screen.
class EmoteBubble extends StatefulWidget {
  final Emote emote;
  final Color color;
  final bool tailUp;
  final bool tailLeft;

  /// How long it is on screen; it fades over the last part of it. Matches
  /// `EmoteFeed.showFor`.
  final Duration life;

  const EmoteBubble({
    super.key,
    required this.emote,
    required this.color,
    this.tailUp = false,
    this.tailLeft = true,
    this.life = const Duration(milliseconds: 2500),
  });

  @override
  State<EmoteBubble> createState() => _EmoteBubbleState();
}

class _EmoteBubbleState extends State<EmoteBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.life)..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final popIn = CurvedAnimation(
        parent: _c, curve: const Interval(0, 0.1, curve: Curves.easeOutBack));
    final fade = Tween(begin: 1.0, end: 0.0)
        .animate(CurvedAnimation(parent: _c, curve: const Interval(0.82, 1)));
    final content = widget.emote.phrase
        ? Text(
            widget.emote.text,
            style: TextStyle(
              fontFamily: AppTextStyles.fontFamily,
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: palette.ink,
            ),
          )
        : Text(widget.emote.text,
            style: const TextStyle(fontSize: 30, height: 1.15));
    return FadeTransition(
      opacity: fade,
      child: ScaleTransition(
        scale: popIn,
        alignment: widget.tailUp
            ? (widget.tailLeft ? Alignment.topLeft : Alignment.topRight)
            : (widget.tailLeft ? Alignment.bottomLeft : Alignment.bottomRight),
        child: CustomPaint(
          key: const ValueKey('emote-bubble'),
          painter: _BubblePainter(
            fill: palette.surface,
            edge: widget.color,
            tailUp: widget.tailUp,
            tailLeft: widget.tailLeft,
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
                12, widget.tailUp ? 15 : 7, 12, widget.tailUp ? 7 : 15),
            child: content,
          ),
        ),
      ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  final Color fill;
  final Color edge;
  final bool tailUp;
  final bool tailLeft;

  _BubblePainter({
    required this.fill,
    required this.edge,
    required this.tailUp,
    required this.tailLeft,
  });

  static const double tail = 8;

  @override
  void paint(Canvas canvas, Size size) {
    final body = tailUp
        ? Rect.fromLTRB(0, tail, size.width, size.height)
        : Rect.fromLTRB(0, 0, size.width, size.height - tail);
    // The tail sits 18 px in from the card's side.
    final x = tailLeft ? 18.0 : size.width - 32.0;
    final baseY = tailUp ? tail + 1 : size.height - tail - 1;
    final tipY = tailUp ? 0.0 : size.height;
    final tipX = tailLeft ? x + 2 : x + 12;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(body, const Radius.circular(16)))
      ..addPolygon(
          [Offset(x, baseY), Offset(tipX, tipY), Offset(x + 14, baseY)], true);
    canvas.drawShadow(path, Colors.black, 4, false);
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = edge,
    );
  }

  @override
  bool shouldRepaint(_BubblePainter old) =>
      old.fill != fill ||
      old.edge != edge ||
      old.tailUp != tailUp ||
      old.tailLeft != tailLeft;
}

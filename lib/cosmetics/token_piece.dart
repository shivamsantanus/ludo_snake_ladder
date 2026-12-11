import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../theme/board_skin.dart';
import 'token_skin.dart';

/// A Ludo token: the disc from the equipped [TokenStyle], a soft contact
/// shadow, the equipped "ready to move" [TokenHighlight] while [movable], and
/// the [pose] the board's motion gives it this frame (F14: hop height, leap
/// scale, landing squash, knock-out spin and shake).
///
/// [discSize] is the diameter of the disc. The widget's box may be larger (the
/// board reserves a margin round a movable token for its highlight); the disc
/// is always centred and never shrinks when the token becomes movable.
///
/// [style] / [highlight] override the theme's `context.tokenSkin`, and [skin]
/// the board it sits on (`context.boardSkin`), for previews. The highlight's
/// strokes use a deep shade of the token's colour on a light track and a light
/// shade on a dark one (Neon, Classic Night), so they stay visible.
///
/// Everything here is solid strokes and gradient fills, never a blur: a
/// blurred sublayer on a widget that glides across the board can get
/// raster-cached and stranded as a ghost at the token's old cell.
class TokenPiece extends StatefulWidget {
  final Color color;
  final double discSize;
  final bool movable;

  /// Where the board's motion holds the disc right now; [TokenPose.rest] when
  /// it sits on its cell.
  final TokenPose pose;
  final VoidCallback? onTap;

  /// Limits the tap to a circle of this radius round the box's centre (the
  /// board's fanned tokens, F16, whose highlight margins overlap their
  /// neighbours' discs). Null = the whole box takes the tap.
  final double? tapRadius;
  final TokenStyle? style;
  final TokenHighlight? highlight;
  final BoardSkin? skin;

  const TokenPiece({
    super.key,
    required this.color,
    required this.discSize,
    this.movable = false,
    this.pose = TokenPose.rest,
    this.onTap,
    this.tapRadius,
    this.style,
    this.highlight,
    this.skin,
  });

  /// The highlight's stroke colour for a token of [color] on [track].
  static Color inkFor(Color color, Color track) =>
      track.computeLuminance() < 0.2
          ? Color.lerp(color, Colors.white, 0.35)!
          : Color.lerp(color, Colors.black, 0.35)!;

  @override
  State<TokenPiece> createState() => _TokenPieceState();
}

/// How the board's motion holds a token this frame (F14), on top of where it
/// stands: [lift] in disc sizes above its cell, [scale], [squash] (0..1, a
/// landing's wider-flatter squash), [turn] in radians and a sideways [shake]
/// in disc sizes.
@immutable
class TokenPose {
  final double lift;
  final double scale;
  final double squash;
  final double turn;
  final double shake;

  const TokenPose({
    this.lift = 0,
    this.scale = 1,
    this.squash = 0,
    this.turn = 0,
    this.shake = 0,
  });

  static const TokenPose rest = TokenPose();

  @override
  bool operator ==(Object other) =>
      other is TokenPose &&
      other.lift == lift &&
      other.scale == scale &&
      other.squash == squash &&
      other.turn == turn &&
      other.shake == shake;

  @override
  int get hashCode => Object.hash(lift, scale, squash, turn, shake);
}

class _TokenPieceState extends State<TokenPiece> with TickerProviderStateMixin {
  // The highlight's loop while the token is movable (Lift's bob, the dashed
  // ring's spin, the glow's breath, ...).
  late final AnimationController _loop;
  // Eases the highlight in when the token becomes movable.
  late final AnimationController _enter;

  TokenHighlight? _running;

  @override
  void initState() {
    super.initState();
    // Created eagerly (not lazily) so dispose() never triggers their first
    // access: instantiating a controller during teardown looks up a
    // deactivated ancestor and throws.
    _loop = AnimationController(vsync: this);
    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    if (widget.movable) {
      _enter.value = 1; // already movable on first build: no flourish
    }
  }

  TokenHighlight get _highlight =>
      widget.highlight ?? context.tokenSkin.highlight;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncLoop(); // the equipped highlight may have changed
  }

  @override
  void didUpdateWidget(covariant TokenPiece old) {
    super.didUpdateWidget(old);
    if (widget.movable && !old.movable) {
      _enter.forward(from: 0); // just became ready: the highlight arrives
    } else if (!widget.movable && old.movable) {
      _stopLoop();
      _enter.value = 0; // chosen (or turn over): settle straight back
    }
    _syncLoop();
  }

  /// Runs the highlight's loop while movable, restarting it if the equipped
  /// highlight changed.
  void _syncLoop() {
    if (!widget.movable) return;
    final highlight = _highlight;
    if (_running == highlight && _loop.isAnimating) return;
    _running = highlight;
    _loop
      ..stop()
      ..duration = highlight.period
      ..value = 0;
    _loop.repeat(reverse: highlight.reverse);
  }

  void _stopLoop() {
    _running = null;
    _loop
      ..stop()
      ..value = 0;
  }

  @override
  void dispose() {
    _loop.dispose();
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.style ?? context.tokenSkin.style;
    final highlight = _highlight;
    final discSize = widget.discSize;
    final color = widget.color;
    final ink = TokenPiece.inkFor(
        color, (widget.skin ?? context.boardSkin).ludoTrack);
    final pose = widget.pose;
    final disc = _posed(style.buildDisc(color, discSize, TokenBoard.ludo));
    // Shadow fade: fully shrunk from half a disc of height up.
    final h = (pose.lift / 0.5).clamp(0.0, 1.0);

    final tapRadius = widget.tapRadius;
    final piece = GestureDetector(
      onTap: widget.onTap,
      // The whole box (highlight margin included) takes the tap, not just the
      // disc — unless [tapRadius] limits it.
      behavior: HitTestBehavior.opaque,
      child: AnimatedBuilder(
        animation: Listenable.merge([_loop, _enter]),
        builder: (context, child) {
          final enter =
              widget.movable ? Curves.easeOut.transform(_enter.value) : 0.0;
          if (highlight == TokenHighlight.lift) {
            return _lift(child!, h, pose.lift, enter, ink);
          }
          final t = _loop.value;
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              if (enter > 0)
                Positioned.fill(
                  child: CustomPaint(
                    painter: _HighlightPainter(highlight, color, ink, discSize,
                        t: t, enter: enter, behind: true),
                  ),
                ),
              _contactShadow(discSize, h, 1),
              Transform.translate(
                offset: Offset(0, -discSize * pose.lift),
                child: child,
              ),
              if (enter > 0)
                Positioned.fill(
                  child: CustomPaint(
                    painter: _HighlightPainter(highlight, color, ink, discSize,
                        t: t, enter: enter, behind: false),
                  ),
                ),
            ],
          );
        },
        child: disc,
      ),
    );
    return tapRadius == null
        ? piece
        : _CircleHit(radius: tapRadius, child: piece);
  }

  /// The disc in the board's [TokenPose]: shaken sideways, scaled (a squash
  /// widens and flattens it from the bottom) and turned.
  Widget _posed(Widget disc) {
    final p = widget.pose;
    if (p == TokenPose.rest) return disc;
    return Transform.translate(
      offset: Offset(p.shake * widget.discSize, 0),
      child: Transform.scale(
        alignment: Alignment.bottomCenter,
        scaleX: p.scale * (1 + 0.22 * p.squash),
        scaleY: p.scale * (1 - 0.26 * p.squash),
        child:
            p.turn == 0 ? disc : Transform.rotate(angle: p.turn, child: disc),
      ),
    );
  }

  /// Lift: the disc rises and bobs above a landing ring in its own colour.
  Widget _lift(Widget disc, double h, double lift, double enter, Color ink) {
    final discSize = widget.discSize;
    final bob = Curves.easeInOut.transform(_loop.value);
    // Hover height, in disc sizes: ~0.28 on average, bobbing ±0.04.
    final hover = enter * (0.24 + 0.08 * bob);
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        if (enter > 0)
          Positioned.fill(
            child: CustomPaint(
              painter: _LandingRingPainter(
                ink: ink,
                discSize: discSize,
                enter: enter,
                hover: hover,
              ),
            ),
          ),
        // Contact shadow; a hovering token leaves it to the landing ring's own
        // shadow.
        if (enter < 1) _contactShadow(discSize, h, 1 - enter),
        Transform.translate(
          offset: Offset(0, -discSize * (lift + hover)),
          child: disc,
        ),
      ],
    );
  }

  /// A soft radial-gradient ellipse under the disc that shrinks and fades as
  /// the disc lifts ([h]: 0 on the ground, 1 high up).
  static Widget _contactShadow(double discSize, double h, double fade) {
    return Transform.translate(
      offset: Offset(0, discSize * 0.44),
      child: Opacity(
        opacity: (1 - 0.5 * h) * fade,
        child: Transform.scale(
          scaleX: 1 - 0.28 * h,
          scaleY: 1 - 0.5 * h,
          child: SizedBox(
            width: discSize * 0.9,
            height: discSize * 0.34,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [Color(0x47000000), Color(0x00000000)],
                  stops: [0.1, 1.0],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The Lift highlight's ground: an oval landing ring in the token's deep
/// colour, with a soft shadow inside it that tightens as the disc rises.
class _LandingRingPainter extends CustomPainter {
  /// The ring's colour (see [TokenPiece.inkFor]).
  final Color ink;
  final double discSize;

  /// 0..1: how far the highlight has eased in.
  final double enter;

  /// Current hover height, in disc sizes.
  final double hover;

  _LandingRingPainter({
    required this.ink,
    required this.discSize,
    required this.enter,
    required this.hover,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final ground = size.center(Offset.zero) + Offset(0, discSize * 0.275);
    final grow = 0.85 + 0.15 * enter;
    canvas.drawOval(
      Rect.fromCenter(
        center: ground,
        width: discSize * 1.15 * grow,
        height: discSize * 0.42 * grow,
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = discSize * 0.07
        ..color = ink.withValues(alpha: 0.8 * enter),
    );
    // Higher hover → smaller, fainter shadow.
    final shadow = Rect.fromCenter(
      center: ground,
      width: discSize * 0.78 * (1.1 - hover),
      height: discSize * 0.26 * (1.1 - hover),
    );
    canvas.drawOval(
      shadow,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Color.fromRGBO(0, 0, 0, 0.38 * enter),
            const Color(0x00000000),
          ],
        ).createShader(shadow),
    );
  }

  @override
  bool shouldRepaint(covariant _LandingRingPainter old) =>
      old.ink != ink ||
      old.discSize != discSize ||
      old.enter != enter ||
      old.hover != hover;
}

/// Paints every highlight except Lift, either the part [behind] the disc or
/// the part in front of it. [t] is the loop's 0..1 value, [enter] how far the
/// highlight has eased in.
class _HighlightPainter extends CustomPainter {
  final TokenHighlight highlight;
  final Color color;

  /// Stroke colour (see [TokenPiece.inkFor]).
  final Color ink;
  final double disc;
  final double t;
  final double enter;
  final bool behind;

  _HighlightPainter(
    this.highlight,
    this.color,
    this.ink,
    this.disc, {
    required this.t,
    required this.enter,
    required this.behind,
  });

  static Color _light(Color c, double t) => Color.lerp(c, Colors.white, t)!;

  static Paint _stroke(Color color, double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..color = color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = disc / 2;
    final deep = ink;
    switch (highlight) {
      case TokenHighlight.lift:
        return; // drawn by the piece itself
      case TokenHighlight.dashed:
        if (behind) return;
        // Nine dashes just outside the disc, easing outward as they arrive.
        final sw = disc * 0.09;
        final ring = (r + sw * 0.9 + sw / 2) * (0.85 + 0.15 * enter);
        final paint = _stroke(deep.withValues(alpha: enter), sw);
        final rect = Rect.fromCircle(center: c, radius: ring);
        const n = 9, seg = 2 * math.pi / n;
        for (var i = 0; i < n; i++) {
          canvas.drawArc(
              rect, i * seg + t * 2 * math.pi, seg * 0.55, false, paint);
        }
      case TokenHighlight.glow:
        if (!behind) return;
        final breath = Curves.easeInOut.transform(t);
        final halo = r * (1.45 + 0.2 * breath) * (0.8 + 0.2 * enter);
        final rect = Rect.fromCircle(center: c, radius: halo);
        canvas.drawCircle(
          c,
          halo,
          Paint()
            ..shader = RadialGradient(
              colors: [
                _light(color, 0.2)
                    .withValues(alpha: enter * (0.55 + 0.35 * breath)),
                _light(color, 0.2).withValues(alpha: 0),
              ],
              stops: const [0.55, 1.0],
            ).createShader(rect),
        );
        canvas.drawCircle(c, r * 1.22,
            _stroke(Colors.white.withValues(alpha: enter), disc * 0.07));
      case TokenHighlight.sweep:
        if (behind) return;
        final sw = disc * 0.09;
        final ring = (r + sw * 1.4) * (0.85 + 0.15 * enter);
        canvas.drawCircle(
            c, ring, _stroke(color.withValues(alpha: 0.22 * enter), sw));
        final start = -math.pi / 2 + t * 2 * math.pi;
        const sweep = math.pi * 0.7;
        canvas.drawArc(Rect.fromCircle(center: c, radius: ring), start, sweep,
            false, _stroke(deep.withValues(alpha: enter), sw));
        // A bright head on the leading end.
        final a = start + sweep;
        canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * ring,
            sw * 0.9, Paint()..color = deep.withValues(alpha: enter));
      case TokenHighlight.ping:
        if (!behind) return;
        // A steady ring, plus two ripples spreading out from it and fading.
        canvas.drawCircle(c, r * 1.25,
            _stroke(deep.withValues(alpha: 0.85 * enter), disc * 0.08));
        for (var k = 0; k < 2; k++) {
          final p = (t + k / 2) % 1;
          canvas.drawCircle(
            c,
            r * (1.25 + 0.8 * p),
            _stroke(color.withValues(alpha: 0.55 * (1 - p) * enter),
                disc * 0.06 * (1 - 0.4 * p)),
          );
        }
      case TokenHighlight.pointer:
        if (behind) return;
        final bob = Curves.easeInOut.transform(t);
        // Drops in from a little higher as it arrives, then bounces.
        final tipY =
            c.dy - r * 1.18 - disc * (0.12 * bob + 0.25 * (1 - enter));
        final h = disc * 0.42, w = disc * 0.52;
        final path = Path()
          ..moveTo(c.dx, tipY)
          ..lineTo(c.dx - w / 2, tipY - h)
          ..lineTo(c.dx + w / 2, tipY - h)
          ..close();
        canvas.drawPath(path, Paint()..color = deep.withValues(alpha: enter));
        canvas.drawPath(
          path,
          _stroke(Colors.white.withValues(alpha: enter), disc * 0.06)
            ..strokeJoin = StrokeJoin.round,
        );
    }
  }

  @override
  bool shouldRepaint(covariant _HighlightPainter old) =>
      old.highlight != highlight ||
      old.color != color ||
      old.ink != ink ||
      old.disc != disc ||
      old.t != t ||
      old.enter != enter ||
      old.behind != behind;
}

/// Takes hits only within [radius] of its box's centre (see
/// [TokenPiece.tapRadius]).
class _CircleHit extends SingleChildRenderObjectWidget {
  final double radius;
  const _CircleHit({required this.radius, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCircleHit(radius);

  @override
  void updateRenderObject(BuildContext context, _RenderCircleHit renderObject) {
    renderObject.radius = radius;
  }
}

class _RenderCircleHit extends RenderProxyBox {
  _RenderCircleHit(this.radius);
  double radius;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if ((position - size.center(Offset.zero)).distance > radius) return false;
    return super.hitTest(result, position: position);
  }
}

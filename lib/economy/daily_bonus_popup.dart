import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../core/rewarded_ads.dart';
import '../theme/app_theme.dart';
import 'coin_widgets.dart';
import 'reward_rules.dart';
import 'rewarded_offers.dart';
import 'wallet_controller.dart';

/// Shows the daily bonus popup mid-screen (F11, user: "should be felt like
/// rewarding"): rays behind a big coin that drops in and flips, "+N" counting
/// up, the 7-day streak, and Collect. Collect sends coins flying to
/// [chipKey]'s widget (the home coin chip); [onLanded] fires as the first ones
/// arrive, so the chip can count up. Completes once the coins have landed.
///
/// The coins are already in the wallet ([WalletController.claimDaily] paid
/// them); this is only the show. With "reduce motion" the popup appears at
/// rest and Collect closes it at once.
///
/// [onDouble] (F7) puts a "Get 2×" button under Collect: it plays a
/// rewarded video that pays the bonus again, and the popup shows the doubled
/// amount when it returns [RewardedResult.rewarded]. Null hides the button.
Future<void> showDailyBonus(
  BuildContext context, {
  required DailyBonus bonus,
  GlobalKey? chipKey,
  VoidCallback? onLanded,
  Future<RewardedResult> Function()? onDouble,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.transparent,
    transitionDuration: Duration.zero,
    pageBuilder: (_, __, ___) => DailyBonusPopup(
      bonus: bonus,
      chipKey: chipKey,
      onLanded: onLanded,
      onDouble: onDouble,
    ),
  );
}

/// The popup's whole screen: scrim, card, flying coins. Pops its own route
/// when the coins have landed.
class DailyBonusPopup extends StatefulWidget {
  final DailyBonus bonus;
  final GlobalKey? chipKey;
  final VoidCallback? onLanded;
  final Future<RewardedResult> Function()? onDouble;

  const DailyBonusPopup({
    super.key,
    required this.bonus,
    this.chipKey,
    this.onLanded,
    this.onDouble,
  });

  @override
  State<DailyBonusPopup> createState() => _DailyBonusPopupState();
}

// Timeline, in seconds. The intro runs from the popup opening; the outro
// from the Collect tap.
const double _introEnd = 2.1;
const double _outFlyStart = 0.15;
const double _outFlyLen = 0.75;
const double _outLand = 0.6; // first coins reach the chip
const double _outEnd = 1.3;
const int _flyingCoins = 8;

/// 0 → 1 across [start, start + len].
double _seg(double t, double start, double len) =>
    ((t - start) / len).clamp(0.0, 1.0).toDouble();

class _DailyBonusPopupState extends State<DailyBonusPopup>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  bool _still = false;
  bool _decided = false;

  /// Ticker time, and time already run before the ticker last started.
  /// [_now] is seconds since the popup opened.
  double _t = 0;
  double _base = 0;
  double get _now => _base + _t;

  /// [_t] when Collect was tapped; null until then.
  double? _tapAt;
  bool _landed = false;
  bool _closed = false;

  /// F7: the bonus was paid twice; a video is up; no video could play.
  bool _doubled = false;
  bool _doubling = false;
  bool _unavailable = false;

  // Where the coins fly from and to, fixed at the tap.
  Offset _from = Offset.zero;
  Offset _to = Offset.zero;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_decided) return;
    _decided = true;
    _still = MediaQuery.disableAnimationsOf(context);
    if (_still) {
      _base = _introEnd;
    } else {
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _tick(Duration elapsed) {
    setState(() => _t = elapsed.inMicroseconds / 1e6);
    final tap = _tapAt;
    if (tap == null) return;
    final out = _now - tap;
    if (!_landed && out >= _outLand) _land();
    if (out >= _outEnd) _close();
  }

  void _land() {
    if (_landed) return;
    _landed = true;
    widget.onLanded?.call();
  }

  void _close() {
    if (_closed) return;
    _closed = true;
    _ticker.stop();
    Navigator.of(context).pop();
  }

  Future<void> _double() async {
    final onDouble = widget.onDouble;
    if (onDouble == null || _doubled || _doubling || _tapAt != null) return;
    setState(() {
      _doubling = true;
      _unavailable = false;
    });
    final result = await onDouble();
    if (!mounted) return;
    setState(() {
      _doubling = false;
      _doubled = result == RewardedResult.rewarded;
      _unavailable = result == RewardedResult.unavailable;
    });
  }

  void _collect() {
    if (_tapAt != null || _doubling) return;
    HapticFeedback.lightImpact();
    if (_still) {
      _tapAt = _now;
      _land();
      _close();
      return;
    }
    final size = MediaQuery.sizeOf(context);
    _from = Offset(size.width / 2, size.height / 2 + 40);
    _to = _chipCentre() ??
        Offset(30, MediaQuery.paddingOf(context).top + 26);
    // A tap before the intro finished skips the rest of it.
    if (_now < _introEnd) {
      _ticker.stop();
      _base = _introEnd;
      _t = 0;
      _ticker.start();
    }
    setState(() => _tapAt = _now);
  }

  Offset? _chipCentre() {
    final box =
        widget.chipKey?.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    final mine = context.findRenderObject() as RenderBox?;
    final centre = box.localToGlobal(box.size.center(Offset.zero));
    return mine == null ? centre : mine.globalToLocal(centre);
  }

  @override
  Widget build(BuildContext context) {
    final t = _now;
    final tap = _tapAt;
    final out = tap == null ? 0.0 : t - tap;
    final scrim = tap == null ? _seg(t, 0, 0.3) : 1 - _seg(out, 0.05, 0.45);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _collect();
      },
      child: Material(
        type: MaterialType.transparency,
        child: Stack(children: [
          Positioned.fill(
            child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.6 * scrim)),
          ),
          if (tap == null || out < 0.5)
            _Card(
              t: t,
              out: tap == null ? 0 : _seg(out, 0.05, 0.4),
              still: _still,
              bonus: widget.bonus,
              onCollect: _collect,
              doubled: _doubled,
              onDouble: widget.onDouble == null ||
                      _doubled ||
                      !rewardedOffersAvailable
                  ? null
                  : _double,
              unavailable: _unavailable,
            ),
          if (tap != null)
            for (var i = 0; i < _flyingCoins; i++) _flyingCoin(out, i),
        ]),
      ),
    );
  }

  /// Coin [i] arcs from the card to the chip along a quadratic Bézier.
  Widget _flyingCoin(double out, int i) {
    final u = _seg(out, _outFlyStart + i * 0.05, _outFlyLen);
    if (u <= 0 || u >= 1) return const SizedBox.shrink();
    final e = Curves.easeInOutCubic.transform(u);
    final from = _from + Offset((i - 3.5) * 9, (i % 3) * 6.0);
    final ctrl = Offset(from.dx + 60 - i * 14, from.dy - 220 - i * 8);
    final pos =
        from * ((1 - e) * (1 - e)) + ctrl * (2 * (1 - e) * e) + _to * (e * e);
    final size = 30 - 12 * e;
    return Positioned(
      left: pos.dx - size / 2,
      top: pos.dy - size / 2,
      child: IgnorePointer(child: CoinIcon(size: size)),
    );
  }
}

TextStyle _text(double size, FontWeight w, Color c) => TextStyle(
      fontFamily: AppTextStyles.fontFamily,
      fontSize: size,
      fontWeight: w,
      color: c,
    );

class _Card extends StatelessWidget {
  final double t;

  /// 0 → 1 as the card leaves after Collect.
  final double out;
  final bool still;
  final DailyBonus bonus;
  final VoidCallback onCollect;
  final bool doubled;
  final VoidCallback? onDouble;
  final bool unavailable;

  const _Card({
    required this.t,
    required this.out,
    required this.still,
    required this.bonus,
    required this.onCollect,
    required this.doubled,
    required this.onDouble,
    required this.unavailable,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final inT = _seg(t, 0.15, 0.55);
    final scale = Curves.easeOutBack.transform(inT) * (1 - 0.25 * out);
    final opacity = ((inT * 2).clamp(0.0, 1.0) * (1 - out)).toDouble();
    final count = doubled
        ? bonus.amount * 2
        : (bonus.amount * Curves.easeOutCubic.transform(_seg(t, 1.0, 0.8)))
            .round();
    final width = math.min(312.0, MediaQuery.sizeOf(context).width - 32);
    final day = bonus.streakDay;
    final tomorrow = RewardRules.dailyBonus(day + 1);
    final line = day <= 1
        ? 'Come back tomorrow for +$tomorrow'
        : 'Day $day in a row! Tomorrow: +$tomorrow';
    return Center(
      child: Opacity(
        opacity: opacity,
        child: Transform.scale(
          scale: 0.6 + 0.4 * scale,
          child: SizedBox(
            key: const ValueKey('daily-bonus'),
            width: width,
            child: Stack(clipBehavior: Clip.none, children: [
              Container(
                margin: const EdgeInsets.only(top: 70),
                padding: const EdgeInsets.fromLTRB(18, 92, 18, 18),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                      color: CoinColors.gold.withValues(alpha: 0.7), width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: CoinColors.gold.withValues(alpha: 0.35),
                      blurRadius: 30,
                    ),
                  ],
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('DAILY BONUS',
                      style: _text(13, FontWeight.w900, const Color(0xFFC98A06))
                          .copyWith(letterSpacing: 2.5)),
                  const SizedBox(height: 4),
                  Semantics(
                    label: '${doubled ? bonus.amount * 2 : bonus.amount} '
                        'coins${doubled ? ', doubled' : ''}',
                    excludeSemantics: true,
                    child: Stack(clipBehavior: Clip.none, children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('+$count',
                            key: const ValueKey('daily-amount'),
                            style: _text(54, FontWeight.w900, p.ink)
                                .copyWith(height: 1.05)),
                      ),
                      if (doubled)
                        const Positioned(
                            right: -104, top: 18, child: DoubledTag()),
                    ]),
                  ),
                  Text('coins', style: _text(16, FontWeight.w700, p.inkSoft)),
                  const SizedBox(height: 16),
                  _Streak(t: t, day: day, glowing: !still),
                  const SizedBox(height: 10),
                  Opacity(
                    opacity: _seg(t, 1.5, 0.3),
                    child: Text(line,
                        textAlign: TextAlign.center,
                        style: _text(13, FontWeight.w600, p.inkSoft)),
                  ),
                  const SizedBox(height: 16),
                  Opacity(
                    opacity: _seg(t, 1.7, 0.35),
                    child: Column(children: [
                      _CollectButton(
                          onTap: onCollect,
                          label: doubled
                              ? 'Collect +${bonus.amount * 2}'
                              : 'Collect'),
                      if (onDouble != null) ...[
                        const SizedBox(height: 10),
                        DoubleCoinsButton(
                          total: bonus.amount * 2,
                          onTap: onDouble,
                          soft: true,
                          height: 48,
                        ),
                      ],
                      if (unavailable) ...[
                        const SizedBox(height: 8),
                        Text(rewardedUnavailableText,
                            key: const ValueKey('daily-unavailable'),
                            textAlign: TextAlign.center,
                            style: _text(12.5, FontWeight.w600, p.inkSoft)),
                      ],
                    ]),
                  ),
                ]),
              ),
              // Rays + the coin, half out of the card's top.
              Positioned(
                left: 0,
                right: 0,
                top: -10,
                child: IgnorePointer(
                  child: SizedBox(
                    height: 170,
                    child: Stack(alignment: Alignment.center, children: [
                      Opacity(
                        opacity: _seg(t, 0.45, 0.4),
                        child: Transform.rotate(
                          angle: still ? 0 : t * 0.5,
                          child: const CustomPaint(
                              size: Size.square(230), painter: _Rays()),
                        ),
                      ),
                      _BigCoin(t: t),
                      if (!still)
                        for (var i = 0; i < 6; i++) _Sparkle(t: t, i: i),
                    ]),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _CollectButton extends StatefulWidget {
  final VoidCallback onTap;
  final String label;
  const _CollectButton({required this.onTap, required this.label});

  @override
  State<_CollectButton> createState() => _CollectButtonState();
}

class _CollectButtonState extends State<_CollectButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('daily-collect'),
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? 0.95 : 1,
          duration: const Duration(milliseconds: 90),
          child: Container(
            height: 54,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _pressed ? const Color(0xFFD99A12) : CoinColors.gold,
              borderRadius: AppRadii.buttonRadius,
            ),
            child: Text(widget.label,
                style: _text(18, FontWeight.w900, CoinColors.onGold)),
          ),
        ),
      ),
    );
  }
}

/// The coin drops in with a bounce and flips (spinning on its upright axis)
/// until it settles face-on.
class _BigCoin extends StatelessWidget {
  final double t;
  const _BigCoin({required this.t});

  @override
  Widget build(BuildContext context) {
    final u = _seg(t, 0.35, 0.9);
    final pop = Curves.elasticOut.transform(_seg(t, 0.35, 0.8));
    final turns = 2.5 * (1 - math.pow(1 - u, 3)); // eases to a stop
    final flip = math.cos(turns * 2 * math.pi).abs().clamp(0.08, 1.0);
    return Transform.scale(
      scale: pop,
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.diagonal3Values(flip.toDouble(), 1, 1),
        child: const CoinIcon(size: 112),
      ),
    );
  }
}

class _Rays extends CustomPainter {
  const _Rays();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final paint = Paint()
      ..shader = RadialGradient(colors: [
        const Color(0xFFFFE27A).withValues(alpha: 0.9),
        const Color(0xFFFFE27A).withValues(alpha: 0),
      ]).createShader(Rect.fromCircle(center: c, radius: r));
    const n = 14;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * math.pi / n;
      final path = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + r * math.cos(a - 0.09), c.dy + r * math.sin(a - 0.09))
        ..lineTo(c.dx + r * math.cos(a + 0.09), c.dy + r * math.sin(a + 0.09))
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Small four-point twinkles round the coin.
class _Sparkle extends StatelessWidget {
  final double t;
  final int i;
  const _Sparkle({required this.t, required this.i});

  @override
  Widget build(BuildContext context) {
    final start = 0.9 + i * 0.12;
    if (t < start) return const SizedBox.shrink();
    final a = i * math.pi / 3 + 0.4;
    final phase = ((t - start) * 1.3) % 1.0;
    final s = math.sin(phase * math.pi);
    return Transform.translate(
      offset: Offset(math.cos(a) * 80, math.sin(a) * 62),
      child: Transform.rotate(
        angle: phase * 1.5,
        child: Icon(Icons.auto_awesome,
            size: 14 + 10 * s,
            color: const Color(0xFFFFD54F).withValues(alpha: s)),
      ),
    );
  }
}

/// Seven days: past ones ticked, today glowing, the rest waiting. Past day 7
/// the streak stays on the top amount, so today stays on the last box.
class _Streak extends StatelessWidget {
  final double t;
  final int day;
  final bool glowing;
  const _Streak({required this.t, required this.day, required this.glowing});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final glow = glowing ? 0.5 + 0.5 * math.sin(t * 6) : 1.0;
    final todayBox = math.min(day, RewardRules.dailyMaxStreak);
    return Row(
      children: [
        for (var d = 1; d <= RewardRules.dailyMaxStreak; d++) ...[
          if (d > 1) const SizedBox(width: 5),
          Expanded(
            child: Transform.scale(
              scale: Curves.easeOutBack.transform(_seg(t, 1.0 + d * 0.06, 0.3)),
              child: _dayBox(p, d, past: d < todayBox, today: d == todayBox,
                  glow: glow),
            ),
          ),
        ],
      ],
    );
  }

  Widget _dayBox(AppPalette p, int d,
      {required bool past, required bool today, required double glow}) {
    return Container(
      key: ValueKey('daily-day-$d'),
      padding: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        color: past
            ? CoinColors.gold.withValues(alpha: 0.85)
            : today
                ? CoinColors.gold.withValues(alpha: 0.22)
                : p.paperDeep,
        borderRadius: BorderRadius.circular(10),
        border: today ? Border.all(color: CoinColors.gold, width: 2) : null,
        boxShadow: today
            ? [
                BoxShadow(
                  color: CoinColors.gold.withValues(alpha: 0.35 + 0.35 * glow),
                  blurRadius: 10,
                )
              ]
            : null,
      ),
      child: Column(children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('D$d',
              style: _text(
                  10, FontWeight.w800, past ? CoinColors.onGold : p.inkSoft)),
        ),
        const SizedBox(height: 2),
        SizedBox(
          height: 16,
          child: past
              ? const Icon(Icons.check_rounded,
                  size: 16, color: CoinColors.onGold)
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('${RewardRules.dailyBonus(d)}',
                      style: _text(12, FontWeight.w900,
                          today ? p.ink : p.inkSoft)),
                ),
        ),
      ]),
    );
  }
}

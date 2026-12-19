// Review renders: coins + the Customize shop (F11).
//
//   flutter test tool/screenshots/mockup_f11_test.dart
//
// Mockup only. The home screen and result view underneath are the REAL ones;
// the coin chip, shop screens, buy sheets and "+N coins" lines are stand-ins
// drawn here (the theme / backdrop / dice / token thumbnails are the real
// preview widgets), so options can be compared without touching lib/.
//
// opens screenshots/mockups/f11/{home,customize,results}_{light,dark}.png
// ignore_for_file: avoid_print, invalid_use_of_visible_for_testing_member
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ludo_snake_ladder/core/settings_controller.dart';
import 'package:ludo_snake_ladder/cosmetics/backdrops.dart';
import 'package:ludo_snake_ladder/cosmetics/board_theme_preview.dart';
import 'package:ludo_snake_ladder/cosmetics/cosmetic_catalog.dart';
import 'package:ludo_snake_ladder/cosmetics/dice_styles.dart';
import 'package:ludo_snake_ladder/cosmetics/token_previews.dart';
import 'package:ludo_snake_ladder/economy/coin_widgets.dart';
import 'package:ludo_snake_ladder/economy/wallet_controller.dart';
import 'package:ludo_snake_ladder/screens/customize_screen.dart';
import 'package:ludo_snake_ladder/screens/home_screen.dart';
import 'package:ludo_snake_ladder/screens/settings_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/game_result_view.dart';

const _phone = Size(360, 800);
const _pad = EdgeInsets.only(top: 24, bottom: 16);
const _red = AppColors.playerRed;
const _gold = Color(0xFFF2B01E);

TextStyle _t(double size, FontWeight w, Color c) => TextStyle(
    fontFamily: AppTextStyles.fontFamily,
    fontSize: size,
    fontWeight: w,
    color: c);

// The wallet in these pictures: 290 coins, owns Classic + Wood + the free
// backdrops + Felt; Classic and Doodles are on.
const _balance = 290;
const _owned = {'wood', 'bg-felt'};
const _equippedTheme = 'classic';
const _equippedBackdrop = 'bg-doodles';

bool _isOwned(CosmeticItem i) => i.isFree || _owned.contains(i.id);

// ---------------------------------------------------------------------------
// Coin bits
// ---------------------------------------------------------------------------

/// The gold coin icon (user, F11): a flat gold coin with a rupee sign.
/// The ₹ is painted as a shape, not a font glyph, so it looks the same on
/// every phone whatever fonts it has.
class _Coin extends StatelessWidget {
  final double size;
  const _Coin({this.size = 18});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _CoinPainter());
}

class _CoinPainter extends CustomPainter {
  const _CoinPainter();

  static const _rim = Color(0xFFFFC928);
  static const _rimEdge = Color(0xFFF0A800);
  static const _face = Color(0xFFF7A20C);
  static const _faceLight = Color(0xFFFBB424);
  static const _groove = Color(0xFFE48F00);
  static const _sign = Color(0xFFFFCE2E);
  static const _signShadow = Color(0xFFD27F00);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final c = Offset(s / 2, s / 2);
    final r = s / 2;

    // Rim, with a thin darker edge.
    canvas.drawCircle(c, r, Paint()..color = _rimEdge);
    canvas.drawCircle(c, r * 0.94, Paint()..color = _rim);

    // Face: orange-gold, its upper-right half a shade lighter (a flat
    // highlight split on the diagonal), inside a darker groove.
    final faceR = r * 0.76;
    canvas.drawCircle(c, faceR + r * 0.05, Paint()..color = _groove);
    canvas.drawCircle(c, faceR, Paint()..color = _face);
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: faceR)));
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - faceR, c.dy - faceR)
        ..lineTo(c.dx + faceR, c.dy - faceR)
        ..lineTo(c.dx + faceR, c.dy + faceR * 0.35)
        ..lineTo(c.dx - faceR * 0.35, c.dy - faceR)
        ..close(),
      Paint()..color = _faceLight,
    );
    canvas.restore();

    // ₹: a shadow first, then the raised sign on top.
    final h = s * 0.5;
    final w = h * 0.64;
    final origin = Offset(c.dx - w / 2, c.dy - h / 2);
    _rupee(canvas, origin + Offset(s * 0.025, s * 0.03), w, h, _signShadow);
    _rupee(canvas, origin, w, h, _sign);
  }

  /// The rupee sign in a [w] × [h] box at [o]: two bars across the top, a
  /// bowl from the top bar curving back to the left, and a diagonal leg.
  void _rupee(Canvas canvas, Offset o, double w, double h, Color color) {
    Offset p(double x, double y) => o + Offset(x * w, y * h);
    final stroke = h * 0.12;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeJoin = StrokeJoin.miter
      ..strokeCap = StrokeCap.butt;
    final half = stroke / 2 / h;
    // Top bar and middle bar.
    canvas.drawLine(p(0, half), p(1, half), paint);
    canvas.drawLine(p(0, 0.34), p(1, 0.34), paint);
    // Bowl into the leg.
    final bowl = Path()
      ..moveTo(p(0.02, half).dx, p(0.02, half).dy)
      ..lineTo(p(0.34, half).dx, p(0.34, half).dy)
      ..cubicTo(p(0.92, half).dx, p(0.92, half).dy, p(0.92, 0.6).dx,
          p(0.92, 0.6).dy, p(0.34, 0.6).dx, p(0.34, 0.6).dy)
      ..lineTo(p(0.06, 0.6).dx, p(0.06, 0.6).dy)
      ..lineTo(p(0.74, 1).dx, p(0.74, 1).dy);
    canvas.drawPath(bowl, paint);
  }

  @override
  bool shouldRepaint(covariant _CoinPainter oldDelegate) => false;
}

/// "🪙 290" as a pill. [chevron] hints that it opens the shop.
class _CoinChip extends StatelessWidget {
  final int amount;
  final bool chevron;
  final String? label;
  const _CoinChip(this.amount, {this.chevron = true, this.label});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(5, 5, 10, 5),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _gold.withValues(alpha: 0.7), width: 1.4),
        boxShadow: kSoftShadow,
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const _Coin(size: 22),
        const SizedBox(width: 6),
        Text('$amount', style: _t(15, FontWeight.w800, p.ink)),
        if (label != null) ...[
          const SizedBox(width: 8),
          Container(width: 1, height: 16, color: p.surfaceLine),
          const SizedBox(width: 8),
          Text(label!, style: _t(13.5, FontWeight.w700, p.inkSoft)),
        ],
        if (chevron) ...[
          const SizedBox(width: 2),
          Icon(Icons.chevron_right_rounded, size: 18, color: p.inkSoft),
        ],
      ]),
    );
  }
}

/// Inline "🪙 250".
Widget _price(int n, Color c, {double size = 14, double coin = 16}) =>
    Row(mainAxisSize: MainAxisSize.min, children: [
      _Coin(size: coin),
      const SizedBox(width: 4),
      Text('$n', style: _t(size, FontWeight.w800, c)),
    ]);

// ---------------------------------------------------------------------------
// Home: where the coin chip goes
// ---------------------------------------------------------------------------

enum _HomeOpt { a, b, c, toast }

class _Home extends StatelessWidget {
  final _HomeOpt opt;
  const _Home(this.opt);

  @override
  Widget build(BuildContext context) {
    final top = _pad.top;
    return Stack(children: [
      Positioned.fill(child: HomeScreen(settings: SettingsController())),
      if (opt == _HomeOpt.a || opt == _HomeOpt.toast)
        Positioned(top: top + 10, left: 14, child: const _CoinChip(_balance)),
      if (opt == _HomeOpt.b)
        Positioned(
            top: top + 10,
            right: 54,
            child: const _CoinChip(_balance, chevron: false)),
      if (opt == _HomeOpt.c)
        Positioned(
          top: top + 214,
          left: 0,
          right: 0,
          child: const Center(
              child: _CoinChip(_balance, label: 'Customize', chevron: true)),
        ),
      if (opt == _HomeOpt.toast)
        Positioned(
            left: 20, right: 20, bottom: _pad.bottom + 18, child: const _Toast()),
    ]);
  }
}

/// The daily bonus toast: amount, streak dots, fades after ~3 s.
class _Toast extends StatelessWidget {
  const _Toast();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    const day = 2;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      decoration: BoxDecoration(
        color: p.ink,
        borderRadius: BorderRadius.circular(16),
        boxShadow: kSoftShadow,
      ),
      child: Row(children: [
        const _Coin(size: 30),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('+25 daily bonus', style: _t(15, FontWeight.w800, p.paper)),
            const SizedBox(height: 4),
            Row(children: [
              for (var d = 1; d <= 7; d++)
                Container(
                  width: 18,
                  height: 6,
                  margin: const EdgeInsets.only(right: 3),
                  decoration: BoxDecoration(
                    color: d <= day ? _gold : p.paper.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              const SizedBox(width: 6),
              Text('day $day of 7',
                  style: _t(11.5, FontWeight.w600,
                      p.paper.withValues(alpha: 0.75))),
            ]),
          ]),
        ),
      ]),
    );
  }
}

/// Settings after the move: the pickers are gone, one Customize row instead.
class _Settings extends StatelessWidget {
  const _Settings();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget section(String title, Widget child) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Text(title, style: _t(14, FontWeight.w800, p.inkSoft)),
            ),
            Container(
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: AppRadii.cardRadius,
                border: Border.all(color: p.surfaceLine),
              ),
              child: child,
            ),
          ],
        );
    Widget row(IconData i, String label, {Widget? trailing, String? sub}) =>
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(children: [
            Icon(i, color: p.inkSoft, size: 22),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: _t(16, FontWeight.w700, p.ink)),
                    if (sub != null)
                      Text(sub, style: _t(12.5, FontWeight.w500, p.inkSoft)),
                  ]),
            ),
            if (trailing != null) trailing,
          ]),
        );
    final theme = CosmeticCatalog.board(_equippedTheme);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          section(
            'Appearance',
            Padding(
              padding: const EdgeInsets.all(10),
              child: Row(children: [
                for (final (l, on) in [
                  ('System', true),
                  ('Light', false),
                  ('Dark', false)
                ])
                  Expanded(
                    child: Container(
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: on
                            ? AppColors.primary.withValues(alpha: 0.15)
                            : null,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(l, style: _t(14, FontWeight.w700, p.ink)),
                    ),
                  ),
              ]),
            ),
          ),
          const SizedBox(height: 24),
          section(
            'Look',
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                BoardThemePreview(
                    skin: theme.skinFor(Theme.of(context).brightness),
                    size: 56),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Customize',
                            style: _t(16, FontWeight.w800, p.ink)),
                        const SizedBox(height: 2),
                        Text('Classic theme · Doodles background',
                            style: _t(12.5, FontWeight.w500, p.inkSoft)),
                        const SizedBox(height: 6),
                        _price(_balance, p.ink, size: 13, coin: 15),
                      ]),
                ),
                Icon(Icons.chevron_right_rounded, color: p.inkSoft),
              ]),
            ),
          ),
          const SizedBox(height: 24),
          section(
            'Sound & haptics',
            Column(children: [
              row(Icons.volume_up_rounded, 'Sound effects',
                  trailing: Switch(value: true, onChanged: (_) {})),
              Divider(height: 1, color: p.surfaceLine),
              row(Icons.music_note_rounded, 'Music',
                  trailing: Switch(value: true, onChanged: (_) {})),
              Divider(height: 1, color: p.surfaceLine),
              row(Icons.vibration_rounded, 'Vibration',
                  trailing: Switch(value: true, onChanged: (_) {})),
            ]),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Customize screen
// ---------------------------------------------------------------------------

class _Shop extends StatelessWidget {
  final bool backgrounds;
  final Widget body;
  final Widget? overlay;
  const _Shop({required this.body, this.backgrounds = false, this.overlay});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget tab(String label, bool on) => Expanded(
          child: Container(
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? p.surface : null,
              borderRadius: BorderRadius.circular(12),
              boxShadow: on ? kSoftShadow : null,
            ),
            child: Text(label,
                style: _t(14.5, FontWeight.w800, on ? p.ink : p.inkSoft)),
          ),
        );
    return Stack(children: [
      Scaffold(
        appBar: AppBar(
          title: const Text('Customize'),
          actions: const [
            Padding(
              padding: EdgeInsets.only(right: 12),
              child: Center(child: _CoinChip(_balance, chevron: false)),
            ),
          ],
        ),
        body: Column(children: [
          Container(
            margin: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: p.paperDeep,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Row(children: [
              tab('Themes', !backgrounds),
              tab('Backgrounds', backgrounds),
            ]),
          ),
          Expanded(child: body),
        ]),
      ),
      if (overlay != null) Positioned.fill(child: overlay!),
    ]);
  }
}

/// The state pill under a shop item.
class _State extends StatelessWidget {
  final CosmeticItem item;
  final bool equipped;
  final bool small;
  const _State(this.item, {required this.equipped, this.small = false});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fs = small ? 12.0 : 13.5;
    late final Widget child;
    Color? bg;
    Color? line;
    if (equipped) {
      bg = AppColors.primary.withValues(alpha: 0.16);
      child = Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.check_rounded, size: fs + 3, color: AppColors.primary),
        const SizedBox(width: 3),
        Text(small ? 'On' : 'Equipped',
            style: _t(fs, FontWeight.w800, AppColors.primary)),
      ]);
    } else if (_isOwned(item)) {
      line = p.surfaceLine;
      child = Text('Equip', style: _t(fs, FontWeight.w800, p.ink));
    } else if (item.unlock == CosmeticUnlock.coins) {
      bg = _gold.withValues(alpha: 0.18);
      line = _gold.withValues(alpha: 0.6);
      child = _price(item.price, p.ink, size: fs, coin: fs + 2);
    } else {
      bg = p.paperDeep;
      child = Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.smart_display_rounded, size: fs + 3, color: p.inkSoft),
        const SizedBox(width: 3),
        Text(small ? '×${item.price}' : '×${item.price} · soon',
            style: _t(fs, FontWeight.w800, p.inkSoft)),
      ]);
    }
    return Container(
      height: small ? 26 : 32,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: line == null ? null : Border.all(color: line, width: 1.3),
      ),
      child: child,
    );
  }
}

Widget _lockBadge(double size) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        shape: BoxShape.circle,
      ),
      child: Icon(Icons.lock_rounded, size: size * 0.58, color: Colors.white),
    );

/// A · grid: two big cards a row.
class _ThemeGrid extends StatelessWidget {
  const _ThemeGrid();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final b = Theme.of(context).brightness;
    return GridView.count(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      crossAxisCount: 2,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 0.7,
      children: [
        for (final item in CosmeticCatalog.boards)
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                  color: item.id == _equippedTheme
                      ? AppColors.primary
                      : p.surfaceLine,
                  width: item.id == _equippedTheme ? 2 : 1),
            ),
            child: Column(children: [
              Stack(children: [
                BoardThemePreview(skin: item.skinFor(b), size: 128),
                if (!_isOwned(item))
                  Positioned(right: 6, top: 6, child: _lockBadge(24)),
              ]),
              const SizedBox(height: 8),
              Text(item.name, style: _t(15, FontWeight.w800, p.ink)),
              const Spacer(),
              _State(item, equipped: item.id == _equippedTheme),
            ]),
          ),
      ],
    );
  }
}

/// A · backgrounds: three a row.
class _BackdropGrid extends StatelessWidget {
  const _BackdropGrid();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GridView.count(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      crossAxisCount: 3,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 0.6,
      children: [
        for (final item in CosmeticCatalog.backdrops)
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: item.id == _equippedBackdrop
                      ? AppColors.primary
                      : p.surfaceLine,
                  width: item.id == _equippedBackdrop ? 2 : 1),
            ),
            child: Column(children: [
              Stack(children: [
                BackdropPreview(skin: item.skin, size: const Size(92, 80)),
                if (!_isOwned(item))
                  Positioned(right: 4, top: 4, child: _lockBadge(20)),
              ]),
              const SizedBox(height: 5),
              Text(item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _t(12.5, FontWeight.w700, p.ink)),
              const Spacer(),
              _State(item, equipped: item.id == _equippedBackdrop, small: true),
            ]),
          ),
      ],
    );
  }
}

/// B · showcase: the tapped theme big on top with its pieces, a strip below.
class _Showcase extends StatelessWidget {
  final String focus;
  const _Showcase(this.focus);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final b = Theme.of(context).brightness;
    final item = CosmeticCatalog.board(focus);
    final skin = item.skinFor(b);
    final owned = _isOwned(item);
    final equipped = item.id == _equippedTheme;
    Widget piece(String label, Widget w) => Column(children: [
          w,
          const SizedBox(height: 3),
          Text(label, style: _t(11.5, FontWeight.w600, p.inkSoft)),
        ]);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: AppRadii.cardRadius,
            border: Border.all(color: p.surfaceLine),
          ),
          child: Column(children: [
            Stack(children: [
              BoardThemePreview(skin: skin, size: 206),
              if (!owned) Positioned(right: 8, top: 8, child: _lockBadge(30)),
            ]),
            const SizedBox(height: 10),
            Text(item.name, style: _t(22, FontWeight.w900, p.ink)),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              piece('Tokens',
                  TokenStylePreview(style: item.tokenStyle, size: 62, skin: skin)),
              piece(
                  'Ready to move',
                  HighlightPreview(
                      highlight: item.highlight,
                      style: item.tokenStyle,
                      size: 62,
                      skin: skin)),
              piece('Dice',
                  DiceStylePreview(style: item.diceStyle, size: 62, skin: skin)),
            ]),
            const SizedBox(height: 14),
            Container(
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: equipped
                    ? AppColors.primary.withValues(alpha: 0.16)
                    : owned
                        ? AppColors.primary
                        : _gold,
                borderRadius: AppRadii.buttonRadius,
              ),
              child: equipped
                  ? Text('Equipped',
                      style: _t(16, FontWeight.w800, AppColors.primary))
                  : owned
                      ? Text('Equip',
                          style: _t(16, FontWeight.w800, Colors.white))
                      : Row(mainAxisSize: MainAxisSize.min, children: [
                          Text('Buy for ',
                              style: _t(16, FontWeight.w800,
                                  const Color(0xFF3A2A00))),
                          _price(item.price, const Color(0xFF3A2A00),
                              size: 16, coin: 20),
                        ]),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (final t in CosmeticCatalog.boards)
            Column(children: [
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: t.id == focus
                          ? AppColors.primary
                          : Colors.transparent,
                      width: 2),
                ),
                child: Stack(clipBehavior: Clip.none, children: [
                  BoardThemePreview(skin: t.skinFor(b), size: 56),
                  if (!_isOwned(t))
                    Positioned(right: 2, top: 2, child: _lockBadge(17)),
                  if (t.id == _equippedTheme)
                    Positioned(
                      right: -4,
                      top: -4,
                      child: Container(
                        padding: const EdgeInsets.all(1.5),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        child: const Icon(Icons.check_rounded,
                            size: 12, color: Colors.white),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 4),
              Text(t.name,
                  style: _t(11.5, t.id == focus ? FontWeight.w800 : FontWeight.w600,
                      t.id == focus ? p.ink : p.inkSoft)),
            ]),
        ]),
      ],
    );
  }
}

/// A bottom sheet over the shop: buy confirm, or not enough coins.
class _BuySheet extends StatelessWidget {
  final String id;
  const _BuySheet(this.id);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final b = Theme.of(context).brightness;
    final item = CosmeticCatalog.board(id);
    final short = item.price - _balance;
    final enough = short <= 0;
    return Container(
      color: Colors.black.withValues(alpha: 0.45),
      alignment: Alignment.bottomCenter,
      child: Container(
        padding: EdgeInsets.fromLTRB(22, 12, 22, 18 + _pad.bottom),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: p.surfaceLine,
                  borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 16),
          Row(children: [
            BoardThemePreview(skin: item.skinFor(b), size: 84),
            const SizedBox(width: 14),
            Expanded(
              child:
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(enough ? 'Buy ${item.name}?' : '${item.name} theme',
                    style: _t(20, FontWeight.w900, p.ink)),
                const SizedBox(height: 4),
                Text('Board, tokens, dice, snakes & ladders',
                    style: _t(12.5, FontWeight.w500, p.inkSoft)),
                const SizedBox(height: 8),
                _price(item.price, p.ink, size: 17, coin: 21),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          if (enough)
            Text('You\'ll have ${_balance - item.price} coins left.',
                style: _t(14, FontWeight.w600, p.inkSoft))
          else ...[
            Text('You need $short more coins',
                style: _t(16, FontWeight.w800, p.ink)),
            const SizedBox(height: 6),
            Text(
                'Finish a match +10 · win +25 or more\nDaily bonus up to +50',
                textAlign: TextAlign.center,
                style: _t(13, FontWeight.w500, p.inkSoft)),
          ],
          const SizedBox(height: 16),
          Container(
            height: 54,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: enough ? _gold : p.paperDeep,
              borderRadius: AppRadii.buttonRadius,
            ),
            child: Text(enough ? 'Buy & equip' : 'OK',
                style: _t(16, FontWeight.w800,
                    enough ? const Color(0xFF3A2A00) : p.ink)),
          ),
          if (enough) ...[
            const SizedBox(height: 6),
            SizedBox(
              height: 44,
              child: Center(
                  child: Text('Not now',
                      style: _t(15, FontWeight.w700, p.inkSoft))),
            ),
          ],
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Results: "+N coins"
// ---------------------------------------------------------------------------

const _standings = [
  ResultStanding(
      rank: 1, name: 'Hana', color: _red, detail: 'Finished', isWinner: true),
  ResultStanding(
      rank: 2,
      name: 'Bot 3',
      color: AppColors.playerAmber,
      detail: 'Finished',
      isWinner: false),
  ResultStanding(
      rank: 3,
      name: 'Gus',
      color: AppColors.playerGreen,
      detail: '3 / 4 home',
      isWinner: false),
];

const _lostStandings = [
  ResultStanding(
      rank: 1,
      name: 'Gus',
      color: AppColors.playerGreen,
      detail: 'Finished',
      isWinner: true),
  ResultStanding(
      rank: 2, name: 'Hana', color: _red, detail: 'Finished', isWinner: false),
  ResultStanding(
      rank: 3,
      name: 'Bot 3',
      color: AppColors.playerAmber,
      detail: '2 / 4 home',
      isWinner: false),
];

enum _ResOpt { cardWin, cardBots, cardLost, compact }

class _Result extends StatelessWidget {
  final _ResOpt opt;
  const _Result(this.opt);

  @override
  Widget build(BuildContext context) {
    final lost = opt == _ResOpt.cardLost;
    return Scaffold(
      body: Stack(children: [
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.only(top: 24),
            child: GameResultView(
              winnerName: lost ? 'Gus' : 'Hana',
              accent: lost ? AppColors.playerGreen : _red,
              standings: lost ? _lostStandings : _standings,
              onRematch: () {},
              onBackToMenu: () {},
            ),
          ),
        ),
        if (opt == _ResOpt.compact)
          const Positioned(
              left: 24, right: 24, top: 596, child: Center(child: _CoinLine()))
        else
          Positioned(
              left: 24, right: 24, top: 500, child: _CoinCard(opt: opt)),
      ]),
    );
  }
}

/// A · a card under the standings, counting up, with the breakdown.
class _CoinCard extends StatelessWidget {
  final _ResOpt opt;
  const _CoinCard({required this.opt});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (total, lines) = switch (opt) {
      _ResOpt.cardBots => (18, 'Half pay vs bots (+10 +25)'),
      _ResOpt.cardLost => (10, 'Finished +10'),
      _ => (45, 'Finished +10 · Won +35'),
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: _gold.withValues(alpha: 0.13),
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: _gold.withValues(alpha: 0.55), width: 1.4),
      ),
      child: Row(children: [
        const _Coin(size: 40),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('+$total coins', style: _t(22, FontWeight.w900, p.ink)),
            const SizedBox(height: 2),
            Text(lines, style: _t(12.5, FontWeight.w600, p.inkSoft)),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('Total', style: _t(11, FontWeight.w600, p.inkSoft)),
          Text('${_balance + total}', style: _t(15, FontWeight.w800, p.ink)),
        ]),
      ]),
    );
  }
}

/// B · one small line just above Rematch.
class _CoinLine extends StatelessWidget {
  const _CoinLine();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 5, 12, 5),
      decoration: BoxDecoration(
        color: _gold.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const _Coin(size: 22),
        const SizedBox(width: 6),
        Text('+45 coins', style: _t(15, FontWeight.w800, p.ink)),
        Text('  ·  ${_balance + 45} total',
            style: _t(13, FontWeight.w600, p.inkSoft)),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Sheet + capture
// ---------------------------------------------------------------------------

class _Phone {
  final String title;
  final String sub;
  final Widget child;
  const _Phone(this.title, this.sub, this.child);
}

class _Sheet extends StatelessWidget {
  final String heading;
  final Brightness brightness;
  final List<_Phone> phones;
  const _Sheet(this.heading, this.brightness, this.phones);

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF2B2622);
    return Material(
      color: const Color(0xFFEDE8DF),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(heading, style: _t(20, FontWeight.w900, ink)),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final ph in phones)
                  Padding(
                    padding: const EdgeInsets.only(right: 24),
                    child: SizedBox(
                      width: _phone.width,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(ph.title, style: _t(16, FontWeight.w800, ink)),
                          const SizedBox(height: 2),
                          SizedBox(
                            height: 32,
                            child: Text(ph.sub,
                                style: _t(12, FontWeight.w500, ink)),
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(22),
                            child: SizedBox.fromSize(
                              size: _phone,
                              child: MediaQuery(
                                data: const MediaQueryData(
                                    size: _phone,
                                    padding: _pad,
                                    viewPadding: _pad,
                                    // Skips the home intro.
                                    disableAnimations: true),
                                child: Theme(
                                  data: AppTheme.build(brightness),
                                  child: ph.child,
                                ),
                              ),
                            ),
                          ),
                        ],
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

Directory _materialFontsDir() {
  final candidates = <String>[
    if (Platform.environment['FLUTTER_ROOT'] case final root?)
      '$root/bin/cache/artifacts/material_fonts',
  ];
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 6; i++) {
    candidates.add('${dir.path}/material_fonts');
    candidates.add('${dir.path}/artifacts/material_fonts');
    dir = dir.parent;
  }
  for (final path in candidates) {
    if (Directory(path).existsSync()) return Directory(path);
  }
  throw StateError('material_fonts not found');
}

Future<void> _loadFonts() async {
  final dir = _materialFontsDir();
  Future<ByteData> read(String path) async =>
      ByteData.view((await File(path).readAsBytes()).buffer);
  for (final family in ['Roboto', 'Segoe UI']) {
    final roboto = FontLoader(family);
    for (final w in ['thin', 'light', 'regular', 'medium', 'bold', 'black']) {
      roboto.addFont(read('${dir.path}/roboto-$w.ttf'));
    }
    await roboto.load();
  }
  await (FontLoader('MaterialIcons')
        ..addFont(read('${dir.path}/materialicons-regular.otf')))
      .load();
  const emoji = 'C:/Windows/Fonts/seguiemj.ttf';
  if (File(emoji).existsSync()) {
    await (FontLoader('Emoji')..addFont(read(emoji))).load();
  }
}

String get _out => '${Directory.current.path}/screenshots/mockups/f11';

Future<void> _capture(WidgetTester tester, String name, Widget sheet,
    {required int phones}) async {
  debugDisableShadows = false;
  try {
    final surface = Size(phones * (_phone.width + 24) + 40, _phone.height + 150);
    tester.view.physicalSize = surface * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(SettingsScope(
      settings: SettingsController(),
      child: RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: sheet,
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pump();
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1.5);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      File('$_out/$name.png')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    print('$name opens $_out/$name.png');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  } finally {
    debugDisableShadows = true;
  }
}

// ---------------------------------------------------------------------------
// Built screens (real widgets) + the F7 "double" button options
// ---------------------------------------------------------------------------

// Today's bonus already taken, so home shows no popup.
WalletController _wallet() => WalletController(
    coins: _balance, owned: _owned, lastDaily: DateTime.now(), streak: 1);

Widget _withWallet(Widget child, {WalletController? wallet}) =>
    WalletScope(wallet: wallet ?? _wallet(), child: child);

/// The real result view with a stand-in bottom area pinned over its own:
/// the coins line plus a "watch an ad to double" option (F7, not built).
class _Double extends StatelessWidget {
  final bool inline;
  const _Double({required this.inline});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bg = Theme.of(context).scaffoldBackgroundColor;
    Widget coins() => Container(
          padding: const EdgeInsets.fromLTRB(8, 7, 20, 7),
          decoration: BoxDecoration(
            color: CoinColors.gold.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
                color: CoinColors.gold.withValues(alpha: 0.55), width: 1.5),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const CoinIcon(size: 38),
            const SizedBox(width: 10),
            Text('+45 coins',
                style: AppTextStyles.display.copyWith(fontSize: 24, color: p.ink)),
          ]),
        );
    final adBtn = Container(
      height: inline ? 54 : 52,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: CoinColors.gold,
        borderRadius: BorderRadius.circular(inline ? 27 : 18),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.smart_display_rounded,
            color: CoinColors.onGold, size: 22),
        const SizedBox(width: 6),
        Text(inline ? '×2' : 'Watch an ad: double to +90',
            style: _t(inline ? 18 : 16, FontWeight.w900, CoinColors.onGold)),
      ]),
    );
    return Scaffold(
      body: Stack(children: [
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.only(top: 24),
            child: GameResultView(
              winnerName: 'Hana',
              accent: _red,
              standings: _standings,
              onRematch: () {},
              onBackToMenu: () {},
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: EdgeInsets.fromLTRB(24, 18, 24, 20 + _pad.bottom),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [bg.withValues(alpha: 0), bg, bg],
                stops: const [0, 0.1, 1],
              ),
            ),
            child: Column(children: [
              if (inline)
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  coins(),
                  const SizedBox(width: 10),
                  adBtn,
                ])
              else ...[
                coins(),
                const SizedBox(height: 12),
                adBtn,
              ],
              const SizedBox(height: 14),
              Container(
                height: 56,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                    color: _red, borderRadius: AppRadii.buttonRadius),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.refresh_rounded,
                      color: Colors.white, size: 24),
                  const SizedBox(width: 8),
                  Text('Rematch', style: _t(18, FontWeight.w700, Colors.white)),
                ]),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 52,
                child: Center(
                  child: Text('Back to menu',
                      style: _t(16, FontWeight.w700, p.inkSoft)),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

void main() {
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('coin close-up', (t) async {
    Widget panel(Brightness b) => Theme(
          data: AppTheme.build(b),
          child: Builder(builder: (context) {
            final p = context.palette;
            return Container(
              padding: const EdgeInsets.all(24),
              color: p.paper,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final s in [160.0, 96.0, 56.0, 40.0, 22.0, 16.0]) ...[
                    Column(children: [
                      _Coin(size: s),
                      const SizedBox(height: 8),
                      Text('${s.toInt()} px',
                          style: _t(12, FontWeight.w600, p.inkSoft)),
                    ]),
                    const SizedBox(width: 28),
                  ],
                  const Column(children: [
                    _CoinChip(_balance, chevron: false),
                    SizedBox(height: 14),
                    _CoinChip(_balance),
                  ]),
                ],
              ),
            );
          }),
        );
    t.view.physicalSize = const Size(1000, 560) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: RepaintBoundary(
        key: key,
        child: Material(
          color: const Color(0xFFEDE8DF),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('F11 · Coin: flat gold coin with a ₹ (light, dark)',
                  style: _t(20, FontWeight.w900, const Color(0xFF2B2622))),
            ),
            panel(Brightness.light),
            panel(Brightness.dark),
          ]),
        ),
      ),
    ));
    await t.pump();
    debugDisableShadows = false;
    await t.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      File('$_out/coin.png')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    debugDisableShadows = true;
  });

  for (final b in Brightness.values) {
    testWidgets('built ${b.name}', (t) async {
      final settings = SettingsController();
      await _capture(
        t,
        'built_${b.name}',
        _Sheet('F11 · As built (real screens, ${b.name})', b, [
          _Phone('Home', 'coin chip top-left, taps through to Customize',
              _withWallet(HomeScreen(settings: settings))),
          _Phone('Customize · Themes', 'two a row',
              CustomizeScreen(settings: settings, wallet: _wallet())),
          _Phone('Customize · Backgrounds', 'three a row',
              CustomizeScreen(
                  settings: settings, wallet: _wallet(), backgrounds: true)),
          _Phone('Theme preview', 'tap a theme: big board, pieces, Buy',
              ThemePreviewScreen(
                  settings: settings, wallet: _wallet(), initialId: 'candy')),
          _Phone('Settings', 'one Customize row',
              _withWallet(SettingsScreen(settings: settings))),
          _Phone('Results', 'just "+N coins", bigger',
              Scaffold(
                body: Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: GameResultView(
                    winnerName: 'Hana',
                    accent: _red,
                    standings: _standings,
                    onRematch: () {},
                    onBackToMenu: () {},
                    coinsEarned: 45,
                  ),
                ),
              )),
        ]),
        phones: 6,
      );
    });

    testWidgets('double ${b.name}', (t) async {
      await _capture(
        t,
        'double_${b.name}',
        _Sheet('F7 (not built) · Watch an ad to double the coins (${b.name})',
            b, const [
          _Phone('A · beside the coins', 'a gold "▶ ×2" pill next to +45',
              _Double(inline: true)),
          _Phone('B · its own button', 'says what you get: double to +90',
              _Double(inline: false)),
        ]),
        phones: 2,
      );
    });

    testWidgets('home ${b.name}', (t) async {
      await _capture(
        t,
        'home_${b.name}',
        _Sheet('F11 · Coin chip on home, and Settings after the move '
            '(${b.name})', b, const [
          _Phone('A · top-left', 'chip opposite the gear; tap opens Customize',
              _Home(_HomeOpt.a)),
          _Phone('B · beside the gear', 'both controls together top-right',
              _Home(_HomeOpt.b)),
          _Phone('C · under the title', '"290 | Customize" pill, centred',
              _Home(_HomeOpt.c)),
          _Phone('Daily bonus (with A)', 'toast on the first open of the day, '
              'fades after ~3 s', _Home(_HomeOpt.toast)),
          _Phone('Settings', 'theme + background pickers move out; one '
              'Customize row instead', _Settings()),
        ]),
        phones: 5,
      );
    });

    testWidgets('customize ${b.name}', (t) async {
      await _capture(
        t,
        'customize_${b.name}',
        _Sheet('F11 · Customize shop: 290 coins, owns Classic + Wood '
            '(${b.name})', b, const [
          _Phone('A · grid, Themes', 'big cards two a row; tap a locked one '
              'opens the buy sheet', _Shop(body: _ThemeGrid())),
          _Phone('A · grid, Backgrounds', 'three a row; Constellation + Chalk '
              'wait for ads (F7)', _Shop(backgrounds: true, body: _BackdropGrid())),
          _Phone('B · showcase', 'tap a theme to see it big with its pieces '
              'before buying', _Shop(body: _Showcase('candy'))),
          _Phone('B · showcase, owned', 'an owned theme: one tap to equip',
              _Shop(body: _Showcase('wood'))),
          _Phone('Buy sheet', 'enough coins: confirm, then it equips',
              _Shop(body: _ThemeGrid(), overlay: _BuySheet('candy'))),
          _Phone('Not enough coins', 'says how many more and how to earn them',
              _Shop(body: _ThemeGrid(), overlay: _BuySheet('neon'))),
        ]),
        phones: 6,
      );
    });

    testWidgets('results ${b.name}', (t) async {
      await _capture(
        t,
        'results_${b.name}',
        _Sheet('F11 · "+N coins" on the results view (${b.name})', b, const [
          _Phone('A · card, a win', 'online / pass-and-play win vs 2: counts '
              'up from 0', _Result(_ResOpt.cardWin)),
          _Phone('A · card, vs bots', 'bots-only match pays half, and says so',
              _Result(_ResOpt.cardBots)),
          _Phone('A · card, not 1st', 'finishing still pays +10',
              _Result(_ResOpt.cardLost)),
          _Phone('B · one line', 'smaller: a pill just above Rematch',
              _Result(_ResOpt.compact)),
        ]),
        phones: 4,
      );
    });
  }
}

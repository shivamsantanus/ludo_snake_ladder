// Review renders: rewarded ads (F7).
//
//   flutter test tool/screenshots/mockup_f7_test.dart
//
// Mockup only. The result view, home and Customize shop underneath are the
// REAL ones; the ad buttons, the bonus card and the watch-to-unlock sheet are
// stand-ins drawn here (coin icon and backdrop thumbnails are the real
// widgets), so options can be compared without touching lib/.
//
// opens screenshots/mockups/f7/{results,bonus,unlock,built}_{light,dark}.png
// (`built` = the real widgets as shipped, after the user's 2026-12-20 change:
// the buttons say "Get 2×", never "watch an ad")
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
import 'package:ludo_snake_ladder/cosmetics/cosmetic_catalog.dart';
import 'package:ludo_snake_ladder/economy/coin_widgets.dart';
import 'package:ludo_snake_ladder/economy/reward_rules.dart';
import 'package:ludo_snake_ladder/economy/wallet_controller.dart';
import 'package:ludo_snake_ladder/screens/customize_screen.dart';
import 'package:ludo_snake_ladder/screens/home_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/game_result_view.dart';

const _phone = Size(360, 800);
const _pad = EdgeInsets.only(top: 24, bottom: 16);
const _red = AppColors.playerRed;
const _amber = Color(0xFFC98A06);

TextStyle _t(double size, FontWeight w, Color c) => TextStyle(
    fontFamily: AppTextStyles.fontFamily,
    fontSize: size,
    fontWeight: w,
    color: c);

WalletController _wallet() => WalletController(
    coins: 290,
    owned: const {'wood', 'bg-felt'},
    lastDaily: DateTime.now(),
    streak: 1);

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

// ---------------------------------------------------------------------------
// Shared bits
// ---------------------------------------------------------------------------

/// The gold "▶ <label>" button. [soft] = gold-tinted outline instead of
/// solid gold; [off] = greyed, not tappable.
Widget _adButton(BuildContext context, String label,
    {bool soft = false, bool off = false, double height = 52}) {
  final p = context.palette;
  final fg = off ? p.inkSoft : CoinColors.onGold;
  return Container(
    height: height,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: off
          ? p.paperDeep
          : soft
              ? CoinColors.gold.withValues(alpha: 0.18)
              : CoinColors.gold,
      borderRadius: AppRadii.buttonRadius,
      border: soft && !off
          ? Border.all(color: CoinColors.gold, width: 1.6)
          : null,
    ),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(off ? Icons.schedule_rounded : Icons.smart_display_rounded,
            color: soft && !off ? p.ink : fg, size: 22),
        const SizedBox(width: 7),
        Text(label,
            style: _t(16, FontWeight.w900, soft && !off ? p.ink : fg)),
      ]),
    ),
  );
}

Widget _doubledTag() => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.check_rounded, size: 15, color: Colors.white),
        const SizedBox(width: 3),
        Text('Doubled', style: _t(12.5, FontWeight.w900, Colors.white)),
      ]),
    );

/// A stand-in snack bar at the bottom of a phone.
Widget _snack(String text) => Positioned(
      left: 14,
      right: 14,
      bottom: 16 + _pad.bottom,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFF322B26),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(text, style: _t(14, FontWeight.w600, Colors.white)),
      ),
    );

// ---------------------------------------------------------------------------
// Results view
// ---------------------------------------------------------------------------

enum _Res { offer, doubled, cap, noVideo }

/// The real result view with a stand-in bottom area pinned over its own.
class _Results extends StatelessWidget {
  final _Res state;
  const _Results(this.state);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bg = Theme.of(context).scaffoldBackgroundColor;
    final doubled = state == _Res.doubled;
    final coins = Container(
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
        Text(doubled ? '+90 coins' : '+45 coins',
            style: AppTextStyles.display.copyWith(fontSize: 24, color: p.ink)),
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
              Stack(clipBehavior: Clip.none, children: [
                coins,
                if (doubled)
                  Positioned(right: -14, top: -12, child: _doubledTag()),
              ]),
              const SizedBox(height: 12),
              switch (state) {
                _Res.offer ||
                _Res.noVideo =>
                  _adButton(context, 'Watch an ad: double to +90'),
                _Res.doubled => const SizedBox(height: 52),
                _Res.cap => _adButton(
                    context, 'Daily videos used up · back tomorrow',
                    off: true),
              },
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
        if (state == _Res.noVideo)
          _snack('No video available right now. Try again later.'),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Daily bonus popup
// ---------------------------------------------------------------------------

enum _Bonus { underCollect, adFirst, doubled }

/// Real home behind a stand-in of the F11 bonus card at rest (day 2, +25).
class _BonusCard extends StatelessWidget {
  final _Bonus opt;
  const _BonusCard(this.opt);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    const day = 2;
    final amount = RewardRules.dailyBonus(day);
    final doubled = opt == _Bonus.doubled;
    final collect = Container(
      height: 54,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
          color: CoinColors.gold, borderRadius: AppRadii.buttonRadius),
      child: Text(doubled ? 'Collect +${amount * 2}' : 'Collect',
          style: _t(18, FontWeight.w900, CoinColors.onGold)),
    );
    final buttons = switch (opt) {
      _Bonus.underCollect => [
          collect,
          const SizedBox(height: 10),
          _adButton(context, 'Watch an ad: double to +${amount * 2}',
              soft: true, height: 48),
        ],
      _Bonus.adFirst => [
          _adButton(context, 'Watch an ad: double to +${amount * 2}',
              height: 54),
          const SizedBox(height: 6),
          SizedBox(
            height: 40,
            child: Center(
              child: Text('Just collect +$amount',
                  style: _t(15, FontWeight.w800, p.inkSoft)),
            ),
          ),
        ],
      _Bonus.doubled => [collect],
    };
    return Stack(children: [
      Positioned.fill(
          child: WalletScope(
              wallet: _wallet(),
              child: HomeScreen(settings: SettingsController()))),
      Positioned.fill(
          child: ColoredBox(color: Colors.black.withValues(alpha: 0.6))),
      Center(
        child: SizedBox(
          width: 312,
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
                      blurRadius: 30),
                ],
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('DAILY BONUS',
                    style: _t(13, FontWeight.w900, _amber)
                        .copyWith(letterSpacing: 2.5)),
                const SizedBox(height: 4),
                Stack(clipBehavior: Clip.none, children: [
                  Text('+${doubled ? amount * 2 : amount}',
                      style: _t(54, FontWeight.w900, p.ink)
                          .copyWith(height: 1.05)),
                  if (doubled)
                    Positioned(right: -104, top: 18, child: _doubledTag()),
                ]),
                Text('coins', style: _t(16, FontWeight.w700, p.inkSoft)),
                const SizedBox(height: 16),
                Row(children: [
                  for (var d = 1; d <= 7; d++) ...[
                    if (d > 1) const SizedBox(width: 5),
                    Expanded(child: _day(p, d, day)),
                  ],
                ]),
                const SizedBox(height: 10),
                Text('Day $day in a row! Tomorrow: '
                    '+${RewardRules.dailyBonus(day + 1)}',
                    style: _t(13, FontWeight.w600, p.inkSoft)),
                const SizedBox(height: 16),
                ...buttons,
              ]),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: -10,
              child: SizedBox(
                height: 170,
                child: Stack(alignment: Alignment.center, children: [
                  Container(
                    width: 220,
                    height: 220,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [
                        const Color(0xFFFFE27A).withValues(alpha: 0.8),
                        const Color(0xFFFFE27A).withValues(alpha: 0),
                      ]),
                    ),
                  ),
                  const CoinIcon(size: 112),
                ]),
              ),
            ),
          ]),
        ),
      ),
    ]);
  }

  Widget _day(AppPalette p, int d, int today) {
    final past = d < today;
    final now = d == today;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        color: past
            ? CoinColors.gold.withValues(alpha: 0.85)
            : now
                ? CoinColors.gold.withValues(alpha: 0.22)
                : p.paperDeep,
        borderRadius: BorderRadius.circular(10),
        border: now ? Border.all(color: CoinColors.gold, width: 2) : null,
      ),
      child: Column(children: [
        Text('D$d',
            style:
                _t(10, FontWeight.w800, past ? CoinColors.onGold : p.inkSoft)),
        const SizedBox(height: 2),
        SizedBox(
          height: 16,
          child: past
              ? const Icon(Icons.check_rounded,
                  size: 16, color: CoinColors.onGold)
              : Text('${RewardRules.dailyBonus(d)}',
                  style: _t(12, FontWeight.w900, now ? p.ink : p.inkSoft)),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Watch-to-unlock (Constellation, Chalk)
// ---------------------------------------------------------------------------

enum _Unlock { start, partway, done, cap }

/// The real shop's Backgrounds tab with a stand-in unlock sheet over it.
class _UnlockSheet extends StatelessWidget {
  final _Unlock state;
  const _UnlockSheet(this.state);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final item =
        CosmeticCatalog.backdrops.firstWhere((i) => i.id == 'bg-constellation');
    final watched = switch (state) {
      _Unlock.start => 0,
      _Unlock.partway => 1,
      _Unlock.done => 3,
      _Unlock.cap => 2,
    };
    final done = state == _Unlock.done;
    return Stack(children: [
      Positioned.fill(
        child: CustomizeScreen(
            settings: SettingsController(),
            wallet: _wallet(),
            backgrounds: true),
      ),
      Positioned.fill(
          child: ColoredBox(color: Colors.black.withValues(alpha: 0.45))),
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        child: Container(
          padding: EdgeInsets.fromLTRB(22, 12, 22, 18 + _pad.bottom),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: p.surfaceLine, borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 16),
            Row(children: [
              BackdropPreview(skin: item.skin, size: const Size(84, 76)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(done ? 'Constellation unlocked!' : item.name,
                          style: _t(20, FontWeight.w900, p.ink)),
                      const SizedBox(height: 4),
                      Text('Background behind the game screens',
                          style: _t(12.5, FontWeight.w500, p.inkSoft)),
                    ]),
              ),
            ]),
            const SizedBox(height: 18),
            // Progress: one dot per video.
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0)
                  Container(
                    width: 34,
                    height: 3,
                    color: i <= watched - 0
                        ? (i < watched ? CoinColors.gold : p.surfaceLine)
                        : p.surfaceLine,
                  ),
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < watched ? CoinColors.gold : p.paperDeep,
                    border: i == watched && !done
                        ? Border.all(color: CoinColors.gold, width: 2)
                        : null,
                  ),
                  child: i < watched
                      ? const Icon(Icons.check_rounded,
                          size: 20, color: CoinColors.onGold)
                      : Icon(Icons.smart_display_rounded,
                          size: 18, color: p.inkSoft),
                ),
              ],
            ]),
            const SizedBox(height: 10),
            Text(
              switch (state) {
                _Unlock.start => 'Watch 3 short videos to unlock it.',
                _Unlock.partway => '1 of 3 watched. Your progress is kept.',
                _Unlock.done => 'It\'s yours to keep.',
                _Unlock.cap => '2 of 3 watched. You\'ve used today\'s '
                    '${5} videos.',
              },
              textAlign: TextAlign.center,
              style: _t(14, FontWeight.w600, p.inkSoft),
            ),
            const SizedBox(height: 16),
            switch (state) {
              _Unlock.start => _adButton(context, 'Watch video 1 of 3'),
              _Unlock.partway => _adButton(context, 'Watch video 2 of 3'),
              _Unlock.done => Container(
                  height: 52,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: AppRadii.buttonRadius),
                  child: Text('Equip',
                      style: _t(16, FontWeight.w800, Colors.white)),
                ),
              _Unlock.cap =>
                _adButton(context, 'Come back tomorrow', off: true),
            },
            const SizedBox(height: 6),
            SizedBox(
              height: 40,
              child: Center(
                child: Text(done ? 'Later' : 'Not now',
                    style: _t(15, FontWeight.w700, p.inkSoft)),
              ),
            ),
          ]),
        ),
      ),
    ]);
  }
}

/// A close-up of the pill under an ad item's tile as videos are watched.
class _Pills extends StatelessWidget {
  const _Pills();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final item = CosmeticCatalog.backdrops
        .firstWhere((i) => i.id == 'bg-constellation');
    Widget pill(String text, {bool on = false, bool fresh = false}) =>
        Container(
          height: 26,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on
                ? AppColors.primary.withValues(alpha: 0.16)
                : fresh
                    ? p.paperDeep
                    : CoinColors.gold.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(16),
            border: on || fresh
                ? null
                : Border.all(
                    color: CoinColors.gold.withValues(alpha: 0.6), width: 1.3),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(on ? Icons.check_rounded : Icons.smart_display_rounded,
                size: 15, color: on ? AppColors.primary : p.inkSoft),
            const SizedBox(width: 3),
            Text(text,
                style: _t(12, FontWeight.w800,
                    on ? AppColors.primary : p.ink)),
          ]),
        );
    Widget tile(String caption, Widget pill, {bool locked = true}) => Column(
          children: [
            Container(
              width: 104,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.surfaceLine),
              ),
              child: Column(children: [
                Stack(children: [
                  BackdropPreview(skin: item.skin, size: const Size(92, 80)),
                  if (locked)
                    Positioned(
                      right: 4,
                      top: 4,
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            shape: BoxShape.circle),
                        child: const Icon(Icons.lock_rounded,
                            size: 12, color: Colors.white),
                      ),
                    ),
                ]),
                const SizedBox(height: 5),
                Text('Constellation',
                    style: _t(12.5, FontWeight.w700, p.ink)),
                const SizedBox(height: 8),
                pill,
              ]),
            ),
            const SizedBox(height: 6),
            Text(caption, style: _t(12, FontWeight.w600, p.inkSoft)),
          ],
        );
    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 60, 20, 20),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('The tile in the Backgrounds grid',
                  style: _t(17, FontWeight.w900, p.ink)),
              const SizedBox(height: 4),
              Text('Its pill counts the videos watched. Tapping it opens '
                  'the sheet.',
                  style: _t(13, FontWeight.w500, p.inkSoft)),
              const SizedBox(height: 22),
              Wrap(spacing: 14, runSpacing: 18, children: [
                tile('now (F11)', pill('×3', fresh: true)),
                tile('F7: none yet', pill('0/3')),
                tile('F7: one watched', pill('1/3')),
                tile('F7: two watched', pill('2/3')),
                tile('unlocked + on', pill('On', on: true), locked: false),
              ]),
            ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Sheet + capture (as in mockup_f11_test.dart)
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
}

String get _out => '${Directory.current.path}/screenshots/mockups/f7';

Future<void> _capture(WidgetTester tester, String name, Widget sheet,
    {required int phones}) async {
  debugDisableShadows = false;
  try {
    final surface =
        Size(phones * (_phone.width + 24) + 40, _phone.height + 150);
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

void main() {
  setUpAll(_loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    HomeScreen.debugResetIntro();
  });

  for (final b in Brightness.values) {
    testWidgets('built ${b.name}', (t) async {
      Widget result({required bool doubled}) => WalletScope(
            wallet: _wallet(),
            child: Scaffold(
              body: Padding(
                padding: const EdgeInsets.only(top: 24),
                child: GameResultView(
                  winnerName: 'Hana',
                  accent: _red,
                  standings: _standings,
                  onRematch: () {},
                  onBackToMenu: () {},
                  coinsEarned: 45,
                  coinsDoubled: doubled,
                  onDoubleCoins: () {},
                ),
              ),
            ),
          );
      final progress = WalletController(
          coins: 290,
          owned: const {'wood', 'bg-felt'},
          lastDaily: DateTime.now(),
          streak: 1,
          adProgress: const {'bg-constellation': 1});
      await _capture(
        t,
        'built_${b.name}',
        _Sheet('F7 · As built (real widgets, ${b.name})', b, [
          _Phone('Results', 'Get 2× under the coins', result(doubled: false)),
          _Phone('Results, doubled', 'after the video', result(doubled: true)),
          _Phone('Backgrounds', 'Constellation 1/3, Chalk 0/3',
              WalletScope(
                wallet: progress,
                child: CustomizeScreen(
                    settings: SettingsController(),
                    wallet: progress,
                    backgrounds: true),
              )),
        ]),
        phones: 3,
      );
    });

    testWidgets('results ${b.name}', (t) async {
      await _capture(
        t,
        'results_${b.name}',
        _Sheet('F7 · Double the match\'s coins (your pick B), its states '
            '(${b.name})', b, const [
          _Phone('Offer', 'shown when the match paid coins and an ad is '
              'loaded', _Results(_Res.offer)),
          _Phone('After the ad', 'paid again in onUserEarnedReward; the line '
              'counts up to +90, the button goes', _Results(_Res.doubled)),
          _Phone('5 used today', 'the shared daily cap is used up',
              _Results(_Res.cap)),
          _Phone('No video', 'nothing loaded in time: a message, the button '
              'stays', _Results(_Res.noVideo)),
        ]),
        phones: 4,
      );
    });

    testWidgets('bonus ${b.name}', (t) async {
      await _capture(
        t,
        'bonus_${b.name}',
        _Sheet('F7 · Double the daily bonus in its popup (${b.name})', b,
            const [
          _Phone('A · under Collect', 'Collect stays the main button; the ad '
              'is a lighter one under it', _BonusCard(_Bonus.underCollect)),
          _Phone('B · ad first', 'the ad is the gold button; "Just collect" '
              'under it', _BonusCard(_Bonus.adFirst)),
          _Phone('After the ad (either)', 'the amount shows doubled; Collect '
              'flies the coins to the chip', _BonusCard(_Bonus.doubled)),
        ]),
        phones: 3,
      );
    });

    testWidgets('unlock ${b.name}', (t) async {
      await _capture(
        t,
        'unlock_${b.name}',
        _Sheet('F7 · Watch to unlock Constellation / Chalk (3 videos each, '
            '${b.name})', b, const [
          _Phone('Tile pill', 'the count shows on the grid', _Pills()),
          _Phone('Tap the tile', 'replaces "Coming soon"',
              _UnlockSheet(_Unlock.start)),
          _Phone('After one video', 'progress is saved; come back any time',
              _UnlockSheet(_Unlock.partway)),
          _Phone('Third video done', 'owned for good; Equip puts it on',
              _UnlockSheet(_Unlock.done)),
          _Phone('5 used today', 'shared cap reached mid-way',
              _UnlockSheet(_Unlock.cap)),
        ]),
        phones: 5,
      );
    });
  }
}

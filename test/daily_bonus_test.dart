import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ludo_snake_ladder/core/settings_controller.dart';
import 'package:ludo_snake_ladder/economy/daily_bonus_popup.dart';
import 'package:ludo_snake_ladder/economy/wallet_controller.dart';
import 'package:ludo_snake_ladder/screens/home_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';

final _popup = find.byType(DailyBonusPopup);
final _chip = find.byKey(const ValueKey('coin-chip'));
final _collect = find.byKey(const ValueKey('daily-collect'));

Future<void> _home(WidgetTester t, WalletController wallet,
    {bool still = false}) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  HomeScreen.debugResetIntro();
  final settings = SettingsController();
  Widget app = MaterialApp(
    theme: AppTheme.light,
    home: HomeScreen(settings: settings),
  );
  if (still) {
    app = MediaQuery(
      data: const MediaQueryData(size: Size(360, 800), disableAnimations: true),
      child: app,
    );
  }
  await t.pumpWidget(SettingsScope(
    settings: settings,
    child: WalletScope(wallet: wallet, child: app),
  ));
  await t.pump();
}

/// Runs the home intro (2.2 s) and the whole popup intro (2.1 s).
Future<void> _throughIntros(WidgetTester t) async {
  await t.pump(const Duration(milliseconds: 2400));
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 400));
  }
}

String _chipText(WidgetTester t) => t
    .widgetList<Text>(find.descendant(of: _chip, matching: find.byType(Text)))
    .single
    .data!;

Future<void> _end(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 1));
}

DateTime _daysAgo(int n) => DateTime.now().subtract(Duration(days: n));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('first visit of the day: popup, Collect, coins reach the chip',
      (t) async {
    final wallet = WalletController(coins: 290);
    await _home(t, wallet);
    // Not over the opening animation.
    expect(_popup, findsNothing);
    await _throughIntros(t);

    expect(_popup, findsOneWidget);
    expect(find.text('DAILY BONUS'), findsOneWidget);
    expect(find.text('+20'), findsOneWidget);
    expect(find.text('Come back tomorrow for +25'), findsOneWidget);
    // Paid already (safe if the app closes), shown on the chip only later.
    expect(wallet.coins, 310);
    expect(wallet.streak, 1);
    expect(_chipText(t), '290');

    await t.tap(_collect);
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(_chipText(t), '290', reason: 'coins still flying');
    await t.pump(const Duration(milliseconds: 400)); // land
    await t.pump(const Duration(milliseconds: 300));
    final mid = int.parse(_chipText(t));
    expect(mid, inExclusiveRange(290, 310), reason: 'counting up');
    await t.pump(const Duration(milliseconds: 700));
    await t.pump(const Duration(milliseconds: 300));
    expect(_popup, findsNothing);
    expect(_chipText(t), '310');
    await _end(t);
  });

  testWidgets('no popup when today was already paid', (t) async {
    final wallet =
        WalletController(coins: 50, lastDaily: DateTime.now(), streak: 4);
    await _home(t, wallet);
    await _throughIntros(t);
    expect(_popup, findsNothing);
    expect(wallet.coins, 50);
    await _end(t);
  });

  testWidgets('a streak shows past days ticked and tomorrow\'s amount',
      (t) async {
    final wallet =
        WalletController(coins: 0, lastDaily: _daysAgo(1), streak: 2);
    await _home(t, wallet);
    await _throughIntros(t);
    expect(find.text('+30'), findsOneWidget);
    expect(find.text('Day 3 in a row! Tomorrow: +35'), findsOneWidget);
    for (final d in [1, 2]) {
      expect(
          find.descendant(
              of: find.byKey(ValueKey('daily-day-$d')),
              matching: find.byIcon(Icons.check_rounded)),
          findsOneWidget);
    }
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('daily-day-3')),
            matching: find.text('30')),
        findsOneWidget);
    await _end(t);
  });

  testWidgets('past day 7 the top amount stays on the last box', (t) async {
    final wallet =
        WalletController(coins: 0, lastDaily: _daysAgo(1), streak: 8);
    await _home(t, wallet);
    await _throughIntros(t);
    expect(find.text('+50'), findsOneWidget);
    expect(find.text('Day 9 in a row! Tomorrow: +50'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(6));
    await _end(t);
  });

  testWidgets('a missed day starts the streak again', (t) async {
    final wallet =
        WalletController(coins: 0, lastDaily: _daysAgo(2), streak: 5);
    await _home(t, wallet);
    await _throughIntros(t);
    expect(find.text('+20'), findsOneWidget);
    expect(wallet.streak, 1);
    await _end(t);
  });

  testWidgets('reduce motion: shown at rest, Collect closes at once',
      (t) async {
    final wallet = WalletController(coins: 100);
    await _home(t, wallet, still: true);
    await t.pump();
    expect(_popup, findsOneWidget);
    expect(find.text('+20'), findsOneWidget, reason: 'no count-up');
    expect(_chipText(t), '100');
    await t.tap(_collect);
    await t.pump();
    await t.pump();
    expect(_popup, findsNothing);
    expect(_chipText(t), '120');
    await _end(t);
  });

  testWidgets('Back collects instead of leaving the app', (t) async {
    final wallet = WalletController(coins: 0);
    await _home(t, wallet);
    await _throughIntros(t);
    expect(_popup, findsOneWidget);
    await t.binding.handlePopRoute();
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 400));
    }
    expect(_popup, findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(_chipText(t), '20');
    await _end(t);
  });

  testWidgets('tapping Collect early skips the rest of the intro', (t) async {
    final wallet = WalletController(coins: 0);
    await _home(t, wallet);
    await t.pump(const Duration(milliseconds: 2400)); // popup just opened
    await t.pump(const Duration(milliseconds: 300));
    expect(_popup, findsOneWidget);
    await t.tap(_collect, warnIfMissed: false);
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 400));
    }
    expect(_popup, findsNothing);
    expect(_chipText(t), '20');
    await _end(t);
  });
}

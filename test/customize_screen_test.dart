import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ludo_snake_ladder/core/models/player.dart';
import 'package:ludo_snake_ladder/core/settings_controller.dart';
import 'package:ludo_snake_ladder/cosmetics/dice_styles.dart';
import 'package:ludo_snake_ladder/cosmetics/token_previews.dart';
import 'package:ludo_snake_ladder/cosmetics/token_skin.dart';
import 'package:ludo_snake_ladder/cosmetics/token_styles.dart';
import 'package:ludo_snake_ladder/cosmetics/cosmetic_catalog.dart';
import 'package:ludo_snake_ladder/economy/coin_widgets.dart';
import 'package:ludo_snake_ladder/economy/match_coins.dart';
import 'package:ludo_snake_ladder/economy/wallet_controller.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_game.dart';
import 'package:ludo_snake_ladder/games/ludo/ludo_screen.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_game.dart';
import 'package:ludo_snake_ladder/games/snake_and_ladder/snake_ladder_screen.dart';
import 'package:ludo_snake_ladder/screens/customize_screen.dart';
import 'package:ludo_snake_ladder/screens/home_screen.dart';
import 'package:ludo_snake_ladder/screens/settings_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/game_result_view.dart';

Widget _app(Widget home,
        {required SettingsController settings,
        required WalletController wallet}) =>
    SettingsScope(
      settings: settings,
      child: WalletScope(
        wallet: wallet,
        child: MaterialApp(theme: AppTheme.light, home: home),
      ),
    );

Future<void> _open(WidgetTester tester, SettingsController settings,
    WalletController wallet) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app(
    CustomizeScreen(settings: settings, wallet: wallet),
    settings: settings,
    wallet: wallet,
  ));
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, String key) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  // Not pumpAndSettle: the theme preview's highlight loops forever.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

const _p = [
  Player(id: 'a', name: 'Ann', color: Colors.red),
  Player(id: 'b', name: 'Ben', color: Colors.green),
  Player(id: 'c', name: 'Bot', color: Colors.blue, isBot: true),
];

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Customize shop', () {
    testWidgets('lists every theme two a row, with the balance', (t) async {
      final wallet = WalletController(coins: 290);
      await _open(t, SettingsController(), wallet);
      expect(find.text('290'), findsOneWidget);
      final first = t.getRect(find.byKey(const ValueKey('shop-theme-classic')));
      final second = t.getRect(find.byKey(const ValueKey('shop-theme-wood')));
      expect(second.top, first.top, reason: 'same row');
      final third = t.getRect(find.byKey(const ValueKey('shop-theme-neon')));
      expect(third.top, greaterThan(first.top));
      for (final b in CosmeticCatalog.boards) {
        await t.ensureVisible(find.byKey(ValueKey('shop-theme-${b.id}')));
      }
    });

    testWidgets('a locked theme: preview → buy → confirm → owned + equipped',
        (t) async {
      final settings = SettingsController();
      final wallet = WalletController(coins: 290);
      await _open(t, settings, wallet);

      await _tap(t, 'shop-theme-candy');
      expect(find.byType(ThemePreviewScreen), findsOneWidget);
      expect(find.text('Buy for '), findsOneWidget);

      await _tap(t, 'theme-preview-action');
      expect(find.text('Buy Candy?'), findsOneWidget);
      expect(find.text('You\'ll have 40 coins left.'), findsOneWidget);

      // Not now leaves everything alone.
      await _tap(t, 'buy-cancel');
      expect(wallet.coins, 290);
      expect(wallet.owns('candy'), isFalse);

      await _tap(t, 'theme-preview-action');
      await _tap(t, 'buy-confirm');
      expect(wallet.coins, 40);
      expect(wallet.owns('candy'), isTrue);
      expect(settings.boardThemeId, 'candy');
      expect(find.text('Equipped'), findsOneWidget);
    });

    testWidgets('short of coins: says how many more, buys nothing',
        (t) async {
      final settings = SettingsController();
      final wallet = WalletController(coins: 290);
      await _open(t, settings, wallet);
      await _tap(t, 'shop-theme-neon');
      await _tap(t, 'theme-preview-action');
      expect(find.text('You need 110 more coins'), findsOneWidget);
      expect(find.byKey(const ValueKey('buy-confirm')), findsNothing);
      await _tap(t, 'buy-ok');
      expect(wallet.coins, 290);
      expect(settings.boardThemeId, 'classic');
    });

    testWidgets('an owned theme equips from its preview', (t) async {
      final settings = SettingsController();
      final wallet = WalletController(owned: ['wood']);
      await _open(t, settings, wallet);
      await _tap(t, 'shop-theme-wood');
      await _tap(t, 'theme-preview-action');
      expect(settings.boardThemeId, 'wood');
    });

    testWidgets('the preview shows each theme\'s pieces; the strip swaps',
        (t) async {
      final wallet = WalletController();
      await _open(t, SettingsController(), wallet);
      await _tap(t, 'shop-theme-classic');
      DiceStylePreview dice() =>
          t.widget<DiceStylePreview>(find.byType(DiceStylePreview));
      HighlightPreview glow() =>
          t.widget<HighlightPreview>(find.byType(HighlightPreview));
      expect(dice().style, DiceStyle.bevel);
      await _tap(t, 'theme-preview-strip-neon');
      expect(dice().style, DiceStyle.tubes);
      expect(glow().highlight, TokenHighlight.glow);
      expect(glow().style, isA<NeonTokenStyle>());
      await _tap(t, 'theme-preview-strip-ocean');
      expect(dice().style, DiceStyle.pearl);
    });

    testWidgets('backgrounds: owned equips at once, locked opens the sheet',
        (t) async {
      final settings = SettingsController();
      final wallet = WalletController(coins: 100);
      await _open(t, settings, wallet);
      await _tap(t, 'shop-tab-backgrounds');

      await _tap(t, 'shop-backdrop-bg-oak');
      expect(settings.backdropId, 'bg-oak');

      await _tap(t, 'shop-backdrop-bg-felt');
      expect(find.text('Buy Green felt?'), findsOneWidget);
      await _tap(t, 'buy-confirm');
      expect(wallet.coins, 25);
      expect(settings.backdropId, 'bg-felt');
    });

    testWidgets('an ad-only background says it unlocks with videos',
        (t) async {
      final settings = SettingsController();
      final wallet = WalletController(coins: 1000);
      await _open(t, settings, wallet);
      await _tap(t, 'shop-tab-backgrounds');
      await _tap(t, 'shop-backdrop-bg-chalk');
      expect(find.textContaining('watching 3 videos'), findsOneWidget);
      expect(find.byKey(const ValueKey('buy-confirm')), findsNothing);
      await _tap(t, 'buy-ok');
      expect(wallet.coins, 1000);
      expect(settings.backdropId, isNot('bg-chalk'));
    });
  });

  group('entry points', () {
    testWidgets('home shows the coin chip; tapping it opens Customize',
        (t) async {
      HomeScreen.debugResetIntro();
      final settings = SettingsController();
      // Today's bonus already taken, so no popup.
      final wallet =
          WalletController(coins: 75, lastDaily: DateTime.now(), streak: 1);
      await t.pumpWidget(_app(HomeScreen(settings: settings),
          settings: settings, wallet: wallet));
      await t.pump(const Duration(seconds: 3));
      final chip = find.byKey(const ValueKey('coin-chip'));
      expect(chip, findsOneWidget);
      expect(find.descendant(of: chip, matching: find.text('75')),
          findsOneWidget);
      // Top-left (user, F11).
      expect(t.getCenter(chip).dx, lessThan(400));
      await t.tap(chip);
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byType(CustomizeScreen), findsOneWidget);
    });

    testWidgets('Settings has one Customize row instead of the pickers',
        (t) async {
      final settings = SettingsController();
      final wallet = WalletController(coins: 75);
      await t.pumpWidget(_app(SettingsScreen(settings: settings),
          settings: settings, wallet: wallet));
      expect(find.text('Game theme'), findsNothing);
      expect(find.text('Background'), findsNothing);
      await t.tap(find.byKey(const ValueKey('settings-customize')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      expect(find.byType(CustomizeScreen), findsOneWidget);
    });
  });

  group('match coins', () {
    test('pass-and-play with two people: a human win pays full', () {
      final w = WalletController();
      final paid = payMatch(w,
          players: _p, winnerId: 'b', localPlayerId: null);
      expect(paid!.total, 10 + 25 + 10);
      expect(w.coins, 45);
    });

    test('one human vs bots pays half; a bot win pays only the finish', () {
      final players = [_p[0], _p[2]];
      final w = WalletController();
      expect(
          payMatch(w, players: players, winnerId: 'c', localPlayerId: null)!
              .total,
          5);
    });

    test('online: only this device\'s seat counts', () {
      final w = WalletController();
      expect(
          payMatch(w, players: _p, winnerId: 'b', localPlayerId: 'a')!.total,
          10);
      expect(
          payMatch(w, players: _p, winnerId: 'a', localPlayerId: 'a')!.total,
          45);
    });

    test('nothing for a player who left, or with no wallet', () {
      final w = WalletController();
      expect(
          payMatch(w,
              players: _p,
              winnerId: 'b',
              localPlayerId: 'a',
              localPlayerLeft: true),
          isNull);
      expect(payMatch(null, players: _p, winnerId: 'a', localPlayerId: 'a'),
          isNull);
      expect(w.coins, 0);
    });

    testWidgets('the results view shows "+N coins", counting up', (t) async {
      await t.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: GameResultView(
            winnerName: 'Ann',
            accent: Colors.red,
            standings: const [],
            onBackToMenu: () {},
            coinsEarned: 45,
          ),
        ),
      ));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('+45 coins'), findsNothing, reason: 'still counting');
      await t.pump(const Duration(seconds: 2));
      expect(find.text('+45 coins'), findsOneWidget);
      expect(find.byType(CoinIcon), findsOneWidget);
    });

    testWidgets('a Ludo match pays once, shows it, and a rematch re-arms',
        (t) async {
      final players = [_p[0], _p[1]];
      final settings = SettingsController();
      final wallet = WalletController();
      final game = LudoGame(players);
      await t.pumpWidget(_app(
          LudoScreen(players: players, existingGame: game),
          settings: settings,
          wallet: wallet));
      await t.pump();
      game.forfeit('b'); // two players: Ann wins
      await t.pump();
      await t.pump(const Duration(seconds: 2));
      expect(wallet.coins, 35);
      expect(find.text('+35 coins'), findsOneWidget);
      // Later rebuilds don't pay again.
      await t.pump(const Duration(seconds: 1));
      expect(wallet.coins, 35);

      game.reset();
      await t.pump();
      game.forfeit('a');
      await t.pump();
      await t.pump(const Duration(seconds: 2));
      expect(wallet.coins, 70);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });

    testWidgets('a Snakes & Ladders match vs a bot pays half', (t) async {
      final players = [_p[0], _p[2]];
      final wallet = WalletController();
      final game = SnakeLadderGame(players);
      await t.pumpWidget(_app(
          SnakeLadderScreen(players: players, existingGame: game),
          settings: SettingsController(),
          wallet: wallet));
      await t.pump();
      game.forfeit('c');
      await t.pump();
      await t.pump(const Duration(seconds: 2));
      expect(wallet.coins, 18);
      expect(find.text('+18 coins'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });

    testWidgets('no coins line when nothing was paid', (t) async {
      await t.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: GameResultView(
            winnerName: 'Ann',
            accent: Colors.red,
            standings: const [],
            onBackToMenu: () {},
          ),
        ),
      ));
      await t.pump(const Duration(seconds: 2));
      expect(find.byKey(const ValueKey('result-coins')), findsNothing);
    });
  });
}

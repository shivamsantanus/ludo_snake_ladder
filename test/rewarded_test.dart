// F7: rewarded videos. A fake RewardedSource stands in for AdMob, so these
// cover the wallet's daily cap and item progress, "Get 2×" on the results
// view and the daily bonus, and the shop's watch-to-unlock sheet.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ludo_snake_ladder/core/ads_service.dart';
import 'package:ludo_snake_ladder/core/rewarded_ads.dart';
import 'package:ludo_snake_ladder/core/settings_controller.dart';
import 'package:ludo_snake_ladder/economy/daily_bonus_popup.dart';
import 'package:ludo_snake_ladder/economy/reward_rules.dart';
import 'package:ludo_snake_ladder/economy/rewarded_offers.dart';
import 'package:ludo_snake_ladder/economy/wallet_controller.dart';
import 'package:ludo_snake_ladder/screens/customize_screen.dart';
import 'package:ludo_snake_ladder/screens/home_screen.dart';
import 'package:ludo_snake_ladder/theme/app_theme.dart';
import 'package:ludo_snake_ladder/widgets/game_result_view.dart';

class _FakeRewarded implements RewardedSource {
  RewardedResult next = RewardedResult.rewarded;
  int shows = 0;

  @override
  bool available = true;

  @override
  void load() {}

  @override
  Future<RewardedResult> show({required VoidCallback onReward}) async {
    shows++;
    if (next == RewardedResult.rewarded) onReward();
    return next;
  }
}

late _FakeRewarded _ads;

final _double = find.byKey(const ValueKey('rewarded-double'));

Future<void> _tapKey(WidgetTester t, String key) async {
  final f = find.byKey(ValueKey(key));
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await t.pump();
  await t.pump(const Duration(milliseconds: 600));
}

/// The result view of a match that paid [coins], doubling like the game
/// screens do.
class _Results extends StatefulWidget {
  final int coins;
  const _Results(this.coins);

  @override
  State<_Results> createState() => _ResultsState();
}

class _ResultsState extends State<_Results> {
  bool doubled = false;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: GameResultView(
          winnerName: 'Ann',
          accent: Colors.red,
          standings: const [
            ResultStanding(
                rank: 1,
                name: 'Ann',
                color: Colors.red,
                detail: 'Finished',
                isWinner: true),
          ],
          onRematch: () {},
          onBackToMenu: () {},
          coinsEarned: widget.coins,
          coinsDoubled: doubled,
          onDoubleCoins: () async {
            final r = await watchForCoins(WalletScope.read(context)!,
                coins: widget.coins, reason: 'match doubled');
            if (r == RewardedResult.rewarded) setState(() => doubled = true);
          },
        ),
      );
}

Future<void> _pumpApp(WidgetTester t, Widget home,
    {required WalletController wallet, SettingsController? settings}) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  final s = settings ?? SettingsController();
  await t.pumpWidget(SettingsScope(
    settings: s,
    child: WalletScope(
      wallet: wallet,
      child: MaterialApp(theme: AppTheme.light, home: home),
    ),
  ));
  await t.pump();
  await t.pump(const Duration(seconds: 2));
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _ads = _FakeRewarded();
    AdsService.instance.rewarded = _ads;
  });
  tearDown(() => AdsService.instance.resetForTest());

  group('wallet', () {
    final day = DateTime(2026, 12, 20, 10);

    test('the daily cap is shared and resets the next day', () {
      final w = WalletController(coins: 0);
      for (var i = 0; i < RewardRules.dailyAdCap; i++) {
        expect(w.canWatchAd(day), isTrue);
        expect(w.earnRewarded(10, 'x', day), 10);
      }
      expect(w.canWatchAd(day), isFalse);
      expect(w.earnRewarded(10, 'x', day), 0, reason: 'cap reached');
      expect(w.watchedForItem('bg-chalk', day), AdUnlockResult.capReached);
      expect(w.coins, 10 * RewardRules.dailyAdCap);
      final tomorrow = day.add(const Duration(days: 1));
      expect(w.adsWatchedToday(tomorrow), 0);
      expect(w.canWatchAd(tomorrow), isTrue);
    });

    test('videos toward an item count up and the last one unlocks it', () {
      final w = WalletController();
      expect(w.owns('bg-chalk'), isFalse);
      expect(w.watchedForItem('bg-chalk', day), AdUnlockResult.progressed);
      expect(w.watchedForItem('bg-chalk', day), AdUnlockResult.progressed);
      expect(w.adProgress('bg-chalk'), 2);
      expect(w.watchedForItem('bg-chalk', day), AdUnlockResult.unlocked);
      expect(w.owns('bg-chalk'), isTrue);
      expect(w.adProgress('bg-chalk'), 0);
      expect(w.adsWatchedToday(day), 3, reason: 'item videos use the cap');
      expect(w.watchedForItem('bg-chalk', day), AdUnlockResult.notApplicable);
      expect(w.watchedForItem('wood', day), AdUnlockResult.notApplicable,
          reason: 'a coin item');
    });

    test('progress and the day count survive a reload', () async {
      final w = await WalletController.load();
      final now = DateTime.now();
      w.watchedForItem('bg-constellation', now);
      w.earnRewarded(25, 'daily bonus doubled', now);
      await w.pendingSave;
      final again = await WalletController.load();
      expect(again.adProgress('bg-constellation'), 1);
      expect(again.adsWatchedToday(now), 2);
      expect(again.coins, 25);
    });
  });

  group('results view', () {
    testWidgets('Get 2× pays the match again and shows it doubled',
        (t) async {
      final w = WalletController(coins: 45);
      await _pumpApp(t, const _Results(45), wallet: w);
      expect(find.text('Get 2× · +90'), findsOneWidget);
      await t.tap(_double);
      await t.pump();
      await t.pump(const Duration(seconds: 2));
      expect(w.coins, 90);
      expect(find.text('+90 coins'), findsOneWidget);
      expect(find.byKey(const ValueKey('coins-doubled')), findsOneWidget);
      expect(_double, findsNothing, reason: 'one double per match');
    });

    testWidgets('closing the video early pays nothing', (t) async {
      final w = WalletController(coins: 45);
      _ads.next = RewardedResult.dismissed;
      await _pumpApp(t, const _Results(45), wallet: w);
      await t.tap(_double);
      await t.pump(const Duration(seconds: 2));
      expect(w.coins, 45);
      expect(_double, findsOneWidget);
    });

    testWidgets('greys out once today\'s videos are used', (t) async {
      final w = WalletController(
          coins: 45,
          adsDay: DateTime.now(),
          adsCount: RewardRules.dailyAdCap);
      await _pumpApp(t, const _Results(45), wallet: w);
      expect(find.text('2× is back tomorrow'), findsOneWidget);
      await t.tap(_double);
      await t.pump();
      expect(_ads.shows, 0);
    });

    testWidgets('no offer where videos never play, or for 0 coins',
        (t) async {
      _ads.available = false;
      await _pumpApp(t, const _Results(45), wallet: WalletController());
      expect(_double, findsNothing);
      _ads.available = true;
      await _pumpApp(t, const _Results(0), wallet: WalletController());
      expect(_double, findsNothing);
    });
  });

  group('daily bonus', () {
    testWidgets('Get 2× under Collect doubles the bonus', (t) async {
      HomeScreen.debugResetIntro();
      final w = WalletController(
          coins: 0,
          lastDaily: DateTime.now().subtract(const Duration(days: 1)),
          streak: 1);
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final settings = SettingsController();
      await t.pumpWidget(SettingsScope(
        settings: settings,
        child: WalletScope(
          wallet: w,
          child: MaterialApp(
              theme: AppTheme.light, home: HomeScreen(settings: settings)),
        ),
      ));
      // Home intro, then the popup's own intro.
      await t.pump(const Duration(milliseconds: 2400));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 400));
      }
      expect(find.byType(DailyBonusPopup), findsOneWidget);
      expect(w.coins, 25, reason: 'day 2 paid on open');
      expect(find.text('Get 2× · +50'), findsOneWidget);
      await t.tap(_double);
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(w.coins, 50);
      expect(find.text('Collect +50'), findsOneWidget);
      expect(_double, findsNothing);
      await t.tap(find.byKey(const ValueKey('daily-collect')));
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 300));
      }
      expect(find.byType(DailyBonusPopup), findsNothing);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });

    testWidgets('no video says so in the popup and pays nothing', (t) async {
      _ads.next = RewardedResult.unavailable;
      final w = WalletController(coins: 0);
      await _pumpApp(
          t,
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showDailyBonus(context,
                  bonus: const DailyBonus(amount: 20, streakDay: 1),
                  onDouble: () => AdsService.instance.rewarded
                      .show(onReward: () => w.earn(20, 'x'))),
              child: const Text('open'),
            ),
          ),
          wallet: w);
      await t.tap(find.text('open'));
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 400));
      }
      await t.tap(_double);
      await t.pump();
      await t.pump();
      expect(find.byKey(const ValueKey('daily-unavailable')), findsOneWidget);
      expect(w.coins, 0);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });
  });

  group('shop: watch to unlock', () {
    Future<void> openChalk(WidgetTester t, SettingsController settings,
        WalletController wallet) async {
      await _pumpApp(t, CustomizeScreen(settings: settings, wallet: wallet),
          wallet: wallet, settings: settings);
      await _tapKey(t, 'shop-tab-backgrounds');
      await _tapKey(t, 'shop-backdrop-bg-chalk');
    }

    testWidgets('three videos unlock it, then Equip puts it on', (t) async {
      final settings = SettingsController();
      final wallet = WalletController(coins: 1000);
      await openChalk(t, settings, wallet);
      expect(find.text('Watch 3 short videos to unlock it.'), findsOneWidget);
      expect(find.byKey(const ValueKey('buy-confirm')), findsNothing);
      await _tapKey(t, 'video-unlock-watch');
      expect(find.text('Watch video 2 of 3'), findsOneWidget);
      expect(wallet.adProgress('bg-chalk'), 1);
      await _tapKey(t, 'video-unlock-watch');
      await _tapKey(t, 'video-unlock-watch');
      expect(wallet.owns('bg-chalk'), isTrue);
      expect(wallet.coins, 1000, reason: 'no coins spent');
      expect(find.text('Chalk unlocked!'), findsOneWidget);
      await _tapKey(t, 'video-unlock-equip');
      expect(settings.backdropId, 'bg-chalk');
    });

    testWidgets('the tile shows progress; a closed video adds none',
        (t) async {
      final settings = SettingsController();
      final wallet = WalletController(adProgress: const {'bg-chalk': 1});
      await openChalk(t, settings, wallet);
      expect(find.text('Watch video 2 of 3'), findsOneWidget);
      _ads.next = RewardedResult.dismissed;
      await _tapKey(t, 'video-unlock-watch');
      expect(wallet.adProgress('bg-chalk'), 1);
      _ads.next = RewardedResult.unavailable;
      await _tapKey(t, 'video-unlock-watch');
      expect(find.byKey(const ValueKey('video-unlock-unavailable')),
          findsOneWidget);
      await _tapKey(t, 'video-unlock-close');
      expect(find.text('1/3'), findsOneWidget, reason: 'the tile pill');
    });

    testWidgets('the daily cap stops it with "Come back tomorrow"',
        (t) async {
      final wallet = WalletController(
          adsDay: DateTime.now(), adsCount: RewardRules.dailyAdCap);
      await openChalk(t, SettingsController(), wallet);
      expect(find.text('Come back tomorrow'), findsOneWidget);
      await _tapKey(t, 'video-unlock-cap');
      expect(_ads.shows, 0);
    });
  });
}

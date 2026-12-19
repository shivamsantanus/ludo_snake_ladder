import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ludo_snake_ladder/core/settings_controller.dart';
import 'package:ludo_snake_ladder/cosmetics/cosmetic_catalog.dart';
import 'package:ludo_snake_ladder/economy/reward_rules.dart';
import 'package:ludo_snake_ladder/economy/wallet_controller.dart';

void main() {
  group('catalog unlocks (F11 decisions)', () {
    test('Classic and the None / Oak / Doodles backdrops are free', () {
      final free = {
        for (final i in CosmeticCatalog.all)
          if (i.isFree) i.id,
      };
      expect(free, {'classic', 'bg-none', 'bg-oak', 'bg-doodles'});
    });

    test('the defaults are free, so a new player owns what they wear', () {
      expect(CosmeticCatalog.board(CosmeticCatalog.defaultBoardId).isFree,
          isTrue);
      expect(
          CosmeticCatalog.backdrop(CosmeticCatalog.defaultBackdropId).isFree,
          isTrue);
    });

    test('every locked item has a price; ad items are reserved', () {
      for (final i in CosmeticCatalog.all.where((i) => !i.isFree)) {
        expect(i.price, greaterThan(0), reason: i.id);
      }
      final ad = CosmeticCatalog.all
          .where((i) => i.unlock == CosmeticUnlock.ad)
          .map((i) => i.id);
      expect(ad, unorderedEquals(['bg-constellation', 'bg-chalk']));
      for (final id in ['wood', 'neon', 'candy', 'ocean']) {
        expect(CosmeticCatalog.item(id)!.unlock, CosmeticUnlock.coins);
      }
    });

    test('ids are unique across all types', () {
      final ids = CosmeticCatalog.all.map((i) => i.id).toList();
      expect(ids.toSet().length, ids.length);
    });
  });

  group('RewardRules', () {
    test('finish only, against people', () {
      final r =
          RewardRules.forMatch(won: false, opponents: 3, botsOnly: false);
      expect(r.total, 10);
    });

    test('a win grows with the number of opponents', () {
      expect(
          RewardRules.forMatch(won: true, opponents: 1, botsOnly: false).total,
          35);
      expect(
          RewardRules.forMatch(won: true, opponents: 3, botsOnly: false).total,
          55);
    });

    test('bots only pays half, rounded up', () {
      expect(
          RewardRules.forMatch(won: true, opponents: 1, botsOnly: true).total,
          18);
      expect(
          RewardRules.forMatch(won: false, opponents: 1, botsOnly: true).total,
          5);
    });

    test('daily bonus climbs to day 7 then stays level', () {
      expect([for (var d = 1; d <= 9; d++) RewardRules.dailyBonus(d)],
          [20, 25, 30, 35, 40, 45, 50, 50, 50]);
    });
  });

  group('WalletController', () {
    test('free items are owned; paid and unknown ones are not', () {
      final w = WalletController();
      expect(w.owns('classic'), isTrue);
      expect(w.owns('bg-doodles'), isTrue);
      expect(w.owns('wood'), isFalse);
      expect(w.owns('no-such-item'), isFalse);
    });

    test('earn adds coins and ignores zero or negative amounts', () {
      final w = WalletController();
      expect(w.earn(30, 'test'), 30);
      expect(w.earn(0, 'test'), 0);
      expect(w.earn(-50, 'test'), 0);
      expect(w.coins, 30);
      expect(w.ledger.single.amount, 30);
    });

    test('buy: not enough coins leaves everything alone', () {
      final w = WalletController(coins: 149);
      expect(w.buy('wood'), BuyResult.notEnoughCoins);
      expect(w.coins, 149);
      expect(w.owns('wood'), isFalse);
    });

    test('buy: spends the price and owns the item', () {
      final w = WalletController(coins: 200);
      var notified = 0;
      w.addListener(() => notified++);
      expect(w.buy('wood'), BuyResult.bought);
      expect(w.coins, 50);
      expect(w.owns('wood'), isTrue);
      expect(notified, 1);
      expect(w.buy('wood'), BuyResult.alreadyOwned);
      expect(w.coins, 50);
    });

    test('buy refuses free, ad-only and unknown items', () {
      final w = WalletController(coins: 1000);
      expect(w.buy('classic'), BuyResult.alreadyOwned);
      expect(w.buy('bg-chalk'), BuyResult.notForCoins);
      expect(w.buy('nope'), BuyResult.unknownItem);
      expect(w.coins, 1000);
    });

    test('grant unlocks an ad item without coins (for F7)', () {
      final w = WalletController();
      expect(w.grant('bg-chalk', 'ads watched'), isTrue);
      expect(w.owns('bg-chalk'), isTrue);
      expect(w.grant('bg-chalk', 'ads watched'), isFalse);
      expect(w.coins, 0);
    });

    test('earnMatch pays by the rules', () {
      final w = WalletController();
      final r = w.earnMatch(won: true, opponents: 2, botsOnly: false);
      expect(r.total, 45);
      expect(w.coins, 45);
    });

    test('daily bonus: once a day, streak grows, a gap restarts it', () {
      final w = WalletController();
      final d1 = w.claimDaily(DateTime(2026, 12, 18, 9));
      expect(d1!.amount, 20);
      expect(w.claimDaily(DateTime(2026, 12, 18, 23, 59)), isNull);
      final d2 = w.claimDaily(DateTime(2026, 12, 19, 0, 1));
      expect(d2!.streakDay, 2);
      expect(d2.amount, 25);
      final d4 = w.claimDaily(DateTime(2026, 12, 21, 12));
      expect(d4!.streakDay, 1, reason: 'missed the 20th');
      expect(w.coins, 20 + 25 + 20);
    });

    test('daily bonus: crosses a month end and ignores a clock set back',
        () {
      final w = WalletController();
      w.claimDaily(DateTime(2026, 12, 31));
      expect(w.claimDaily(DateTime(2027, 1, 1))!.streakDay, 2);
      expect(w.claimDaily(DateTime(2026, 12, 30)), isNull);
    });

    test('the ledger keeps only the latest entries, newest first', () {
      final w = WalletController();
      for (var i = 1; i <= WalletController.ledgerSize + 5; i++) {
        w.earn(i, 'n$i');
      }
      expect(w.ledger.length, WalletController.ledgerSize);
      expect(w.ledger.first.reason, 'n${WalletController.ledgerSize + 5}');
    });
  });

  group('WalletController persistence', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('round-trips coins, owned items, streak and ledger', () async {
      final w = await WalletController.load();
      w.earn(300, 'test');
      w.buy('wood');
      w.claimDaily(DateTime(2026, 12, 18));
      await w.pendingSave;

      final again = await WalletController.load();
      expect(again.coins, 300 - 150 + 20);
      expect(again.owns('wood'), isTrue);
      expect(again.streak, 1);
      expect(again.claimDaily(DateTime(2026, 12, 18)), isNull);
      expect(again.claimDaily(DateTime(2026, 12, 19))!.streakDay, 2);
      expect(again.ledger.length, 4);
    });

    test('first run keeps the equipped paid items (existing players)',
        () async {
      final w = await WalletController.load(
          equipped: ['neon', 'bg-felt', 'classic', 'gone-id']);
      await w.pendingSave;
      expect(w.owns('neon'), isTrue);
      expect(w.owns('bg-felt'), isTrue);
      expect(w.ownedIds, {'neon', 'bg-felt'});

      // Later launches don't grant again, whatever is equipped.
      final later = await WalletController.load(equipped: ['ocean']);
      expect(later.owns('ocean'), isFalse);
      expect(later.owns('neon'), isTrue);
    });

    test('a broken saved value falls back safely', () async {
      SharedPreferences.setMockInitialValues({
        WalletController.coinsKey: -40,
        WalletController.ownedKey: ['wood', 'deleted-theme'],
        WalletController.lastDailyKey: 'not a date',
        WalletController.ledgerKey: ['{bad json'],
      });
      final w = await WalletController.load();
      expect(w.coins, 0);
      expect(w.ownedIds, {'wood'});
      expect(w.ledger, isEmpty);
      expect(w.claimDaily(DateTime(2026, 12, 18)), isNotNull);
    });
  });

  test('SettingsController.keepOwned swaps unowned items for defaults', () {
    final s = SettingsController(boardThemeId: 'neon', backdropId: 'bg-felt');
    final w = WalletController(owned: ['bg-felt']);
    s.keepOwned(w.owns);
    expect(s.boardThemeId, CosmeticCatalog.defaultBoardId);
    expect(s.backdropId, 'bg-felt');
  });
}

import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../cosmetics/cosmetic_catalog.dart';
import 'reward_rules.dart';

/// The coin wallet (F11): the balance, which cosmetics this device owns, the
/// daily-bonus streak, and a short ledger of recent grants for debugging.
///
/// Free catalog items are always owned and never stored. The equipped item
/// per type stays in `SettingsController` (it was there first); screens check
/// [owns] before equipping.
///
/// Two ways to build one, the same as `SettingsController`:
///  - [WalletController.load] reads `shared_preferences` and saves every
///    change. The app uses this.
///  - `WalletController()` lives in memory only, for tests and previews.
///
/// Every change goes through [earn], [buy] or [claimDaily]; none of them can
/// take the balance below zero. Persistence never crashes the app.
class WalletController extends ChangeNotifier {
  static const coinsKey = 'wallet.coins';
  static const ownedKey = 'wallet.owned';
  static const lastDailyKey = 'wallet.lastDaily';
  static const streakKey = 'wallet.streak';
  static const ledgerKey = 'wallet.ledger';
  static const adsDayKey = 'wallet.adsDay';
  static const adsCountKey = 'wallet.adsCount';
  static const adProgressKey = 'wallet.adProgress';

  /// How many recent grants the ledger keeps.
  static const ledgerSize = 20;

  int _coins;
  final Set<String> _owned;
  DateTime? _lastDaily;
  int _streak;
  final List<LedgerEntry> _ledger;
  final bool _persist;

  /// Rewarded videos paid out on [_adsDay] (F7's daily cap).
  DateTime? _adsDay;
  int _adsCount;

  /// Videos watched so far toward each ad-unlocked item.
  final Map<String, int> _adProgress;

  /// An in-memory wallet. Nothing is saved.
  WalletController({
    int coins = 0,
    Iterable<String> owned = const [],
    DateTime? lastDaily,
    int streak = 0,
    DateTime? adsDay,
    int adsCount = 0,
    Map<String, int> adProgress = const {},
  }) : this._(
          coins: coins < 0 ? 0 : coins,
          owned: _paidIds(owned),
          lastDaily: lastDaily == null ? null : _day(lastDaily),
          streak: streak,
          ledger: [],
          persist: false,
          adsDay: adsDay == null ? null : _day(adsDay),
          adsCount: adsCount,
          adProgress: Map.of(adProgress),
        );

  WalletController._({
    required int coins,
    required Set<String> owned,
    required DateTime? lastDaily,
    required int streak,
    required List<LedgerEntry> ledger,
    required bool persist,
    DateTime? adsDay,
    int adsCount = 0,
    Map<String, int> adProgress = const {},
  })  : _coins = coins,
        _owned = owned,
        _lastDaily = lastDaily,
        _streak = streak,
        _ledger = ledger,
        _persist = persist,
        _adsDay = adsDay,
        _adsCount = adsCount,
        _adProgress = Map.of(adProgress);

  /// Loads the saved wallet and returns one that saves each change.
  ///
  /// [equipped] is what the player has on when the wallet is first created
  /// (user, F11: everything was free before, so whatever is equipped then
  /// stays owned for good). It is ignored once a wallet has been saved.
  static Future<WalletController> load(
      {Iterable<String> equipped = const []}) async {
    var coins = 0;
    var owned = <String>{};
    DateTime? lastDaily;
    var streak = 0;
    var ledger = <LedgerEntry>[];
    DateTime? adsDay;
    var adsCount = 0;
    var adProgress = <String, int>{};
    var firstRun = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedOwned = prefs.getStringList(ownedKey);
      firstRun = savedOwned == null;
      owned = _paidIds(savedOwned ?? equipped);
      final c = prefs.getInt(coinsKey) ?? 0;
      coins = c < 0 ? 0 : c;
      lastDaily = DateTime.tryParse(prefs.getString(lastDailyKey) ?? '');
      if (lastDaily != null) lastDaily = _day(lastDaily);
      streak = prefs.getInt(streakKey) ?? 0;
      ledger = (prefs.getStringList(ledgerKey) ?? const <String>[])
          .map(LedgerEntry.tryParse)
          .whereType<LedgerEntry>()
          .toList();
      adsDay = DateTime.tryParse(prefs.getString(adsDayKey) ?? '');
      if (adsDay != null) adsDay = _day(adsDay);
      adsCount = prefs.getInt(adsCountKey) ?? 0;
      adProgress = _decodeProgress(prefs.getStringList(adProgressKey));
    } catch (e) {
      debugPrint('WalletController.load failed (using an empty wallet): $e');
    }
    final wallet = WalletController._(
      coins: coins,
      owned: owned,
      lastDaily: lastDaily,
      streak: streak,
      ledger: ledger,
      persist: true,
      adsDay: adsDay,
      adsCount: adsCount,
      adProgress: adProgress,
    );
    // Write the owned list straight away, so the grant above happens once.
    if (firstRun) wallet._saveOwned();
    return wallet;
  }

  /// The coin balance (never negative).
  int get coins => _coins;

  /// The ids of paid items this device owns (free items aren't listed).
  Set<String> get ownedIds => Set.unmodifiable(_owned);

  /// Recent grants, newest first.
  List<LedgerEntry> get ledger => List.unmodifiable(_ledger.reversed);

  /// The current daily streak (0 before the first bonus).
  int get streak => _streak;

  /// Whether [id] is owned: free items always are, unknown ids never.
  bool owns(String id) {
    final item = CosmeticCatalog.item(id);
    if (item == null) return false;
    return item.isFree || _owned.contains(id);
  }

  /// Adds [amount] coins for [reason] (shown in the ledger). Zero or less
  /// does nothing. Returns the amount added.
  int earn(int amount, String reason) {
    if (amount <= 0) return 0;
    _coins += amount;
    _log(amount, reason);
    notifyListeners();
    _save((prefs) => prefs.setInt(coinsKey, _coins));
    return amount;
  }

  /// Pays the coins for one finished match (see [RewardRules.forMatch]) and
  /// returns the breakdown for the results view.
  MatchReward earnMatch({
    required bool won,
    required int opponents,
    required bool botsOnly,
  }) {
    final reward = RewardRules.forMatch(
        won: won, opponents: opponents, botsOnly: botsOnly);
    earn(reward.total, won ? 'match won' : 'match finished');
    return reward;
  }

  /// Buys the item [id] with coins.
  BuyResult buy(String id) {
    final item = CosmeticCatalog.item(id);
    if (item == null) return BuyResult.unknownItem;
    if (owns(id)) return BuyResult.alreadyOwned;
    if (item.unlock != CosmeticUnlock.coins) return BuyResult.notForCoins;
    if (_coins < item.price) return BuyResult.notEnoughCoins;
    _coins -= item.price;
    _owned.add(id);
    _log(-item.price, 'bought $id');
    notifyListeners();
    _save((prefs) => prefs.setInt(coinsKey, _coins));
    _saveOwned();
    return BuyResult.bought;
  }

  /// Unlocks [id] without coins: for F7's rewarded ads once the item's ad
  /// count is reached. Returns false for unknown or already-owned items.
  bool grant(String id, String reason) {
    final item = CosmeticCatalog.item(id);
    if (item == null || owns(id)) return false;
    _owned.add(id);
    _log(0, '$reason: $id');
    notifyListeners();
    _saveOwned();
    return true;
  }

  /// Grants today's daily bonus if it hasn't been claimed yet, by the local
  /// date of [now]. A day missed restarts the streak at 1. A clock set back
  /// before the last claim grants nothing (cosmetics only, so no harder
  /// tamper checks). Returns null when there is nothing to claim.
  DailyBonus? claimDaily(DateTime now) {
    final today = _day(now);
    final last = _lastDaily;
    if (last != null && !today.isAfter(last)) return null;
    final nextDay = last != null && today.difference(last).inDays == 1;
    _streak = nextDay ? _streak + 1 : 1;
    _lastDaily = today;
    final amount = RewardRules.dailyBonus(_streak);
    _coins += amount;
    _log(amount, 'daily bonus, day $_streak');
    notifyListeners();
    _save((prefs) async {
      await prefs.setInt(coinsKey, _coins);
      await prefs.setInt(streakKey, _streak);
      return prefs.setString(lastDailyKey, _dateString(today));
    });
    return DailyBonus(amount: amount, streakDay: _streak);
  }

  // --- Rewarded videos (F7) -------------------------------------------------

  /// Rewarded videos already paid out on [now]'s local day.
  int adsWatchedToday(DateTime now) =>
      _adsDay == _day(now) ? _adsCount : 0;

  /// Whether another rewarded video may pay out today
  /// ([RewardRules.dailyAdCap], shared by every use).
  bool canWatchAd(DateTime now) =>
      adsWatchedToday(now) < RewardRules.dailyAdCap;

  /// Videos watched so far toward the ad-unlocked item [id].
  int adProgress(String id) => _adProgress[id] ?? 0;

  /// Pays [amount] coins for a rewarded video ("2×" a match or the daily
  /// bonus). Call it from the video's reward callback only. Counts toward
  /// today's cap; pays nothing once the cap is used up. Returns what it paid.
  int earnRewarded(int amount, String reason, DateTime now) {
    if (!canWatchAd(now)) return 0;
    _countAd(now);
    return earn(amount, reason);
  }

  /// Counts one rewarded video toward the ad-unlocked item [id] (call it
  /// from the video's reward callback). The item's [CosmeticItem.price]-th
  /// video unlocks it for good. Does nothing for an unknown, owned or
  /// coin-priced item, or once today's cap is used up.
  AdUnlockResult watchedForItem(String id, DateTime now) {
    final item = CosmeticCatalog.item(id);
    if (item == null || item.unlock != CosmeticUnlock.ad || owns(id)) {
      return AdUnlockResult.notApplicable;
    }
    if (!canWatchAd(now)) return AdUnlockResult.capReached;
    _countAd(now);
    final n = adProgress(id) + 1;
    if (n >= item.price) {
      _adProgress.remove(id);
      _saveProgress();
      grant(id, 'unlocked by videos');
      return AdUnlockResult.unlocked;
    }
    _adProgress[id] = n;
    _log(0, 'video $n/${item.price} for $id');
    notifyListeners();
    _saveProgress();
    return AdUnlockResult.progressed;
  }

  void _countAd(DateTime now) {
    final today = _day(now);
    _adsCount = _adsDay == today ? _adsCount + 1 : 1;
    _adsDay = today;
    final count = _adsCount;
    _save((prefs) async {
      await prefs.setString(adsDayKey, _dateString(today));
      return prefs.setInt(adsCountKey, count);
    });
  }

  void _saveProgress() {
    final list = [
      for (final e in _adProgress.entries) '${e.key}:${e.value}',
    ]..sort();
    _save((prefs) => prefs.setStringList(adProgressKey, list));
  }

  static Map<String, int> _decodeProgress(List<String>? raw) {
    final out = <String, int>{};
    for (final s in raw ?? const <String>[]) {
      final i = s.lastIndexOf(':');
      if (i <= 0) continue;
      final n = int.tryParse(s.substring(i + 1));
      if (n != null && n > 0) out[s.substring(0, i)] = n;
    }
    return out;
  }

  void _log(int amount, String reason) {
    _ledger.add(LedgerEntry(amount: amount, reason: reason, at: DateTime.now()));
    if (_ledger.length > ledgerSize) _ledger.removeAt(0);
    final encoded = [for (final e in _ledger) e.encode()];
    _save((prefs) => prefs.setStringList(ledgerKey, encoded));
  }

  void _saveOwned() {
    final ids = _owned.toList()..sort();
    _save((prefs) => prefs.setStringList(ownedKey, ids));
  }

  /// Only known, paid ids are worth storing: free items are always owned.
  static Set<String> _paidIds(Iterable<String> ids) => {
        for (final id in ids)
          if (CosmeticCatalog.item(id) case final item? when !item.isFree) id,
      };

  /// [t] as a date with no time, in UTC so day maths ignores clock changes.
  static DateTime _day(DateTime t) => DateTime.utc(t.year, t.month, t.day);

  static String _dateString(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// The last pending write, so tests can await it.
  Future<void> _pendingSave = Future.value();

  @visibleForTesting
  Future<void> get pendingSave => _pendingSave;

  void _save(Future<bool> Function(SharedPreferences prefs) write) {
    if (!_persist) return;
    _pendingSave = _pendingSave.then((_) async {
      try {
        await write(await SharedPreferences.getInstance());
      } catch (e) {
        debugPrint('WalletController save failed (ignored): $e');
      }
    });
  }
}

/// What [WalletController.buy] did.
enum BuyResult { bought, alreadyOwned, notEnoughCoins, notForCoins, unknownItem }

/// What [WalletController.watchedForItem] did.
enum AdUnlockResult { progressed, unlocked, capReached, notApplicable }

/// A granted daily bonus.
class DailyBonus {
  final int amount;
  final int streakDay;
  const DailyBonus({required this.amount, required this.streakDay});
}

/// One line of the wallet's debug ledger.
class LedgerEntry {
  final int amount;
  final String reason;
  final DateTime at;
  const LedgerEntry(
      {required this.amount, required this.reason, required this.at});

  String encode() => jsonEncode(
      {'amount': amount, 'reason': reason, 'at': at.toIso8601String()});

  static LedgerEntry? tryParse(String raw) {
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return LedgerEntry(
        amount: m['amount'] as int,
        reason: m['reason'] as String,
        at: DateTime.parse(m['at'] as String),
      );
    } catch (_) {
      return null;
    }
  }
}

/// Puts the app's [WalletController] within reach of every screen (the home
/// coin chip, the shop, the game screens paying out a match). Widgets that
/// read it with [of] rebuild when the balance or owned items change.
class WalletScope extends InheritedNotifier<WalletController> {
  const WalletScope({
    super.key,
    required WalletController wallet,
    required super.child,
  }) : super(notifier: wallet);

  /// The nearest scope's wallet, or null outside one (a bare test app).
  static WalletController? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WalletScope>()?.notifier;

  /// The same, without rebuilding on changes: for listeners and callbacks.
  static WalletController? read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<WalletScope>()?.notifier;
}

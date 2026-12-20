/// How many coins things pay (F11). Every number lives here so tuning is a
/// one-line change. Coins are cosmetic only: they never touch the rules or
/// the dice.
class RewardRules {
  RewardRules._();

  /// Paid to this device for any match it plays to the end.
  static const finishCoins = 10;

  /// Paid on top of [finishCoins] when a player on this device comes 1st...
  static const winCoins = 25;

  /// ...plus this much for each opponent after the first.
  static const winCoinsPerExtraOpponent = 10;

  /// Daily bonus on day 1 of a streak; each further day in a row adds
  /// [dailyStep], up to day [dailyMaxStreak], after which it stays level.
  static const dailyBase = 20;
  static const dailyStep = 5;
  static const dailyMaxStreak = 7;

  /// Rewarded videos (F7) that pay out per local day, shared by every use:
  /// 2× a match's coins, 2× the daily bonus, and item unlocks.
  static const dailyAdCap = 5;

  /// The coins for one finished match.
  ///
  /// * [won]: a player on this device came 1st.
  /// * [opponents]: how many other players were in the match (at least 1).
  /// * [botsOnly]: every opponent was a bot. Pays half (rounded up), so
  ///   farming bots isn't the best way to earn.
  ///
  /// A match that was quit, forfeited by this device or abandoned pays
  /// nothing: the caller simply doesn't ask.
  static MatchReward forMatch({
    required bool won,
    required int opponents,
    required bool botsOnly,
  }) {
    final extra = opponents < 1 ? 0 : opponents - 1;
    final win = won ? winCoins + winCoinsPerExtraOpponent * extra : 0;
    final full = finishCoins + win;
    return MatchReward(
      finish: finishCoins,
      win: win,
      botsOnly: botsOnly,
      total: botsOnly ? (full + 1) ~/ 2 : full,
    );
  }

  /// The daily bonus for day [streakDay] of a streak (1 = first day).
  static int dailyBonus(int streakDay) {
    final day = streakDay.clamp(1, dailyMaxStreak);
    return dailyBase + dailyStep * (day - 1);
  }
}

/// What a match paid, split up so the results view can explain it.
class MatchReward {
  final int finish;
  final int win;
  final bool botsOnly;

  /// What actually goes into the wallet ([finish] + [win], halved vs bots).
  final int total;

  const MatchReward({
    required this.finish,
    required this.win,
    required this.botsOnly,
    required this.total,
  });
}

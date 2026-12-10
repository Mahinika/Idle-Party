import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/check_in.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/meta_systems.dart';
import 'package:idle_party/models/meta_depth.dart';

void main() {
  final day1 = DateTime.utc(2026, 8, 9, 12);

  GameState ready(DateTime clock, {int streak = 0, String last = ''}) {
    final month = GameLogic.isoMonthKey(clock);
    return GameLogic.createInitialState(now: clock).copyWith(
      bossVictories: 1,
      metaDepth: MetaDepthState(
        dailyVaultDate: MetaSystems.dailyDateKey(clock),
        dailyVaultClears: 1,
        vaultStreak: streak,
        vaultStreakDay: last,
        claimedSeasonRewards: [month],
      ),
    );
  }

  test('streak math: same day keeps, next day adds, a gap restarts', () {
    int f(int s, String last) => CheckIn.streakAfterClaim(
      streak: s,
      lastDay: last,
      today: 'd3',
      yesterday: 'd2',
    );
    expect(f(0, ''), 1);
    expect(f(2, 'd2'), 3);
    expect(f(2, 'd3'), 2);
    expect(f(5, 'd1'), 1);
  });

  test('bonus grows from day 2 and stops growing at day 7', () {
    expect(CheckIn.streakBonusEssence(1, 100), 0);
    expect(CheckIn.streakBonusEssence(2, 100), 100);
    expect(CheckIn.streakBonusEssence(3, 100), 200);
    expect(CheckIn.streakBonusEssence(7, 100), 600);
    expect(CheckIn.streakBonusEssence(30, 100), 600);
  });

  test('claiming on consecutive days builds the streak and pays extra', () {
    final first = GameLogic.claimDailyVault(ready(day1), now: day1);
    expect(first.metaDepth.vaultStreak, 1);
    final day2 = day1.add(const Duration(days: 1));
    final before = ready(
      day2,
      streak: first.metaDepth.vaultStreak,
      last: first.metaDepth.vaultStreakDay,
    );
    final bonus = GameLogic.vaultStreakBonus(before, now: day2);
    expect(bonus, greaterThan(0));
    final second = GameLogic.claimDailyVault(before, now: day2);
    expect(second.metaDepth.vaultStreak, 2);
    final plain = GameLogic.claimDailyVault(ready(day2), now: day2);
    expect(second.essence - plain.essence, bonus);
  });

  test('a skipped day restarts the streak at 1 with no bonus', () {
    final day3 = day1.add(const Duration(days: 2));
    final s = ready(day3, streak: 5, last: MetaSystems.dailyDateKey(day1));
    expect(GameLogic.vaultStreakBonus(s, now: day3), 0);
    expect(GameLogic.claimDailyVault(s, now: day3).metaDepth.vaultStreak, 1);
  });

  test('streak survives a save round trip', () {
    final md = MetaDepthState(vaultStreak: 4, vaultStreakDay: '2026-08-09');
    final back = MetaDepthState.fromJson(md.toJson());
    expect(back.vaultStreak, 4);
    expect(back.vaultStreakDay, '2026-08-09');
  });
}

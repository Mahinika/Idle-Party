import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/encounter_factory.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/gold_income.dart';
import 'package:idle_party/core/offline_progress.dart';
void main() {
  test('long away offline caps OR pass and Long Away flags', () {
    var state = GameLogic.createInitialState();
    expect(OfflineProgress.dungeonAwayCapSec(state), 8 * 3600);
    expect(GoldIncome.hubChestCapSecFor(state), 12 * 3600);

    state = state.copyWith(
      metaDepth: state.metaDepth.copyWith(paidSeasonPass: true),
    );
    expect(OfflineProgress.dungeonAwayCapSec(state), 16 * 3600);
    expect(GoldIncome.hubChestCapSecFor(state), 24 * 3600);

    state = state.copyWith(
      metaDepth: state.metaDepth.copyWith(
        paidSeasonPass: true,
        shopLongAway: true,
      ),
    );
    expect(OfflineProgress.dungeonAwayCapSec(state), 16 * 3600);
    expect(GoldIncome.hubChestCapSecFor(state), 24 * 3600);
  });

  test('paid season pass adds +100% attack on ratings', () {
    final hero = GameLogic.createInitialState().heroes.first;
    final base = GameLogic.createInitialState();
    final pass = base.copyWith(
      metaDepth: base.metaDepth.copyWith(paidSeasonPass: true),
    );
    final baseAtk = base.ratingsFor(hero).effectiveAttack;
    final passAtk = pass.ratingsFor(hero).effectiveAttack;
    expect(passAtk, greaterThan(baseAtk));
    expect(passAtk, (baseAtk * 2.0).round());
  });

  test('paid season pass adds +100% party XP from kills', () {
    var state = GameLogic.createInitialState().copyWith(inDungeon: true);
    final baseXp = state.heroes.first.xp;
    state = EncounterFactory.awardPartyXp(state, 100, enemyLevel: 1);
    final boosted = state.heroes.first.xp - baseXp;

    var passState = GameLogic.createInitialState().copyWith(inDungeon: true);
    passState = passState.copyWith(
      metaDepth: passState.metaDepth.copyWith(paidSeasonPass: true),
    );
    final passBaseXp = passState.heroes.first.xp;
    passState = EncounterFactory.awardPartyXp(passState, 100, enemyLevel: 1);
    final passBoosted = passState.heroes.first.xp - passBaseXp;

    expect(passBoosted, greaterThan(boosted));
  });

  test('combat pace 3 only with paid season pass', () {
    var state = GameLogic.createInitialState().copyWith(combatPace: 3);
    expect(state.combatPace, 2);

    state = state.copyWith(
      metaDepth: state.metaDepth.copyWith(paidSeasonPass: true),
      combatPace: 3,
    );
    expect(state.combatPace, 3);
    final round = GameState.fromJson(state.toJson());
    expect(round.combatPace, 3);

    state = state.copyWith(
      metaDepth: state.metaDepth.copyWith(paidSeasonPass: false),
      combatPace: 3,
    );
    expect(state.combatPace, 2);
  });
}
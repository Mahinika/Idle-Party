import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/tutorial_machine.dart';
import 'package:idle_party/core/tutorial_progress.dart';

void _expectUntouched(GameState before, GameState after) {
  final left = before.toJson();
  final right = after.toJson();
  left.remove(TutorialProgress.tutorialProgressKey);
  right.remove(TutorialProgress.tutorialProgressKey);
  left['seenTips'] = _withoutLedger(left['seenTips']);
  right['seenTips'] = _withoutLedger(right['seenTips']);
  expect(right, left);
}

List<Object?> _withoutLedger(Object? raw) {
  final tips = (raw as List?) ?? const <Object?>[];
  return [
    for (final tip in tips)
      if (!tip.toString().startsWith(TutorialProgress.ledgerPrefix)) tip,
  ];
}

void main() {
  test('a save with no tutorial field loads as an active existing player', () {
    final json = GameLogic.createInitialState().toJson();
    json.remove(TutorialProgress.tutorialProgressKey);
    final tips = (json['seenTips'] as List).cast<String>();
    json['seenTips'] = [
      for (final tip in tips)
        if (!tip.startsWith(TutorialProgress.ledgerPrefix)) tip,
    ];
    final loaded = GameLogic.stateFromJson(json);
    expect(loaded.tutorialProgress.cohort, TutorialProgress.cohortExisting);
    expect(loaded.tutorialProgress.status, TutorialStatus.active);
    expect(loaded.tutorialProgress.stepId, TutorialSteps.enterCave);
    expect(loaded.tutorialProgress.fastForwarded, isFalse);
  });

  test('corrupt, unknown version, and unknown step id do not throw', () {
    final base = GameLogic.createInitialState().toJson();
    base[TutorialProgress.tutorialProgressKey] = 'nope';
    expect(
      GameLogic.stateFromJson(base).tutorialProgress.stepId,
      TutorialSteps.enterCave,
    );

    base[TutorialProgress.tutorialProgressKey] = {
      'v': 99,
      'status': 'sideways',
      'stepId': 'not_a_step',
      'cohort': 'maybe',
      'paid': {'enter_cave': 5, 'shop': 5, 'bogus': 9},
    };
    final odd = GameLogic.stateFromJson(base);
    expect(odd.tutorialProgress.stepId, TutorialSteps.enterCave);
    expect(odd.tutorialProgress.status, TutorialStatus.active);
    expect(odd.tutorialProgress.paid['enter_cave'], 5);
    expect(odd.tutorialProgress.paid['shop'], 5);
    expect(odd.tutorialProgress.paid.containsKey('bogus'), isFalse);
  });

  test(
    'progress round-trips and a 1.15 drop of the field keeps the ledger',
    () {
      var state = GameLogic.enterDungeon(GameLogic.createInitialState());
      state = TutorialMachine.sync(state).state;
      final paid = state.gold;
      final again = GameLogic.stateFromJson(state.toJson());
      expect(again.tutorialProgress, state.tutorialProgress);
      expect(again.gold, paid);

      final downgraded = state.toJson();
      downgraded.remove(TutorialProgress.tutorialProgressKey);
      final restored = GameLogic.stateFromJson(downgraded);
      expect(restored.tutorialProgress.paid[TutorialSteps.enterCave], paid);
      expect(
        restored.tutorialProgress.settledStep(TutorialSteps.enterCave),
        isTrue,
      );
      expect(
        restored.seenTips.any(
          (tip) => tip.startsWith(TutorialProgress.ledgerPrefix),
        ),
        isFalse,
      );
      final replay = TutorialMachine.sync(restored);
      expect(replay.state.gold, restored.gold);
      expect(
        replay.events.where((e) => e.name == 'earn_virtual_currency'),
        isEmpty,
      );
    },
  );

  test(
    'a kill before the migrated save writes the same result next launch',
    () {
      final original = GameLogic.createInitialState().toJson();
      original.remove(TutorialProgress.tutorialProgressKey);
      final first = TutorialMachine.sync(
        GameLogic.stateFromJson(original),
      ).state;
      final second = TutorialMachine.sync(
        GameLogic.stateFromJson(original),
      ).state;
      expect(second.gold, first.gold);
      expect(second.tutorialProgress, first.tutorialProgress);
      expect(second.lifetimeGoldEarned, first.lifetimeGoldEarned);
    },
  );

  test('ascend keeps tutorial progress and a second slot stays separate', () {
    var state = GameLogic.createInitialState().copyWith(bossVictories: 2);
    state = TutorialMachine.sync(state).state;
    final kept = state.tutorialProgress;
    final ascended = GameLogic.ascend(state);
    expect(ascended.tutorialProgress, kept);
    expect(ascended.gold, 0);

    final other = GameLogic.createInitialState();
    expect(other.tutorialProgress.cohort, TutorialProgress.cohortNew);
    expect(
      other.toJson()[TutorialProgress.tutorialProgressKey],
      isNot(state.toJson()[TutorialProgress.tutorialProgressKey]),
    );
  });

  test('a level 5 1.15 save that has fought starts later and pays 0', () {
    final raw = File('test/fixtures/save_115_level5.json').readAsStringSync();
    final json = jsonDecode(raw) as Map<String, dynamic>;
    expect(json['version'], 4);
    expect(json.containsKey(TutorialProgress.tutorialProgressKey), isFalse);
    expect(
      (json['seenTips'] as List?)?.any(
        (tip) => tip.toString().startsWith(TutorialProgress.ledgerPrefix),
      ),
      isNot(true),
    );
    final loaded = GameLogic.stateFromJson(json);
    expect(loaded.tutorialProgress.cohort, TutorialProgress.cohortExisting);
    expect(loaded.heroRoster.every((hero) => hero.level >= 5), isTrue);
    expect(loaded.highestFloorCleared, greaterThanOrEqualTo(1));
    expect(loaded.metaDepth.lifetimeFloorClears, greaterThanOrEqualTo(1));
    final gold = loaded.gold;
    final lifetime = loaded.lifetimeGoldEarned;
    final synced = TutorialMachine.sync(loaded);
    expect(synced.state.tutorialProgress.stepId, TutorialSteps.reachBoss);
    expect(
      synced.state.tutorialProgress.settledStep(TutorialSteps.enterCave),
      isTrue,
    );
    expect(
      synced.state.tutorialProgress.settledStep(TutorialSteps.watchFight),
      isTrue,
    );
    expect(synced.state.tutorialProgress.paid[TutorialSteps.enterCave], 0);
    expect(synced.state.tutorialProgress.paid[TutorialSteps.watchFight], 0);
    expect(synced.walletGold, 0);
    expect(synced.state.gold, gold);
    expect(synced.state.lifetimeGoldEarned, lifetime);
    expect(
      synced.events.where((event) => event.name == 'earn_virtual_currency'),
      isEmpty,
    );
  });

  test('a pre-tutorial save starts the tutorial and keeps the rest', () {
    final v1Raw =
        jsonDecode(File('test/fixtures/save_v1.json').readAsStringSync())
            as Map<String, dynamic>;
    expect(v1Raw.containsKey('version'), isFalse);
    expect(v1Raw.containsKey(TutorialProgress.tutorialProgressKey), isFalse);
    final v1 = GameLogic.stateFromJson(v1Raw);
    final v1Synced = TutorialMachine.sync(v1);
    expect(TutorialPresenter.card(v1Synced.state), isNotNull);
    expect(v1Synced.state.tutorialProgress.cohort, TutorialProgress.cohortExisting);
    expect(v1Synced.state.tutorialProgress.status, TutorialStatus.active);
    // Boss and TRAIN are already done. The chain stays on Wear better gear.
    // The card is the town lesson, because this save is already back in town.
    // Do not restart at Tap ENTER.
    expect(v1Synced.state.tutorialProgress.stepId, TutorialSteps.wearGear);
    expect(
      TutorialPresenter.card(v1Synced.state)?.id,
      TutorialSteps.townReturn,
    );
    expect(
      v1Synced.state.tutorialProgress.settledStep(TutorialSteps.bossCard),
      isTrue,
    );
    expect(
      v1Synced.state.tutorialProgress.settledStep(TutorialSteps.bossWipe),
      isTrue,
    );
    expect(
      v1Synced.state.tutorialProgress.settledStep(TutorialSteps.beatBoss),
      isTrue,
    );
    expect(
      v1Synced.state.tutorialProgress.settledStep(TutorialSteps.trainPower),
      isTrue,
    );
    expect(v1Synced.walletGold, 0);
    _expectUntouched(v1, v1Synced.state);

    final modern = jsonDecode(
      File('test/fixtures/save_115_level5.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(modern.containsKey(TutorialProgress.tutorialProgressKey), isFalse);
    final loaded = GameLogic.stateFromJson(modern);
    final synced = TutorialMachine.sync(loaded);
    expect(synced.state.tutorialProgress.stepId, TutorialSteps.reachBoss);
    // Reach boss is a cave step; the hub does not show that card.
    expect(TutorialPresenter.card(synced.state), isNull);
    expect(synced.walletGold, 0);
    _expectUntouched(loaded, synced.state);
  });

  test('an unseen auto-finish on an old save opens the tutorial again', () {
    final raw =
        jsonDecode(File('test/fixtures/save_v1.json').readAsStringSync())
            as Map<String, dynamic>;
    final loaded = GameLogic.stateFromJson(raw);
    final closed = loaded.copyWith(
      tutorialProgress: TutorialProgress.existingGame.copyWith(
        status: TutorialStatus.completed,
        fastForwarded: true,
        started: true,
        stepId: TutorialSteps.godHand,
        settled: TutorialSteps.chain,
        paid: {for (final id in TutorialSteps.chain) id: 0},
      ),
    );
    final synced = TutorialMachine.sync(closed);
    expect(TutorialPresenter.card(synced.state), isNotNull);
    expect(synced.walletGold, 0);
    _expectUntouched(closed, synced.state);
  });

  test('a v1 fixture still loads', () {
    final raw = File('test/fixtures/save_v1.json').readAsStringSync();
    final loaded = GameLogic.stateFromJson(
      jsonDecode(raw) as Map<String, dynamic>,
    );
    expect(loaded.tutorialProgress.stepId, TutorialSteps.enterCave);
    expect(loaded.heroRoster, isNotEmpty);
  });

  test('watch fight time is the sum of fight deltas, not a wall clock', () {
    var state = GameLogic.enterDungeon(GameLogic.createInitialState());
    state = TutorialMachine.sync(state).state;
    expect(state.tutorialProgress.stepId, TutorialSteps.watchFight);
    state = TutorialMachine.addFightTime(state, 1000).state;
    expect(state.tutorialProgress.watchFightMs, 1000);
    state = TutorialMachine.addFightTime(state, 0).state;
    expect(state.tutorialProgress.watchFightMs, 1000);
    final saved = GameLogic.stateFromJson(state.toJson());
    expect(saved.tutorialProgress.watchFightMs, 1000);
  });
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/app_analytics.dart';
import 'package:idle_party/core/analytics_guard.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/tutorial_machine.dart';
import 'package:idle_party/core/tutorial_progress.dart';
import 'package:idle_party/models/loot.dart';

/// QA regressions. These assertions fail on 34498551.
void main() {
  test('a walk that never gets stuck pays 50', () {
    var state = TutorialMachine.sync(GameLogic.createInitialState()).state;
    state = _ready(state);
    final entered = TutorialMachine.sync(state);
    state = entered.state;
    expect(entered.walletGold, 5);
    final done = TutorialMachine.addFightTime(state, 3500);
    state = done.state;
    expect(state.tutorialProgress.status, TutorialStatus.completed);
    final shop = TutorialMachine.dismissTip(state, TutorialSteps.shopTip);
    state = shop.state;
    final craft = TutorialMachine.dismissTip(state, TutorialSteps.craftTip);
    state = craft.state;
    expect(state.gold, 50);
    expect(state.lifetimeGoldEarned, 0);
    expect(
      [...entered.events, ...done.events, ...shop.events, ...craft.events]
          .where((e) => e.name == 'earn_virtual_currency')
          .map((e) => e.params['step_id']),
      [
        TutorialSteps.enterCave,
        TutorialSteps.watchFight,
        TutorialSteps.reachBoss,
        TutorialSteps.beatBoss,
        TutorialSteps.trainPower,
        TutorialSteps.wearGear,
        TutorialSteps.godHand,
        TutorialSteps.shopTip,
        TutorialSteps.craftTip,
      ],
    );
    expect(TutorialRewards.total - TutorialRewards.farmOrPush, 50);
  });

  test('1.15 veteran without TRAIN gets 10 on the first buy, not 20', () {
    final veteran = _wear(
      _fought().copyWith(
        tutorialProgress: TutorialProgress.existingGame,
        metaDepth: _fought().metaDepth.copyWith(godHandSmashCount: 1),
      ),
    );
    final synced = TutorialMachine.sync(veteran);
    expect(synced.walletGold, 0);
    expect(synced.state.gold, veteran.gold);
    expect(synced.state.tutorialProgress.stepId, TutorialSteps.trainPower);
    expect(
      synced.state.tutorialProgress.settledStep(TutorialSteps.wearGear),
      isTrue,
    );
    expect(
      synced.state.tutorialProgress.settledStep(TutorialSteps.godHand),
      isTrue,
    );

    final bought = TutorialMachine.sync(synced.state.copyWith(attackBonus: 1));
    expect(bought.walletGold, TutorialRewards.trainPower);
    expect(bought.state.gold, synced.state.gold + TutorialRewards.trainPower);
  });

  test('veteran with SHOP and CRAFT already open is paid 0 for those tips', () {
    final veteran = _fought().copyWith(
      tutorialProgress: TutorialProgress.existingGame,
    );
    final synced = TutorialMachine.sync(veteran);
    expect(synced.walletGold, 0);
    expect(synced.state.tutorialProgress.shopTipSeen, isTrue);
    expect(synced.state.tutorialProgress.craftTipSeen, isTrue);
    final shop = TutorialMachine.dismissTip(
      synced.state,
      TutorialSteps.shopTip,
    );
    final craft = TutorialMachine.dismissTip(
      shop.state,
      TutorialSteps.craftTip,
    );
    expect(shop.walletGold, 0);
    expect(craft.walletGold, 0);
    expect(craft.state.gold, veteran.gold);
  });

  test('FARM or PUSH pays 0 after the tutorial is complete', () {
    final done = _fought().copyWith(
      wipeStreakCount: 2,
      tutorialProgress: const TutorialProgress(
        status: TutorialStatus.completed,
        fastForwarded: true,
        started: true,
        stepId: TutorialSteps.godHand,
      ),
    );
    final farm = TutorialMachine.noteFarmChoice(done);
    expect(farm.walletGold, 0);
    expect(farm.state.gold, done.gold);
    expect(
      farm.events.where((e) => e.name == 'earn_virtual_currency'),
      isEmpty,
    );
  });

  test('a v1 save is a veteran and gets no historical payout', () {
    final raw =
        jsonDecode(File('test/fixtures/save_v1.json').readAsStringSync())
            as Map<String, dynamic>;
    final loaded = GameLogic.stateFromJson(raw);
    expect(loaded.tutorialProgress.cohort, TutorialProgress.cohortExisting);
    final synced = TutorialMachine.sync(loaded);
    expect(synced.walletGold, 0);
    expect(synced.state.gold, loaded.gold);
    expect(
      synced.events.where((e) => e.name == 'earn_virtual_currency'),
      isEmpty,
    );
  });

  test('level, xp, or a boss kill counts as already fought', () {
    final base = GameLogic.createInitialState();
    final hero = base.heroRoster.first;

    final byLevel = base.copyWith(
      tutorialProgress: TutorialProgress.existingGame,
      heroRoster: [hero.copyWith(level: 5), ...base.heroRoster.skip(1)],
    );
    final levelSync = TutorialMachine.sync(byLevel);
    expect(levelSync.walletGold, 0);
    expect(levelSync.state.tutorialProgress.stepId, TutorialSteps.reachBoss);

    final byXp = base.copyWith(
      tutorialProgress: TutorialProgress.existingGame,
      heroRoster: [hero.copyWith(xp: 1), ...base.heroRoster.skip(1)],
    );
    expect(
      TutorialMachine.sync(byXp).state.tutorialProgress.stepId,
      TutorialSteps.reachBoss,
    );

    final byKills = base.copyWith(
      tutorialProgress: TutorialProgress.existingGame,
      metaDepth: base.metaDepth.copyWith(lifetimeBossKills: 1),
    );
    final kills = TutorialMachine.sync(byKills);
    expect(kills.walletGold, 0);
    expect(kills.state.tutorialProgress.stepId, TutorialSteps.reachBoss);
  });

  test('the test package sends no analytics events', () async {
    AnalyticsCollection.debugForceOff = true;
    addTearDown(() => AnalyticsCollection.debugForceOff = false);
    final hits = <String>[];
    AppAnalytics.debugSink = (name, _) => hits.add(name);
    addTearDown(() => AppAnalytics.debugSink = null);
    await AppAnalytics.logEvent('enter_dungeon', {'dungeon_id': 'sandy'});
    await AppAnalytics.logTutorial('tutorial_start', {
      'step_id': TutorialSteps.enterCave,
      'step_index': 1,
      'cohort': 'new',
    });
    await AppAnalytics.logVirtualCurrency(
      earn: true,
      name: 'gold',
      value: 5,
      source: 'tutorial',
    );
    await AppAnalytics.init();
    expect(hits, isEmpty);
  });
}

GameState _fought() {
  return GameLogic.createInitialState().copyWith(
    bossVictories: 1,
    highestFloorCleared: 2,
  );
}

GameState _wear(GameState state) {
  final hero = state.heroRoster.first;
  final worn = hero.copyWith(
    equipped: {
      ...hero.equipped,
      EquipmentSlot.head: const EquipmentItem(
        id: 'drop_helm',
        name: 'Helm',
        slot: EquipmentSlot.head,
        rarity: LootRarity.common,
      ),
    },
  );
  return state.copyWith(heroRoster: [worn, ...state.heroRoster.skip(1)]);
}

GameState _ready(GameState state) {
  return _wear(
    state.copyWith(
      inDungeon: true,
      highestFloorCleared: 2,
      bossVictories: 1,
      attackBonus: 1,
      metaDepth: state.metaDepth.copyWith(godHandSmashCount: 1),
    ),
  );
}

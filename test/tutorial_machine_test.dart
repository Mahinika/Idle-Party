import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/app_analytics.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/remote_tune.dart';
import 'package:idle_party/core/tutorial_machine.dart';
import 'package:idle_party/core/tutorial_progress.dart';
import 'package:idle_party/models/loot.dart';

void main() {
  tearDown(RemoteTune.reset);

  test('reward table totals 55 and train is the exception', () {
    expect(TutorialRewards.total, 55);
    expect(TutorialRewards.trainPower, 10);
    final sum = [
      ...TutorialSteps.all,
      TutorialSteps.shopTip,
      TutorialSteps.craftTip,
    ].fold<int>(0, (sum, id) => sum + TutorialRewards.table(id));
    expect(sum, 55);
    expect(sum, TutorialRewards.total);
  });

  test('a full new-player walk pays 55 once and not as lifetime gold', () {
    var state = GameLogic.createInitialState();
    final start = TutorialMachine.sync(state);
    state = start.state;
    expect(state.tutorialProgress.started, isTrue);
    expect(state.tutorialProgress.stepId, TutorialSteps.enterCave);
    expect(start.events.map((e) => e.name), contains('tutorial_start'));

    state = _readyToFinish(state);
    final entered = TutorialMachine.sync(state);
    state = entered.state;
    expect(entered.walletGold, TutorialRewards.enterCave);
    expect(state.tutorialProgress.stepId, TutorialSteps.watchFight);
    expect(state.lifetimeGoldEarned, 0);

    final watched = TutorialMachine.addFightTime(state, 2000);
    expect(watched.state.tutorialProgress.stepId, TutorialSteps.watchFight);
    expect(watched.walletGold, 0);
    state = watched.state.copyWith(wipeStreakCount: 2);
    expect(TutorialPresenter.card(state)?.id, TutorialSteps.farmOrPush);
    final farm = TutorialMachine.noteFarmChoice(state);
    state = farm.state;
    expect(farm.walletGold, TutorialRewards.farmOrPush);
    final farmAgain = TutorialMachine.noteFarmChoice(state);
    expect(farmAgain.walletGold, 0);
    expect(farmAgain.state.gold, state.gold);

    final done = TutorialMachine.addFightTime(state, 1500);
    state = done.state;
    expect(state.tutorialProgress.status, TutorialStatus.completed);
    expect(
      done.events.where((e) => e.name == 'tutorial_step_complete').length,
      6,
    );
    expect(
      done.events.any(
        (e) =>
            e.name == 'tutorial_step_complete' &&
            e.params['step_id'] == TutorialSteps.watchFight &&
            e.params['auto'] == true,
      ),
      isTrue,
    );

    final shop = TutorialMachine.dismissTip(state, TutorialSteps.shopTip);
    state = shop.state;
    final craft = TutorialMachine.dismissTip(state, TutorialSteps.craftTip);
    state = craft.state;
    expect(shop.walletGold, TutorialRewards.shopTip);
    expect(craft.walletGold, TutorialRewards.craftTip);
    expect(state.gold, TutorialRewards.total);
    expect(state.lifetimeGoldEarned, 0);

    final earns = <TutorialEvent>[
      ...entered.events,
      ...done.events,
      ...farm.events,
      ...shop.events,
      ...craft.events,
    ].where((e) => e.name == 'earn_virtual_currency');
    expect(earns, hasLength(10));
    expect(
      earns.every(
        (e) =>
            e.params['source'] == 'tutorial' &&
            e.params['virtual_currency_name'] == 'gold',
      ),
      isTrue,
    );
    expect(earns.map((e) => e.params['step_id']).toSet(), {
      ...TutorialSteps.all,
      TutorialSteps.shopTip,
      TutorialSteps.craftTip,
    });
    expect(
      [
        ...entered.events,
        ...done.events,
        ...farm.events,
        ...shop.events,
        ...craft.events,
      ].any((e) => e.name.startsWith('first_')),
      isFalse,
    );

    final replay = TutorialMachine.sync(state);
    expect(replay.state.gold, state.gold);
    expect(
      replay.events.where((e) => e.name == 'earn_virtual_currency'),
      isEmpty,
    );
    expect(replay.state.lifetimeGoldEarned, 0);
  });

  test('an existing save starts active on the first unmet step and pays 0', () {
    final veteran = _readyToFinish(
      GameLogic.createInitialState().copyWith(
        tutorialProgress: TutorialProgress.existingGame,
      ),
    );
    final synced = TutorialMachine.sync(veteran);
    expect(synced.walletGold, 0);
    expect(synced.state.gold, veteran.gold);
    expect(synced.state.lifetimeGoldEarned, veteran.lifetimeGoldEarned);
    expect(
      synced.state.tutorialProgress.cohort,
      TutorialProgress.cohortExisting,
    );
    expect(synced.state.tutorialProgress.status, TutorialStatus.active);
    expect(synced.state.tutorialProgress.stepId, TutorialSteps.godHand);
    expect(TutorialPresenter.card(synced.state)?.id, TutorialSteps.godHand);
    expect(synced.state.tutorialProgress.holdSmash, 1);
    final smashed = TutorialMachine.sync(
      synced.state.copyWith(
        metaDepth: synced.state.metaDepth.copyWith(godHandSmashCount: 2),
      ),
    );
    expect(smashed.state.tutorialProgress.status, TutorialStatus.completed);
    expect(smashed.walletGold, 0);
    expect(smashed.state.gold, synced.state.gold);
    expect(
      synced.events.where((e) => e.name == 'earn_virtual_currency'),
      isEmpty,
    );
    expect(
      synced.events
          .where((e) => e.name == 'tutorial_step_complete')
          .every((e) => e.params['reward_amount'] == 0),
      isTrue,
    );

    final porch = GameLogic.createInitialState().copyWith(
      tutorialProgress: TutorialProgress.existingGame,
    );
    final fresh = TutorialMachine.sync(porch);
    expect(fresh.state.tutorialProgress.status, TutorialStatus.active);
    expect(fresh.state.tutorialProgress.stepId, TutorialSteps.enterCave);
    expect(fresh.walletGold, 0);
  });

  test('step OK does not skip the tutorial', () {
    var state = TutorialMachine.sync(GameLogic.createInitialState()).state;
    state = GameLogic.enterDungeon(state);
    state = TutorialMachine.sync(state).state;
    expect(state.tutorialProgress.status, TutorialStatus.active);
    final step = TutorialPresenter.chainStep(state);
    final ack = TutorialMachine.acknowledgeCard(state, step);
    expect(ack.state.tutorialProgress.status, TutorialStatus.active);
    expect(ack.state.tutorialProgress.cardDismissedId(step), isTrue);
    expect(TutorialPresenter.card(ack.state), isNull);
    expect(TutorialPresenter.dismissedHint(ack.state)?.id, step);
  });

  test('settings SKIP forfeits the remaining gold', () {
    var state = TutorialMachine.sync(GameLogic.createInitialState()).state;
    state = GameLogic.enterDungeon(state);
    state = TutorialMachine.sync(state).state;
    expect(state.gold, TutorialRewards.enterCave);
    state = TutorialMachine.skipViaSettings(state).state;
    expect(state.tutorialProgress.skippedViaSettings, isTrue);
    expect(state.tutorialProgress.status, TutorialStatus.skipped);
    expect(TutorialPresenter.card(state), isNull);
    final after = TutorialMachine.sync(state);
    expect(after.state.gold, state.gold);
    final tip = TutorialMachine.dismissTip(state, TutorialSteps.shopTip);
    expect(tip.state.gold, state.gold);
  });

  test('farm does not block god hand', () {
    var state = GameLogic.enterDungeon(GameLogic.createInitialState());
    state = TutorialMachine.sync(state).state;
    state = state.copyWith(wipeStreakCount: 2);
    expect(state.tutorialProgress.stepId, TutorialSteps.watchFight);
    expect(TutorialPresenter.card(state)?.id, TutorialSteps.farmOrPush);
    state = TutorialMachine.addFightTime(state, 3500).state;
    expect(state.tutorialProgress.stepId, TutorialSteps.reachBoss);
    expect(state.tutorialProgress.farmOrPushDone, isFalse);
  });

  test('tutorial earn is unsampled and keeps source tutorial', () async {
    final seen = <String, Map<String, Object>?>{};
    AppAnalytics.debugSink = (name, params) {
      seen[name] = params;
    };
    addTearDown(() => AppAnalytics.debugSink = null);
    await AppAnalytics.logTutorial('earn_virtual_currency', {
      'virtual_currency_name': 'gold',
      'value': 5,
      'source': 'tutorial',
      'step_id': TutorialSteps.enterCave,
      'auto': true,
    });
    expect(seen['earn_virtual_currency']?['source'], 'tutorial');
    expect(seen['earn_virtual_currency']?['value'], 5);
    expect(seen['earn_virtual_currency']?['auto'], 1);
  });

  test('remote off switch pays nothing', () {
    RemoteTune.apply(tutorialEnabled: false);
    final state = GameLogic.enterDungeon(GameLogic.createInitialState());
    final synced = TutorialMachine.sync(state);
    expect(synced.state.gold, state.gold);
    expect(TutorialPresenter.card(state), isNull);
  });
}

GameState _readyToFinish(GameState state) {
  return _wearDrop(
    state.copyWith(
      inDungeon: true,
      highestFloorCleared: 2,
      bossVictories: 1,
      attackBonus: 1,
      metaDepth: state.metaDepth.copyWith(godHandSmashCount: 1),
    ),
  );
}

GameState _wearDrop(GameState state) {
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

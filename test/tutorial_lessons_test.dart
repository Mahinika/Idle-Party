import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/tutorial_machine.dart';
import 'package:idle_party/core/tutorial_progress.dart';
import 'package:idle_party/models/dungeon_room.dart';

void main() {
  test('a boss floor shows what, fail, then how, and pays 0', () {
    var state = GameLogic.enterDungeon(GameLogic.createInitialState());
    state = TutorialMachine.sync(state).state;
    expect(TutorialPresenter.card(state)?.id, TutorialSteps.watchFight);

    state = state.copyWith(
      currentRoom: state.currentRoom.copyWith(
        type: RoomType.boss,
        floorNumber: GameLogic.firstBossFloor,
      ),
      tutorialProgress: state.tutorialProgress.copyWith(
        stepId: TutorialSteps.beatBoss,
        fastForwarded: true,
        settled: const [
          TutorialSteps.enterCave,
          TutorialSteps.watchFight,
          TutorialSteps.reachBoss,
        ],
      ),
    );
    final gold = state.gold;
    expect(TutorialPresenter.card(state)?.id, TutorialSteps.bossWhat);
    expect(
      TutorialPresenter.card(state)!.text,
      contains('PUSH clear returns to town'),
    );

    state = TutorialMachine.dismissTip(state, TutorialSteps.bossWhat).state;
    expect(state.gold, gold);
    expect(TutorialPresenter.card(state)?.id, TutorialSteps.bossFail);
    expect(
      TutorialPresenter.card(state)!.text,
      contains('${GameLogic.wipeRetrySeconds}'),
    );
    expect(
      TutorialPresenter.card(state)!.text,
      contains('${GameLogic.pushWipesBeforeFarm} wipes'),
    );

    state = TutorialMachine.dismissTip(state, TutorialSteps.bossFail).state;
    expect(TutorialPresenter.card(state)?.id, TutorialSteps.bossHow);
    expect(state.gold, gold);
    expect(
      TutorialMachine.dismissTip(state, TutorialSteps.bossHow).state.gold,
      gold,
    );
  });

  test('a floor that is not a boss does not show the boss cards', () {
    final state = GameLogic.enterDungeon(GameLogic.createInitialState());
    final synced = TutorialMachine.sync(state).state;
    expect(synced.currentRoom.type, isNot(RoomType.boss));
    expect(TutorialPresenter.card(synced)?.id, isNot(TutorialSteps.bossWhat));
  });

  test('first return to town explains the square, then open buildings', () {
    var state = GameLogic.createInitialState().copyWith(
      highestFloorCleared: 1,
      bossVictories: 1,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        stepId: TutorialSteps.trainPower,
        fastForwarded: true,
        started: true,
        settled: const [
          TutorialSteps.enterCave,
          TutorialSteps.watchFight,
          TutorialSteps.reachBoss,
          TutorialSteps.beatBoss,
        ],
      ),
    );
    state = TutorialMachine.sync(state).state;
    final gold = state.gold;
    expect(TutorialPresenter.card(state)?.id, TutorialSteps.townReturn);
    expect(state.tutorialProgress.stepId, TutorialSteps.trainPower);

    state = TutorialMachine.dismissTip(state, TutorialSteps.townReturn).state;
    expect(TutorialPresenter.card(state)?.id, TutorialSteps.townQuests);
    state = TutorialMachine.dismissTip(state, TutorialSteps.townQuests).state;
    expect(TutorialPresenter.card(state)?.id, TutorialSteps.townCraft);
    state = TutorialMachine.dismissTip(state, TutorialSteps.townCraft).state;
    expect(TutorialPresenter.card(state)?.id, TutorialSteps.townMarket);
    state = TutorialMachine.dismissTip(state, TutorialSteps.townMarket).state;
    expect(TutorialPresenter.card(state)?.id, TutorialSteps.townVault);
    expect(TutorialPresenter.card(state)?.id, isNot(TutorialSteps.townInn));
    expect(state.gold, gold);
  });

  test('INN explains itself the first time it is open', () {
    var state = GameLogic.createInitialState().copyWith(
      highestFloorCleared: 1,
      bossVictories: 1,
      ascensionLevel: 1,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        stepId: TutorialSteps.trainPower,
        fastForwarded: true,
        started: true,
        settled: const [
          TutorialSteps.enterCave,
          TutorialSteps.watchFight,
          TutorialSteps.reachBoss,
          TutorialSteps.beatBoss,
        ],
      ),
    );
    state = TutorialMachine.sync(state).state;
    expect(TutorialPresenter.card(state)?.id, TutorialSteps.townInn);
    expect(TutorialPresenter.card(state)?.text, contains('active party'));
    final gold = state.gold;
    state = TutorialMachine.dismissTip(state, TutorialSteps.townInn).state;
    expect(state.gold, gold);
    expect(state.tutorialProgress.paid[TutorialSteps.townInn], 0);
    expect(state.tutorialProgress.stepId, TutorialSteps.trainPower);
  });

  test('TRAIN and HEROES cards show on their own steps and pay 0', () {
    final train = GameLogic.enterDungeon(GameLogic.createInitialState())
        .copyWith(
          tutorialProgress: TutorialProgress.newGame.copyWith(
            stepId: TutorialSteps.trainPower,
            fastForwarded: true,
            started: true,
            settled: const [
              TutorialSteps.enterCave,
              TutorialSteps.watchFight,
              TutorialSteps.reachBoss,
              TutorialSteps.beatBoss,
            ],
          ),
        );
    final trained = TutorialMachine.sync(train).state;
    expect(TutorialPresenter.card(trained)?.id, TutorialSteps.trainAbout);
    expect(
      TutorialPresenter.card(trained)!.text,
      contains('AP, Armor, and STA'),
    );
    final afterTrain = TutorialMachine.dismissTip(
      trained,
      TutorialSteps.trainAbout,
    );
    expect(afterTrain.walletGold, 0);
    expect(afterTrain.state.gold, trained.gold);
    expect(
      TutorialPresenter.card(afterTrain.state)?.id,
      TutorialSteps.trainPower,
    );

    final wear = GameLogic.createInitialState().copyWith(
      highestFloorCleared: 2,
      bossVictories: 1,
      attackBonus: 1,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        stepId: TutorialSteps.wearGear,
        fastForwarded: true,
        started: true,
        settled: [
          ...TutorialSteps.lessons.where(
            (id) => id != TutorialSteps.heroesAbout,
          ),
          TutorialSteps.enterCave,
          TutorialSteps.watchFight,
          TutorialSteps.reachBoss,
          TutorialSteps.beatBoss,
          TutorialSteps.trainPower,
        ],
      ),
    );
    final worn = TutorialMachine.sync(wear).state;
    expect(TutorialPresenter.card(worn)?.id, TutorialSteps.heroesAbout);
    final afterWear = TutorialMachine.dismissTip(
      worn,
      TutorialSteps.heroesAbout,
    );
    expect(afterWear.walletGold, 0);
    expect(TutorialPresenter.card(afterWear.state)?.id, TutorialSteps.wearGear);
  });

  test('Ascend cards use the confirm numbers and pay 0', () {
    final ready = GameLogic.createInitialState().copyWith(
      highestFloorCleared: 2,
      bossVictories: GameLogic.bossesRequiredForAscension(0),
      attackBonus: 1,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        status: TutorialStatus.completed,
        stepId: TutorialSteps.godHand,
        fastForwarded: true,
        started: true,
        settled: [
          ...TutorialSteps.chain,
          for (final id in TutorialSteps.lessons)
            if (!id.startsWith('ascend_')) id,
        ],
      ),
    );
    final synced = TutorialMachine.sync(ready).state;
    expect(GameLogic.canAscend(synced), isTrue);
    expect(synced.ascensionLevel, 0);
    final gold = synced.gold;
    expect(TutorialPresenter.card(synced)?.id, TutorialSteps.ascendWhen);
    expect(
      TutorialPresenter.card(synced)!.text,
      contains('${GameLogic.bossesRequiredForAscension(0)}'),
    );

    var state = synced;
    final seen = <String>[];
    for (final id in [
      TutorialSteps.ascendWhen,
      TutorialSteps.ascendGain,
      TutorialSteps.ascendBlessing,
      TutorialSteps.ascendParty,
      TutorialSteps.ascendLost,
      TutorialSteps.ascendFloors,
      TutorialSteps.ascendKeep,
      TutorialSteps.ascendEssence,
    ]) {
      expect(TutorialPresenter.card(state)?.id, id);
      seen.add(TutorialPresenter.card(state)!.text);
      final dismissed = TutorialMachine.dismissTip(state, id);
      expect(dismissed.walletGold, 0);
      state = dismissed.state;
    }
    expect(state.gold, gold);
    expect(TutorialPresenter.card(state)?.id, TutorialSteps.shopTip);
    expect(seen.join('\n'), contains('+${GameLogic.ascendBlessingAtk} AP'));
    expect(seen.join('\n'), contains('+${GameLogic.ascendBlessingDef} Armor'));
    expect(seen.join('\n'), contains('+${GameLogic.ascendBlessingVit} STA'));
    expect(
      seen.join('\n'),
      contains('+${GameLogic.ascendBlessingGoldPct}% gold'),
    );
    expect(seen.join('\n'), contains('fourth hero'));
    expect(seen.join('\n'), contains('forge tracks'));
    expect(seen.join('\n'), contains('Heroes and Apex stay'));
  });

  test('an ascended save skips boss, town, and ascend lessons', () {
    final veteran = GameLogic.createInitialState().copyWith(
      ascensionLevel: 2,
      bossVictories: 1,
      highestFloorCleared: 4,
      tutorialProgress: TutorialProgress.existingGame,
    );
    final synced = TutorialMachine.sync(veteran).state;
    for (final id in TutorialSteps.lessons) {
      if (id == TutorialSteps.trainAbout || id == TutorialSteps.heroesAbout) {
        continue;
      }
      expect(
        synced.tutorialProgress.settledStep(id),
        isTrue,
        reason: id,
      );
    }
    expect(synced.gold, veteran.gold);
    final card = TutorialPresenter.card(synced);
    expect(card?.id, isNot(TutorialSteps.townReturn));
    expect(card?.id, isNot(TutorialSteps.bossWhat));
    expect(card?.id, isNot(TutorialSteps.ascendWhen));
  });

  test('SKIP on one lesson does not end the tutorial', () {
    final state = GameLogic.enterDungeon(GameLogic.createInitialState())
        .copyWith(
          currentRoom: const DungeonRoom(
            floorNumber: 2,
            roomIndex: 0,
            type: RoomType.boss,
            enemyLevel: 2,
          ),
          tutorialProgress: TutorialProgress.newGame.copyWith(
            stepId: TutorialSteps.beatBoss,
            fastForwarded: true,
            started: true,
            settled: const [
              TutorialSteps.enterCave,
              TutorialSteps.watchFight,
              TutorialSteps.reachBoss,
            ],
          ),
        );
    final dismissed = TutorialMachine.dismissTip(state, TutorialSteps.bossWhat);
    expect(dismissed.state.tutorialProgress.status, TutorialStatus.active);
    expect(dismissed.state.tutorialProgress.stepId, TutorialSteps.beatBoss);
    expect(dismissed.walletGold, 0);
  });
}

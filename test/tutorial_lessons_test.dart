import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/gold_income.dart';
import 'package:idle_party/core/menu_router.dart';
import 'package:idle_party/core/meta_systems.dart';
import 'package:idle_party/core/offline_progress.dart';
import 'package:idle_party/core/tutorial_machine.dart';
import 'package:idle_party/core/tutorial_progress.dart';
import 'package:idle_party/models/dungeon_room.dart';
import 'package:idle_party/models/loot.dart';

void main() {
  test('a boss floor shows two cards and pays 0', () {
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
    final first = TutorialPresenter.card(state)!.text;
    expect(TutorialPresenter.card(state)?.id, TutorialSteps.bossCard);
    expect(first, contains('This floor is a boss'));
    expect(first, contains('PUSH clear returns to town'));

    state = TutorialMachine.dismissTip(state, TutorialSteps.bossCard).state;
    expect(state.gold, gold);
    final second = TutorialPresenter.card(state)!.text;
    expect(TutorialPresenter.card(state)?.id, TutorialSteps.bossWipe);
    expect(second, contains('${GameLogic.wipeRetrySeconds} seconds'));
    expect(second, contains('${GameLogic.pushWipesBeforeFarm} wipes'));

    state = TutorialMachine.dismissTip(state, TutorialSteps.bossWipe).state;
    expect(state.gold, gold);
    expect(TutorialPresenter.card(state)?.id, TutorialSteps.beatBoss);
    expect(state.tutorialProgress.paid[TutorialSteps.bossCard], 0);
    expect(state.tutorialProgress.paid[TutorialSteps.bossWipe], 0);
  });

  test('a floor that is not a boss does not show the boss cards', () {
    final state = GameLogic.enterDungeon(GameLogic.createInitialState());
    final synced = TutorialMachine.sync(state).state;
    expect(synced.currentRoom.type, isNot(RoomType.boss));
    expect(TutorialPresenter.card(synced)?.id, isNot(TutorialSteps.bossCard));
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
    expect(TutorialPresenter.card(state)?.id, TutorialSteps.trainPower);
    expect(TutorialPresenter.card(state)?.text, 'Buy a TRAIN power.');
    expect(state.gold, gold);

    final quests = MenuRouter()..open(MenuRoute.more, more: MoreSection.quests);
    expect(
      TutorialPresenter.card(state, router: quests)?.id,
      TutorialSteps.townQuests,
    );
    quests.dispose();
    final craft = MenuRouter()..open(MenuRoute.more, more: MoreSection.craft);
    expect(
      TutorialPresenter.card(state, router: craft)?.id,
      TutorialSteps.townCraft,
    );
    craft.dispose();
    final market = MenuRouter()..open(MenuRoute.gold, gold: GoldPanel.market);
    expect(
      TutorialPresenter.card(state, router: market)?.id,
      TutorialSteps.townMarket,
    );
    market.dispose();
    final vault = MenuRouter()..noteVaultOpened();
    expect(
      TutorialPresenter.card(state, router: vault)?.id,
      TutorialSteps.townVault,
    );
    vault.dispose();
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
    expect(TutorialPresenter.card(state)?.id, TutorialSteps.trainPower);
    final inn = MenuRouter()..open(MenuRoute.gear, gear: GearPanel.roster);
    addTearDown(inn.dispose);
    expect(
      TutorialPresenter.card(state, router: inn)?.id,
      TutorialSteps.townInn,
    );
    expect(
      TutorialPresenter.card(state, router: inn)?.text,
      contains('active party'),
    );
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
    expect(TutorialPresenter.card(synced)?.id, TutorialSteps.ascendGainAll);
    expect(
      TutorialPresenter.card(synced)!.text,
      contains('${GameLogic.bossesRequiredForAscension(0)}'),
    );

    var state = synced;
    final seen = <String>[];
    for (final id in [
      TutorialSteps.ascendGainAll,
      TutorialSteps.ascendReset,
      TutorialSteps.ascendStay,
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
    expect(seen.join('\n'), contains('Heroes and Apex gear stay'));
    expect(seen.join('\n'), contains('starter pieces'));
    expect(seen.join('\n'), contains('pets, relics, and CAMP stay'));
    final reward =
        GameLogic.ascendEssenceReward(1) +
        MetaSystems.ascendMilestoneReward(0, 1) +
        MetaSystems.ascendStreakEssence(synced);
    expect(reward, lessThan(1000));
    expect(synced.essence, lessThan(1000));
    expect(
      seen.join('\n'),
      contains('Essence: +${reward}e now. Essence is never lost on Ascend.'),
    );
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
      if (id == TutorialSteps.trainAbout ||
          id == TutorialSteps.heroesAbout ||
          id == TutorialSteps.offlineAway ||
          id == TutorialSteps.legendaryDrop) {
        continue;
      }
      expect(synced.tutorialProgress.settledStep(id), isTrue, reason: id);
    }
    expect(
      synced.tutorialProgress.settledStep(TutorialSteps.offlineAway),
      isFalse,
    );
    expect(
      synced.tutorialProgress.settledStep(TutorialSteps.legendaryDrop),
      isFalse,
    );
    expect(synced.gold, veteran.gold);
    final card = TutorialPresenter.card(synced);
    expect(card?.id, isNot(TutorialSteps.townReturn));
    expect(card?.id, isNot(TutorialSteps.bossCard));
    expect(card?.id, isNot(TutorialSteps.ascendGainAll));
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
    final dismissed = TutorialMachine.dismissTip(state, TutorialSteps.bossCard);
    expect(dismissed.state.tutorialProgress.status, TutorialStatus.active);
    expect(dismissed.state.tutorialProgress.stepId, TutorialSteps.beatBoss);
    expect(dismissed.walletGold, 0);
  });

  test('old one-line cards that were all dismissed do not replay', () {
    final seen = GameLogic.enterDungeon(GameLogic.createInitialState())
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
              TutorialSteps.bossWhat,
              TutorialSteps.bossFail,
              TutorialSteps.bossHow,
            ],
          ),
        );
    final synced = TutorialMachine.sync(seen).state;
    expect(synced.tutorialProgress.settledStep(TutorialSteps.bossCard), isTrue);
    expect(synced.tutorialProgress.settledStep(TutorialSteps.bossWipe), isTrue);
    expect(synced.tutorialProgress.paid[TutorialSteps.bossCard], 0);
    expect(TutorialPresenter.card(synced)?.id, TutorialSteps.beatBoss);
    expect(synced.gold, seen.gold);

    final partial = seen.copyWith(
      tutorialProgress: seen.tutorialProgress.copyWith(
        settled: const [
          TutorialSteps.enterCave,
          TutorialSteps.watchFight,
          TutorialSteps.reachBoss,
          TutorialSteps.bossWhat,
        ],
      ),
    );
    expect(
      TutorialPresenter.card(TutorialMachine.sync(partial).state)?.id,
      TutorialSteps.bossCard,
    );
  });

  test('new lessons follow the live rules and pay 0', () {
    expect(GoldIncome.essenceDue(599, 0), 0);
    expect(GoldIncome.essenceDue(749, 0), 0);
    expect(GoldIncome.essenceDue(750, 0), 1);
    final open = GameLogic.createInitialState().copyWith(
      highestFloorCleared: 2,
      bossVictories: 1,
      essence: 4,
      offlineSecondsRecovered: 90,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        status: TutorialStatus.completed,
        fastForwarded: true,
        started: true,
        settled: [
          for (final id in TutorialSteps.lessons)
            if (id != TutorialSteps.offlineAway &&
                id != TutorialSteps.scrollsDaily &&
                id != TutorialSteps.farmStrength &&
                id != TutorialSteps.campAbout &&
                id != TutorialSteps.mapAbout &&
                id != TutorialSteps.essenceAbout)
              id,
        ],
      ),
    );
    final gold = open.gold;
    expect(TutorialPresenter.card(open)?.id, TutorialSteps.offlineAway);
    final away = TutorialPresenter.card(open)!.text;
    expect(away, contains('${GoldIncome.hubChestCapHoursFor(open)} hours'));
    expect(
      away,
      contains('${OfflineProgress.dungeonAwayCapSec(open) ~/ 3600} hours'),
    );
    expect(away, contains('10 min'));

    var state = TutorialMachine.dismissTip(
      open,
      TutorialSteps.offlineAway,
    ).state;
    expect(state.gold, gold);
    expect(TutorialPresenter.card(state)?.id, TutorialSteps.scrollsDaily);
    expect(TutorialPresenter.card(state)!.text, contains('1 free ticket'));
    expect(TutorialPresenter.card(state)!.text, contains('2 ad steps'));
    expect(TutorialPresenter.card(state)!.text, contains('midnight'));

    state = TutorialMachine.dismissTip(state, TutorialSteps.scrollsDaily).state;
    expect(TutorialPresenter.card(state)?.id, TutorialSteps.farmStrength);
    expect(TutorialPresenter.card(state)!.text, contains('20 floor clears'));
    expect(TutorialPresenter.card(state)!.text, contains('beat a boss'));

    state = TutorialMachine.dismissTip(state, TutorialSteps.farmStrength).state;
    expect(TutorialPresenter.card(state)?.id, TutorialSteps.campAbout);
    expect(TutorialPresenter.card(state)!.text, contains('Gold Find'));
    expect(TutorialPresenter.card(state)!.text, contains('Lore Font'));

    state = TutorialMachine.dismissTip(state, TutorialSteps.campAbout).state;
    expect(TutorialPresenter.card(state)?.id, TutorialSteps.mapAbout);
    expect(TutorialPresenter.card(state)!.text, contains('mean level'));

    state = TutorialMachine.dismissTip(state, TutorialSteps.mapAbout).state;
    expect(TutorialPresenter.card(state)?.id, TutorialSteps.essenceAbout);
    expect(TutorialPresenter.card(state)!.text, contains('Blessing'));
    expect(state.gold, gold);

    final glowing = open.copyWith(
      gearStash: const [
        EquipmentItem(
          id: 'drop_glow',
          name: 'Sun Blade',
          slot: EquipmentSlot.weapon,
          rarity: LootRarity.legendary,
        ),
      ],
      tutorialProgress: open.tutorialProgress.copyWith(
        settled: [
          for (final id in open.tutorialProgress.settled)
            if (id != TutorialSteps.legendaryDrop) id,
          TutorialSteps.offlineAway,
        ],
      ),
    );
    expect(TutorialPresenter.card(glowing)?.id, TutorialSteps.legendaryDrop);
    expect(TutorialPresenter.card(glowing)!.text, contains('HEROES'));
    expect(
      TutorialMachine.dismissTip(
        glowing,
        TutorialSteps.legendaryDrop,
      ).walletGold,
      0,
    );

    final veteran = open.copyWith(
      offlineSecondsRecovered: 90,
      tutorialProgress: TutorialProgress.existingGame.copyWith(
        status: TutorialStatus.completed,
        fastForwarded: true,
        started: true,
      ),
    );
    final skipped = TutorialMachine.sync(veteran).state;
    expect(
      skipped.tutorialProgress.settledStep(TutorialSteps.offlineAway),
      isTrue,
    );
    expect(
      skipped.tutorialProgress.settledStep(TutorialSteps.scrollsDaily),
      isTrue,
    );
    expect(
      skipped.tutorialProgress.settledStep(TutorialSteps.farmStrength),
      isTrue,
    );
    expect(
      skipped.tutorialProgress.settledStep(TutorialSteps.campAbout),
      isTrue,
    );
    expect(
      skipped.tutorialProgress.settledStep(TutorialSteps.mapAbout),
      isTrue,
    );
    expect(
      skipped.tutorialProgress.settledStep(TutorialSteps.essenceAbout),
      isTrue,
    );
    expect(skipped.tutorialProgress.paid[TutorialSteps.offlineAway], 0);
    expect(skipped.gold, veteran.gold);
  });
}

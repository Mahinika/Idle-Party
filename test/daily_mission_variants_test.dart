import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/mission_board.dart';
import 'package:idle_party/models/dungeon_mode.dart';
import 'package:idle_party/models/dungeon_room.dart';
import 'package:idle_party/models/hero.dart';
import 'package:idle_party/models/loot.dart';
import 'package:idle_party/models/mission.dart';

/// R2-084: Daily-only jobs (chests, flasks, clean floors, upgrades).
void main() {
  GameState fresh() => GameLogic.createInitialState(now: DateTime(2026, 7, 4));

  /// Puts [type] in the Side slot so a day roll cannot replace it mid-test.
  GameState withSide(GameState state, MissionType type, {int target = 2}) {
    final side = MissionBoard.createMission(
      type: type,
      ascensionLevel: 0,
      random: Random(1),
      slot: MissionBoard.sideSlot,
      forceTier: 0,
    ).copyWith(target: target, progress: 0);
    final missions = List<Mission>.from(state.missions);
    missions[MissionBoard.sideSlot] = side;
    return state.copyWith(missions: missions);
  }

  Mission side(GameState s) => s.missions[MissionBoard.sideSlot];

  group('Daily roll', () {
    test('fresh save keeps the kill Daily', () {
      for (var seed = 0; seed < 40; seed++) {
        final m = MissionBoard.createDailyMission(
          ascensionLevel: 0,
          highestFloorCleared: 3,
          random: Random(seed),
        );
        expect(m.type, MissionType.defeatEnemies);
      }
    });

    test('at AL2 the Daily rotates through every variant', () {
      final seen = <MissionType>{};
      for (var seed = 0; seed < 200; seed++) {
        final m = MissionBoard.createDailyMission(
          ascensionLevel: 2,
          highestFloorCleared: MissionBoard.dailyVariantUnlockFloor,
          random: Random(seed),
        );
        expect(MissionBoard.isDailyType(m.type), isTrue);
        expect(m.title, startsWith('Daily: '));
        seen.add(m.type);
      }
      expect(seen, containsAll(MissionBoard.dailyVariantTypes));
      expect(seen, contains(MissionType.defeatEnemies));
    });

    test('depth-0 numbers match the R2-084 table', () {
      expect(MissionBoard.dailyVariantBase(MissionType.openChests, 0), (
        target: 2,
        gold: 32,
        essence: 3,
      ));
      expect(MissionBoard.dailyVariantBase(MissionType.useFlasks, 0), (
        target: 3,
        gold: 24,
        essence: 3,
      ));
      expect(MissionBoard.dailyVariantBase(MissionType.flawlessFloors, 0), (
        target: 1,
        gold: 36,
        essence: 4,
      ));
      expect(MissionBoard.dailyVariantBase(MissionType.wearUpgrades, 0), (
        target: 2,
        gold: 28,
        essence: 3,
      ));
    });

    test('no chest job while the boss floor comes before any chest floor', () {
      for (final al in [0, 1]) {
        expect(MissionBoard.chestFloorReachable(ascensionLevel: al), isFalse);
        for (var seed = 0; seed < 200; seed++) {
          final m = MissionBoard.createDailyMission(
            ascensionLevel: al,
            highestFloorCleared: MissionBoard.dailyVariantUnlockFloor,
            random: Random(seed),
          );
          expect(m.type, isNot(MissionType.openChests));
        }
      }
      expect(MissionBoard.chestFloorReachable(ascensionLevel: 2), isTrue);
      expect(
        MissionBoard.chestFloorReachable(ascensionLevel: 0, endgame: true),
        isTrue,
      );
    });

    test('no-flask challenge never rolls the flask job', () {
      for (var seed = 0; seed < 200; seed++) {
        final m = MissionBoard.createDailyMission(
          ascensionLevel: 1,
          noFlask: true,
          random: Random(seed),
        );
        expect(m.type, isNot(MissionType.useFlasks));
      }
    });

    test('reroll avoids the current Daily type', () {
      for (final current in [
        MissionType.defeatEnemies,
        ...MissionBoard.dailyVariantTypes,
      ]) {
        for (var seed = 0; seed < 30; seed++) {
          final m = MissionBoard.createDailyMission(
            ascensionLevel: 1,
            avoid: current,
            random: Random(seed),
          );
          expect(m.type, isNot(current));
        }
      }
    });

    test('a variant Daily does not force a board rebuild', () {
      final state = fresh();
      final daily = MissionBoard.createMission(
        type: MissionType.openChests,
        ascensionLevel: 0,
        slot: MissionBoard.dailySlot,
        random: Random(3),
        titlePrefix: 'Daily: ',
      );
      final missions = List<Mission>.from(state.missions);
      missions[MissionBoard.dailySlot] = daily;
      expect(MissionBoard.needsQuestBoardRebuild(missions), isFalse);
    });

    test('variant missions round-trip through save JSON', () {
      for (final type in MissionBoard.dailyVariantTypes) {
        final m = MissionBoard.createMission(
          type: type,
          ascensionLevel: 2,
          random: Random(5),
        );
        final back = Mission.fromJson(m.toJson());
        expect(back.type, type);
        expect(back.title, m.title);
      }
    });
  });

  group('Progress hooks', () {
    test('a treasure floor clear opens a chest', () {
      var state = GameLogic.enterDungeon(fresh(), dungeonId: 'sandy');
      state = withSide(state, MissionType.openChests);
      state = state.copyWith(
        currentRoom: state.currentRoom.copyWith(
          type: RoomType.treasure,
          enemyCount: 0,
        ),
        enemies: const [],
      );
      final after = GameLogic.completeCurrentRoom(
        state,
        goldGain: 0,
        skipLootRoll: true,
      );
      expect(side(after).progress, 1);
    });

    test('a fought floor with everyone standing counts as clean', () {
      var state = GameLogic.enterDungeon(fresh(), dungeonId: 'sandy');
      state = withSide(state, MissionType.flawlessFloors);
      expect(state.enemies, isNotEmpty);
      final after = GameLogic.completeCurrentRoom(
        state,
        goldGain: 0,
        skipLootRoll: true,
      );
      expect(side(after).progress, 1);
    });

    test('a FARM loop is not a clean floor', () {
      var state = GameLogic.enterDungeon(fresh(), dungeonId: 'sandy');
      state = withSide(
        state,
        MissionType.flawlessFloors,
      ).copyWith(dungeonMode: DungeonMode.farm);
      final after = GameLogic.completeCurrentRoom(
        state,
        goldGain: 0,
        skipLootRoll: true,
      );
      expect(side(after).progress, 0);
    });

    test('a floor where a hero fell is not clean', () {
      var state = GameLogic.enterDungeon(fresh(), dungeonId: 'sandy');
      state = withSide(state, MissionType.flawlessFloors);
      final heroes = [
        for (var i = 0; i < state.heroes.length; i++)
          i == 0 ? state.heroes[i].copyWith(currentHp: 0) : state.heroes[i],
      ];
      state = state.copyWith(heroes: heroes);
      final after = GameLogic.completeCurrentRoom(
        state,
        goldGain: 0,
        skipLootRoll: true,
      );
      expect(side(after).progress, 0);
    });

    test('drinking a flask in the cave counts; in town it does not', () {
      final flask = GameLogic.createMarketFlask(salt: 7);
      GameState hurt(GameState s) => s.copyWith(
        heroes: [
          for (final h in s.heroes)
            h.copyWith(currentHp: max(1, s.effectiveHeroMaxHp(h) ~/ 2)),
        ],
        gearStash: <EquipmentItem>[flask],
      );

      var cave = GameLogic.enterDungeon(fresh(), dungeonId: 'sandy');
      cave = hurt(withSide(cave, MissionType.useFlasks));
      expect(GameLogic.canUseConsumable(cave), isTrue);
      expect(side(GameLogic.useConsumable(cave)).progress, 1);

      final town = hurt(withSide(fresh(), MissionType.useFlasks));
      expect(town.inDungeon, isFalse);
      expect(side(GameLogic.useConsumable(town)).progress, 0);
    });

    test('AUTO EQUIP and a manual upgrade equip count worn upgrades', () {
      final staff =
          GameLogic.createEquipment(
            slot: EquipmentSlot.weapon,
            rarity: LootRarity.rare,
            battleNumber: 8,
            bias: HeroRole.mage,
          ).copyWith(
            attackBonus: 14,
            intellectBonus: 14,
            spellPowerBonus: 10,
            affinity: HeroRole.mage.name,
          );
      final base = fresh();
      final mage = base.heroes.firstWhere(
        (h) => h.gearAffinity == HeroRole.mage,
      );
      final party = withSide(
        base
            .withActiveParty([mage.copyWith(level: 20, clearEquipped: true)])
            .copyWith(gearStash: <EquipmentItem>[staff]),
        MissionType.wearUpgrades,
      );

      final auto = GameLogic.autoEquipBetterGearResult(party);
      expect(auto.equipped, 1);
      expect(side(auto.state).progress, 1);

      expect(
        GameLogic.autoEquipWouldWear(party, staff.id, heroIndex: 0),
        isTrue,
      );
      final manual = GameLogic.equipFromStash(party, staff.id, heroIndex: 0);
      expect(manual.gearStash.any((g) => g.id == staff.id), isFalse);
      expect(side(manual).progress, 1);
    });
  });

  test('mid-fight mission hooks do not spend combat RNG on calendar roll', () {
    var state = GameLogic.createInitialState(
      now: DateTime.utc(2026, 8, 1, 12),
    ).copyWith(inDungeon: true);
    final missions = List<Mission>.from(state.missions);
    missions[MissionBoard.dailySlot] = Mission(
      id: 'daily_wear',
      type: MissionType.wearUpgrades,
      title: 'Daily: Wear 1 upgrade',
      target: 3,
      progress: 0,
      goldReward: 1,
      essenceReward: 1,
      tier: 0,
    );
    state = state.copyWith(missions: missions);

    GameLogic.random = Random(4242);
    GameLogic.random.nextDouble();
    GameLogic.random = Random(4242);
    GameLogic.random.nextDouble();
    state = MissionBoard.applyMissionProgress(state, upgradesWorn: 1);
    final afterCombatRoll = GameLogic.random.nextDouble();

    GameLogic.random = Random(4242);
    GameLogic.random.nextDouble();
    final expectedNextCombatRoll = GameLogic.random.nextDouble();
    expect(afterCombatRoll, expectedNextCombatRoll);
    expect(state.missions[MissionBoard.dailySlot].progress, 1);
  });
}

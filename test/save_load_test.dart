import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/home_layout.dart';
import 'package:idle_party/models/combat_numbers_density.dart';
import 'package:idle_party/models/achievement_def.dart';
import 'package:idle_party/models/dungeon_mode.dart';
import 'package:idle_party/models/hero.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/models/loot.dart';
import 'package:idle_party/models/pet.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

void main() {
  test('GameState JSON round-trips core fields', () {
    var state = GameLogic.createInitialState(now: DateTime(2026, 7, 25, 12));
    state = GameLogic.enterDungeon(state, dungeonId: 'sandy');
    state = GameLogic.setDungeonMode(state, DungeonMode.farm);
    state = state.copyWith(
      gold: 777,
      essence: 12,
      attackBonus: 4,
      defenseBonus: 3,
      vitalityBonus: 12,
      masteryBonus: 8,
      sanctuaryDefenseLevel: 3,
      highestFloorCleared: 3,
      ascensionLevel: 1,
      godHandLevel: 2,
      autoSellMaxPower: 30,
      autoSellMaxRarity: 2,
      autoDisassembleMaxIlvl: 18,
      autoDisassembleMaxRarity: 1,
      soundMuted: true,
      colorblindMode: true,
      uiTextScale: 1.3,
      sfxVolume: 0.35,
      ambienceVolume: 0.15,
      musicVolume: 0.65,
      reducedVfx: true,
      rogueUnlocked: true,
      offlineSecondsRecovered: 90,
      layoutSeed: 4242,
      wipeStreakKey: 'sandy:3',
      wipeStreakCount: 3,
      wipeAdviceLine: 'Upgrade ATK in FORGE',
      wipeScanLine: 'Pack 40% left · 1200 dealt · 800 taken',
    );
    state = GameLogic.ensureRogueHero(state);

    final raw = state.toJson();
    final encoded = jsonEncode(raw);
    final decoded = GameLogic.stateFromJson(
      jsonDecode(encoded) as Map<String, dynamic>,
    );

    // Load re-evaluates achievements and grants essence for unmet unlocks.
    final grant =
        (AchievementCatalog.byId('first_floor')?.essenceReward ?? 0) +
        (AchievementCatalog.byId('first_ascend')?.essenceReward ?? 0);
    expect(decoded.gold, 777);
    expect(decoded.essence, 12 + grant);
    expect(
      decoded.achievements,
      containsAll(['first_floor', 'first_ascend']),
    );
    expect(decoded.attackBonus, 4);
    expect(decoded.defenseBonus, 3);
    expect(decoded.vitalityBonus, 12);
    expect(decoded.masteryBonus, 8);
    expect(decoded.sanctuaryDefenseLevel, 3);
    expect(decoded.highestFloorCleared, 3);
    expect(decoded.ascensionLevel, 1);
    expect(decoded.godHandLevel, 2);
    expect(decoded.autoSellMaxPower, 30);
    expect(decoded.autoSellMaxRarity, 2);
    expect(decoded.autoDisassembleMaxIlvl, 18);
    expect(decoded.autoDisassembleMaxRarity, 1);
    expect(decoded.soundMuted, isTrue);
    expect(decoded.colorblindMode, isTrue);
    expect(decoded.uiTextScale, closeTo(1.3, 0.001));
    expect(decoded.sfxVolume, closeTo(0.35, 0.001));
    expect(decoded.ambienceVolume, closeTo(0.15, 0.001));
    expect(decoded.musicVolume, closeTo(0.65, 0.001));
    expect(decoded.reducedVfx, isTrue);
    expect(decoded.vfxQuality.name, 'lite');
    expect(decoded.rogueUnlocked, isTrue);
    expect(decoded.offlineSecondsRecovered, 90);
    expect(decoded.layoutSeed, 4242);
    expect(decoded.dungeonId, 'sandy');
    expect(decoded.dungeonMode, DungeonMode.farm);
    expect(decoded.inDungeon, isTrue);
    expect(decoded.wipeStreakKey, 'sandy:3');
    expect(decoded.wipeStreakCount, 3);
    expect(decoded.wipeAdviceLine, 'Upgrade ATK in FORGE');
    expect(decoded.wipeScanLine, 'Pack 40% left · 1200 dealt · 800 taken');
    expect(decoded.heroes.length, state.heroes.length);
    // Load may run syncSpecUnlocks and bump lastUpdated.
    expect(!decoded.lastUpdated.isBefore(state.lastUpdated), isTrue);
  });

  test('legacy saves default forge mastery and Aegis track to 0', () {
    final json = GameLogic.createInitialState(
      now: DateTime(2026, 9, 12),
    ).toJson();
    json.remove('masteryBonus');
    json.remove('sanctuaryDefenseLevel');
    final meta = Map<String, dynamic>.from(json['metaDepth'] as Map);
    meta.remove('sanctuaryDefensePrestige');
    json['metaDepth'] = meta;
    final loaded = GameLogic.stateFromJson(json);
    expect(loaded.masteryBonus, 0);
    expect(loaded.sanctuaryDefenseLevel, 0);
    expect(loaded.metaDepth.sanctuaryDefensePrestige, 0);
  });

  test('equipped gear and stash survive serialization', () {
    var state = GameLogic.createInitialState(now: DateTime(2026, 7, 25));
    final weapon = GameLogic.createEquipment(
      slot: EquipmentSlot.weapon,
      rarity: LootRarity.rare,
      battleNumber: 5,
      bias: HeroRole.warrior,
    );
    final cloak = GameLogic.createEquipment(
      slot: EquipmentSlot.cloak,
      rarity: LootRarity.uncommon,
      battleNumber: 4,
      bias: HeroRole.mage,
    );
    // Prefer per-hero gear (current save shape).
    final heroes = [
      state.heroes.first.copyWith(
        equipped: {EquipmentSlot.weapon: weapon, EquipmentSlot.cloak: cloak},
      ),
      ...state.heroes.skip(1),
    ];
    state = state.copyWith(heroes: heroes, gearStash: [cloak]);

    final round = GameLogic.stateFromJson(state.toJson());
    expect(
      round.heroes.first.equipped[EquipmentSlot.weapon]?.name,
      weapon.name,
    );
    expect(round.heroes.first.equipped[EquipmentSlot.cloak]?.name, cloak.name);
    expect(round.gearStash, isNotEmpty);
    expect(round.gearStash.first.name, cloak.name);
  });

  test('load-time gear cleanups keep the saved lastUpdated (review #1)', () {
    final savedAt = DateTime(2026, 7, 25, 8, 30);
    var state = GameLogic.createInitialState(now: savedAt);
    // An over-full bag makes clampStashToCap salvage on load.
    final overfull = [
      for (var i = 0; i < 70; i++)
        GameLogic.createEquipment(
          slot: EquipmentSlot.cloak,
          rarity: LootRarity.common,
          battleNumber: 3,
          bias: HeroRole.warrior,
        ),
    ];
    // A worn piece with a visual id an older build wrote gets normalized.
    final oldLook = GameLogic.createEquipment(
      slot: EquipmentSlot.weapon,
      rarity: LootRarity.rare,
      battleNumber: 5,
      bias: HeroRole.warrior,
    ).copyWith(visualSetId: 'retired_visual_id_from_old_build');
    final heroes = [
      state.heroes.first.copyWith(
        equipped: {EquipmentSlot.weapon: oldLook},
      ),
      ...state.heroes.skip(1),
    ];
    state = state.copyWith(
      heroes: heroes,
      gearStash: overfull,
      lastUpdated: savedAt,
    );

    final loaded = GameLogic.stateFromJson(
      jsonDecode(jsonEncode(state.toJson())) as Map<String, dynamic>,
    );

    // The cleanup did run…
    expect(loaded.gearStash.length, lessThan(overfull.length));
    // …but time away must still be measured from the saved moment.
    expect(loaded.lastUpdated, savedAt);
  });

  test('SharedPreferences storage load/save round-trip', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storage = SharedPreferencesGameStorage(preferences: prefs);

    var state = GameLogic.createInitialState(now: DateTime(2026, 7, 25));
    state = state.copyWith(gold: 321, essence: 7, highestFloorCleared: 2);
    await storage.save(state);

    final loaded = await storage.load();
    expect(loaded, isNotNull);
    expect(loaded!.gold, 321);
    expect(
      loaded.essence,
      7 + (AchievementCatalog.byId('first_floor')?.essenceReward ?? 0),
    );
    expect(loaded.achievements, contains('first_floor'));
    expect(loaded.highestFloorCleared, 2);
  });

  test('boot applies offline progress into director summary', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storage = SharedPreferencesGameStorage(preferences: prefs);

    var saved = GameLogic.enterDungeon(
      GameLogic.createInitialState(now: DateTime(2026, 7, 25)),
      dungeonId: 'sandy',
    );
    saved = GameLogic.setDungeonMode(saved, DungeonMode.farm);
    saved = saved.copyWith(
      lastUpdated: DateTime.now().subtract(const Duration(minutes: 30)),
    );
    await storage.save(saved);

    final director = GameDirector(storage, enableSpatialLoop: false);
    await director.boot();

    expect(director.isLoading, isFalse);
    expect(director.state.gold, greaterThan(saved.gold));
    expect(director.offlineSummary, isNotNull);
    expect(director.offlineSummary!.headline, contains('Away'));
    expect(director.toast, isNotNull);

    director.dismissOfflineSummary();
    expect(director.offlineSummary, isNull);
    director.dispose();
  });

  test('fromJson merges orphan activePet into ownedPets', () {
    final pet = Pet(
      id: 'ash_fox_1',
      name: 'Ash Fox',
      attackBonus: 3,
      speciesId: 'ash_fox',
      rarity: PetRarity.rare,
      affinityDungeonId: 'hell',
    );
    final json = GameLogic.createInitialState(
      now: DateTime(2026, 8, 1),
    ).copyWith(activePet: pet, ownedPets: const <Pet>[]).toJson();
    // Simulate desync: active present, roster empty.
    json['ownedPets'] = <dynamic>[];
    json['activePet'] = pet.toJson();
    final loaded = GameState.fromJson(json);
    expect(loaded.ownedPets, hasLength(1));
    expect(loaded.activePet?.id, pet.id);
    expect(loaded.ownedPets.first.id, pet.id);
  });

  test('corrupt SharedPreferences save is quarantined on load', () async {
    SharedPreferences.setMockInitialValues({'idle_party_save_v2': '{not-json'});
    final prefs = await SharedPreferences.getInstance();
    final storage = SharedPreferencesGameStorage(preferences: prefs);

    expect(await storage.hasSave(), isTrue);
    expect(await storage.load(), isNull);
    expect(await storage.hasSave(), isFalse);
    expect(prefs.getString('idle_party_save_v2_corrupt'), '{not-json');
  });

  test('a second quarantine keeps the first copy (review #8)', () async {
    SharedPreferences.setMockInitialValues({
      'idle_party_slots_ready': true,
      'idle_party_save_slot_0': '{second-bad',
      'idle_party_save_slot_0_corrupt': '{first-bad',
    });
    final prefs = await SharedPreferences.getInstance();
    final storage = SharedPreferencesGameStorage(preferences: prefs);

    expect(await storage.load(), isNull);
    expect(prefs.getString('idle_party_save_slot_0_corrupt'), '{second-bad');
    expect(
      prefs.getString('idle_party_save_slot_0_corrupt_older'),
      '{first-bad',
    );
  });

  test('corrupt v2 recovers from valid legacy v1', () async {
    final v1 = await File('test/fixtures/save_v1.json').readAsString();
    SharedPreferences.setMockInitialValues({
      'idle_party_save_v2': '{not-json',
      'idle_party_save_v1': v1,
    });
    final prefs = await SharedPreferences.getInstance();
    final storage = SharedPreferencesGameStorage(preferences: prefs);

    final loaded = await storage.load();
    expect(loaded, isNotNull);
    expect(loaded!.gold, 1450);
    expect(prefs.getString('idle_party_save_v2'), isNull);
    expect(prefs.getString('idle_party_save_v1'), isNotNull);
    expect(prefs.getString('idle_party_save_v2_corrupt'), '{not-json');
  });

  test(
    'legacy v2 save becomes SAVE 1 and leaves the other slots empty',
    () async {
      final state = GameLogic.createInitialState(
        now: DateTime(2026, 8, 21),
        partyName: 'Old Guard',
      );
      SharedPreferences.setMockInitialValues({
        'idle_party_save_v2': jsonEncode(state.toJson()),
      });
      final prefs = await SharedPreferences.getInstance();
      final storage = SharedPreferencesGameStorage(preferences: prefs);

      final slots = await storage.listSlots();
      expect(slots, hasLength(5));
      expect(slots[0].partyName, 'Old Guard');
      expect(slots[0].occupied, isTrue);
      expect(slots[1].occupied, isFalse);
      expect(slots[4].occupied, isFalse);
      expect((await storage.load())!.partyName, 'Old Guard');
      expect(storage.activeSlotIndex, 0);
    },
  );

  test('legacy save without wipe streak fields stays quiet', () {
    final state = GameLogic.createInitialState(now: DateTime(2026, 8, 21));
    final json = Map<String, dynamic>.from(state.toJson());
    json.remove('wipeStreakKey');
    json.remove('wipeStreakCount');
    json.remove('wipeAdviceLine');
    json.remove('wipeScanLine');
    final loaded = GameLogic.stateFromJson(json);
    expect(loaded.wipeStreakKey, '');
    expect(loaded.wipeStreakCount, 0);
    expect(loaded.wipeAdviceLine, '');
    expect(loaded.wipeScanLine, '');
  });

  test('title screen does not persist until New Game', () async {
    final storage = InMemoryGameStorage();
    final director = GameDirector(storage, enableSpatialLoop: false);
    await director.boot();
    expect(director.hasExistingSave, isFalse);
    await director.debugTryPersist();
    expect(await storage.load(), isNull);

    await director.startNewGame(
      HeroSpecs.starterUnlocked,
      partyName: 'Cave Company',
    );
    expect(director.hasExistingSave, isTrue);
    expect(director.state.partyName, 'Cave Company');
    expect(await storage.load(), isNotNull);
    expect((await storage.load())!.partyName, 'Cave Company');

    director.armNewGameSlot(1);
    await director.startNewGame(
      HeroSpecs.starterUnlocked,
      partyName: 'Second Watch',
    );
    expect(director.activeSaveSlot, 1);
    expect(director.state.partyName, 'Second Watch');
    expect(director.saveSlots[0].partyName, 'Cave Company');
    expect(director.saveSlots[1].partyName, 'Second Watch');
    expect(director.saveSlots[2].occupied, isFalse);
    expect((await storage.loadSlot(0))!.partyName, 'Cave Company');

    expect(await director.openSaveSlot(0), isTrue);
    expect(director.state.partyName, 'Cave Company');
    expect(director.activeSaveSlot, 0);
    director.dispose();
  });

  test('partyName round-trips, defaults on legacy, and survives Rebirth', () {
    final named = GameLogic.createInitialState(
      now: DateTime(2026, 8, 22),
      partyName: 'The Ember Guard',
    );
    expect(named.partyName, 'The Ember Guard');
    expect(
      GameLogic.stateFromJson(named.toJson()).partyName,
      'The Ember Guard',
    );

    final json = Map<String, dynamic>.from(
      GameLogic.createInitialState(now: DateTime(2026, 8, 22)).toJson(),
    );
    json.remove('partyName');
    expect(GameLogic.stateFromJson(json).partyName, 'The Party');

    json['partyName'] = 'sh1t';
    expect(GameLogic.stateFromJson(json).partyName, 'The Party');

    final ready = named.copyWith(bossVictories: 2);
    final ascended = GameLogic.ascend(ready, now: DateTime(2026, 8, 23));
    expect(ascended.partyName, 'The Ember Guard');
    expect(ascended.ascensionLevel, 1);
  });

  test('clipboard import marks the save real and writes storage', () async {
    final storage = InMemoryGameStorage();
    final director = GameDirector(storage, enableSpatialLoop: false);
    await director.boot();
    final raw = GameLogic.exportSaveJson(
      GameLogic.createInitialState(
        now: DateTime(2026, 8, 21),
      ).copyWith(gold: 999),
    );
    expect(await director.importSaveJson(raw), isTrue);
    expect(director.hasExistingSave, isTrue);
    await director.debugTryPersist();
    expect((await storage.load())?.gold, 999);
    director.dispose();
  });

  test('director will not sell hidden Loadout Folio', () async {
    final seeded = GameLogic.createInitialState(
      now: DateTime(2026, 8, 21),
    ).copyWith(essence: 500, ascensionLevel: 10);
    final storage = InMemoryGameStorage(seeded);
    final director = GameDirector(
      storage,
      initialState: seeded,
      enableSpatialLoop: false,
    );
    await director.boot();
    final essence = director.state.essence;
    final slots = director.state.metaDepth.loadoutBonusSlots;
    director.buyPrestigeShopItem('loadout_slot');
    expect(director.state.essence, essence);
    expect(director.state.metaDepth.loadoutBonusSlots, slots);
    director.dispose();
  });

  test('legacy heroes default Human and family sex without wipe', () {
    final named = GameLogic.createInitialState(now: DateTime(2026, 9, 19));
    expect(named.heroes.every((h) => h.race == HeroRace.human), isTrue);
    final healer = named.heroes.firstWhere(
      (h) => h.specId == HeroSpecId.discipline,
    );
    expect(healer.sex, HeroSex.female);
    final shield = named.heroes.firstWhere(
      (h) => h.specId == HeroSpecId.protection,
    );
    expect(shield.sex, HeroSex.male);

    final json = named.toJson();
    for (final key in ['heroRoster', 'heroes']) {
      final list = (json[key] as List).cast<Map<String, dynamic>>();
      for (final hero in list) {
        hero.remove('race');
        hero.remove('sex');
      }
    }
    final loaded = GameLogic.stateFromJson(json);
    expect(loaded.heroes.every((h) => h.race == HeroRace.human), isTrue);
    expect(
      loaded.heroes.firstWhere((h) => h.specId == HeroSpecId.discipline).sex,
      HeroSex.female,
    );
    expect(
      loaded.heroes.firstWhere((h) => h.specId == HeroSpecId.protection).sex,
      HeroSex.male,
    );
    expect(loaded.gold, named.gold);
    expect(loaded.heroes.length, named.heroes.length);
  });

  test('mixed per-hero races round-trip on New Game', () {
    final state = GameLogic.createInitialState(
      now: DateTime(2026, 9, 19),
      partyRaces: const [HeroRace.nightElf, HeroRace.human, HeroRace.nightElf],
    );
    expect(
      state.heroes.firstWhere((h) => h.specId == HeroSpecId.protection).race,
      HeroRace.nightElf,
    );
    expect(
      state.heroes.firstWhere((h) => h.specId == HeroSpecId.discipline).race,
      HeroRace.human,
    );
    expect(
      state.heroes.firstWhere((h) => h.specId == HeroSpecId.protection).sex,
      HeroSex.male,
    );
    expect(
      state.heroes.firstWhere((h) => h.specId == HeroSpecId.discipline).sex,
      HeroSex.female,
    );
    final femaleWarrior = GameLogic.createInitialState(
      now: DateTime(2026, 9, 19),
      partySexes: const [HeroSex.female, HeroSex.male, HeroSex.male],
    );
    expect(femaleWarrior.heroes.first.sex, HeroSex.female);
    expect(
      state.heroes.firstWhere((h) => h.specId == HeroSpecId.fire).race,
      HeroRace.nightElf,
    );
    final loaded = GameLogic.stateFromJson(state.toJson());
    expect(
      loaded.heroes.firstWhere((h) => h.specId == HeroSpecId.protection).race,
      HeroRace.nightElf,
    );
    expect(
      loaded.heroes.firstWhere((h) => h.specId == HeroSpecId.discipline).race,
      HeroRace.human,
    );
    expect(
      loaded.heroes.firstWhere((h) => h.specId == HeroSpecId.fire).race,
      HeroRace.nightElf,
    );
  });

  test('Night Elf party look round-trips and survives Rebirth', () {
    var state = GameLogic.createInitialState(
      now: DateTime(2026, 9, 19),
      partyRace: HeroRace.nightElf,
    );
    expect(state.heroes.every((h) => h.race == HeroRace.nightElf), isTrue);
    final loaded = GameLogic.stateFromJson(state.toJson());
    expect(loaded.heroes.every((h) => h.race == HeroRace.nightElf), isTrue);

    final mage = loaded.heroes.firstWhere((h) => h.specId == HeroSpecId.fire);
    final humanMage = GameLogic.setHeroLook(
      loaded,
      heroId: mage.id,
      race: HeroRace.human,
    );
    expect(
      humanMage.heroes.firstWhere((h) => h.id == mage.id).race,
      HeroRace.human,
    );
    expect(
      humanMage.heroes
          .firstWhere((h) => h.specId == HeroSpecId.protection)
          .race,
      HeroRace.nightElf,
    );

    final ready = state.copyWith(bossVictories: 2);
    final ascended = GameLogic.ascend(ready, now: DateTime(2026, 9, 20));
    expect(ascended.heroes.every((h) => h.race == HeroRace.nightElf), isTrue);
    expect(
      ascended.heroRoster.any((h) => h.specId == HeroSpecs.ascendUnlockSpec),
      isTrue,
    );
    expect(
      ascended.heroRoster
          .firstWhere((h) => h.specId == HeroSpecs.ascendUnlockSpec)
          .race,
      HeroRace.nightElf,
    );
  });

  test('combat HUD toggles round-trip and survive Rebirth', () {
    var state = GameLogic.createInitialState(now: DateTime(2026, 9, 20));
    state = state.copyWith(
      hideHealFloaters: true,
      compactCombatNumbers: true,
      combatNumbersDensity: CombatNumbersDensity.off,
      alwaysShowEnemyHp: false,
    );
    final loaded = GameLogic.stateFromJson(state.toJson());
    expect(loaded.hideHealFloaters, isTrue);
    expect(loaded.compactCombatNumbers, isTrue);
    expect(loaded.combatNumbersDensity, CombatNumbersDensity.off);
    expect(loaded.alwaysShowEnemyHp, isFalse);

    final missing = Map<String, dynamic>.from(state.toJson())
      ..remove('hideHealFloaters')
      ..remove('compactCombatNumbers')
      ..remove('combatNumbersDensity')
      ..remove('alwaysShowEnemyHp');
    final legacy = GameLogic.stateFromJson(missing);
    expect(legacy.hideHealFloaters, isFalse);
    expect(legacy.compactCombatNumbers, isFalse);
    expect(legacy.combatNumbersDensity, CombatNumbersDensity.all);
    expect(legacy.alwaysShowEnemyHp, isFalse);

    expect(
      GameLogic.createInitialState(now: DateTime(2026, 9, 20)).combatNumbersDensity,
      CombatNumbersDensity.fewer,
    );

    final ascended = GameLogic.ascend(
      loaded.copyWith(bossVictories: 2),
      now: DateTime(2026, 9, 21),
    );
    expect(ascended.hideHealFloaters, isTrue);
    expect(ascended.compactCombatNumbers, isTrue);
    expect(ascended.combatNumbersDensity, CombatNumbersDensity.off);
    expect(ascended.alwaysShowEnemyHp, isFalse);
  });

  test('LOOK race change snaps sex to the kit family default', () {
    var state = GameLogic.createInitialState(now: DateTime(2026, 9, 20));
    final tank = state.heroes.firstWhere(
      (h) => h.specId == HeroSpecId.protection,
    );
    state = GameLogic.setHeroLook(state, heroId: tank.id, race: HeroRace.orc);
    final orc = state.heroes.firstWhere((h) => h.id == tank.id);
    expect(orc.race, HeroRace.orc);
    expect(orc.sex, HeroSex.male);
    final healer = state.heroes.firstWhere(
      (h) => h.specId == HeroSpecId.discipline,
    );
    state = GameLogic.setHeroLook(
      state,
      heroId: healer.id,
      race: HeroRace.tauren,
    );
    expect(
      state.heroes.firstWhere((h) => h.id == healer.id).sex,
      HeroSex.female,
    );
  });

  test('save returns false when setString returns false', () async {
    SharedPreferences.setMockInitialValues({});
    SharedPreferencesStorePlatform.instance = _RejectingPrefsStore();
    addTearDown(() => SharedPreferences.setMockInitialValues({}));
    final prefs = await SharedPreferences.getInstance();
    final storage = SharedPreferencesGameStorage(preferences: prefs);
    final state = GameLogic.createInitialState(now: DateTime(2026, 10, 31));
    expect(await storage.save(state), isFalse);
  });

  test('save propagates a thrown write', () async {
    SharedPreferences.setMockInitialValues({});
    SharedPreferencesStorePlatform.instance = _ThrowingPrefsStore();
    addTearDown(() => SharedPreferences.setMockInitialValues({}));
    final prefs = await SharedPreferences.getInstance();
    final storage = SharedPreferencesGameStorage(preferences: prefs);
    final state = GameLogic.createInitialState(now: DateTime(2026, 10, 31));
    await expectLater(storage.save(state), throwsA(isA<StateError>()));
  });

  test('home layout: missing JSON is home, classic round-trips, Rebirth keeps it', () {
    var state = GameLogic.createInitialState(now: DateTime(2026, 9, 20));
    state = state.copyWith(
      homeLayout: HomeLayout.home,
      homePanelFull: true,
      bossVictories: 2,
    );
    final loaded = GameLogic.stateFromJson(state.toJson());
    expect(loaded.homeLayout, HomeLayout.home);
    expect(loaded.homePanelFull, isTrue);

    final missing = Map<String, dynamic>.from(state.toJson())
      ..remove('homeLayout')
      ..remove('homePanelFull');
    final legacy = GameLogic.stateFromJson(missing);
    expect(legacy.homeLayout, HomeLayout.home);
    expect(legacy.homePanelFull, isTrue);

    final forgedJson = Map<String, dynamic>.from(state.toJson())
      ..remove('homePanelFull')
      ..['attackBonus'] = 2;
    expect(
      GameLogic.stateFromJson(forgedJson).homePanelFull,
      isFalse,
    );

    final classicJson = Map<String, dynamic>.from(state.toJson())
      ..['homeLayout'] = 'classic'
      ..['gold'] = 4242
      ..['partyName'] = 'Classic Party';
    final classic = GameLogic.stateFromJson(classicJson);
    expect(classic.homeLayout, HomeLayout.home);
    expect(classic.gold, 4242);
    expect(classic.partyName, 'Classic Party');
    expect(classic.heroes, isNotEmpty);
    expect(classic.toJson()['homeLayout'], 'home');

    final ascended = GameLogic.ascend(loaded, now: DateTime(2026, 9, 21));
    expect(ascended.homeLayout, HomeLayout.home);
    expect(ascended.homePanelFull, isTrue);
  });
}

class _RejectingPrefsStore extends InMemorySharedPreferencesStore {
  _RejectingPrefsStore() : super.empty();

  @override
  Future<bool> setValue(String valueType, String key, Object value) async =>
      false;
}

class _ThrowingPrefsStore extends InMemorySharedPreferencesStore {
  _ThrowingPrefsStore() : super.empty();

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    throw StateError('disk full');
  }
}

part of 'game_logic.dart';

/// Shown Ascend essence (stipend + milestone) for [level].
///
/// AL1 is 10 and AL2 is 30. Later levels keep the linear step when it is
/// already half again, and lift the rest to that floor.
int _ascendShownEssence(int level) {
  final n = level.clamp(1, GameLogic.maxAscensionLevel);
  var shown = 10;
  if (n == 1) return shown;
  for (var lv = 2; lv <= n; lv++) {
    final linear =
        7 + (lv - 1) * 23 + MetaSystems.ascendMilestoneReward(lv - 1, lv);
    final halfAgain = (shown * 3 + 1) ~/ 2;
    shown = linear > halfAgain ? linear : halfAgain;
  }
  return shown;
}

/// Repeating essence, without the one-time milestone the dialog adds back.
int _ascendEssenceStipend(int newLevel) {
  final level = newLevel.clamp(1, GameLogic.maxAscensionLevel);
  final stipend =
      _ascendShownEssence(level) -
      MetaSystems.ascendMilestoneReward(level - 1, level);
  return stipend < 1 ? 1 : stipend;
}

/// Prestige wipe shared by Ascend and AL20 Reborn: gold, forge, drops, floors.
/// Keeps hero levels, zone clears, Apex, relics, and other meta.
GameState _applyPrestigeRunWipe(GameState state) {
  var apexVault = List<EquipmentItem>.from(state.apexVault);
  for (final item in state.gearStash) {
    if (item.isApex) apexVault.add(item);
  }
  return ApexForge.normalizeApexDuplicates(
    state.copyWith(
      gold: 0,
      attackBonus: 0,
      defenseBonus: 0,
      vitalityBonus: 0,
      moveSpeedBonus: 0,
      attackSpeedBonus: 0,
      critBonus: 0,
      masteryBonus: 0,
      gearStash: const <EquipmentItem>[],
      marketListings: const <MarketListing>[],
      loadouts: const <GearLoadout>[],
      recentLoot: const <LootDrop>[],
      highestFloorCleared: 0,
      lastFloorClearSec: 0,
      roomHappeningClaim: '',
      heroRoster: [
        for (final hero in state.heroRoster)
          hero.copyWith(equipped: _starterKeepingApex(hero)),
      ],
      apexVault: apexVault,
      clearEquipped: true,
    ),
  );
}

Map<EquipmentSlot, EquipmentItem> _starterKeepingApex(PartyHero hero) {
  final next = <EquipmentSlot, EquipmentItem>{};
  for (final e in hero.equipped.entries) {
    if (e.value.isApex) next[e.key] = e.value;
  }
  final starter = StarterGear.forSpec(hero.specId);
  final weapon = next[EquipmentSlot.weapon] ?? starter[EquipmentSlot.weapon];
  final blocksOh = weapon?.handed == WeaponHanded.twoHand;
  for (final e in starter.entries) {
    if (next.containsKey(e.key)) continue;
    if (blocksOh && e.key == EquipmentSlot.offHand) continue;
    next[e.key] = e.value;
  }
  return next;
}

/// Ascend prestige: raise AL, stack Blessing, unlock kits, reset the run bag.
GameState _ascendGameState(GameState state, {DateTime? now}) {
  if (!GameLogic.canAscend(state)) {
    return state;
  }

  final clock = (now ?? DateTime.now()).toUtc();
  final nextLevel = state.ascensionLevel + 1;
  final milestoneBonus = MetaSystems.ascendMilestoneReward(
    state.ascensionLevel,
    nextLevel,
  );

  final streak = state.metaDepth.noWipeAscendReady
      ? state.metaDepth.ascendStreak + 1
      : 0;
  final bestStreak = max(state.metaDepth.bestAscendStreak, streak);
  final streakEssence = MetaSystems.ascendStreakEssence(state);
  final legacyGain = (nextLevel ~/ 5) - (state.ascensionLevel ~/ 5);
  final titles = List<String>.from(state.metaDepth.titles);
  for (final entry in AscendTitles.byAl.entries) {
    if (nextLevel >= entry.key && !titles.contains(entry.value)) {
      titles.add(entry.value);
    }
  }
  final trophies = List<String>.from(state.metaDepth.zoneTrophies);
  for (final d in DungeonCatalog.all) {
    if (d.number <= state.highestDungeonCleared && !trophies.contains(d.id)) {
      trophies.add(d.id);
    }
  }
  final unlockedSpecs = <String>{
    ...state.metaDepth.unlockedSpecs,
    for (final s in HeroSpecs.starterUnlocked) s.name,
    HeroSpecs.ascendUnlockSpec.name,
  }.toList();

  var base = _applyPrestigeRunWipe(GameLogic.leaveDungeon(state));
  final preservedEssence =
      base.essence +
      GameLogic.ascendEssenceReward(nextLevel) +
      milestoneBonus +
      streakEssence;
  final nextMeta = base.metaDepth.copyWith(
    ascendStreak: streak,
    bestAscendStreak: bestStreak,
    lifetimeAscends: base.metaDepth.lifetimeAscends + 1,
    titles: titles,
    legacyPoints: base.metaDepth.legacyPoints + legacyGain,
    heirloomAlBonus: nextLevel ~/ 5,
    zoneTrophies: trophies,
    noWipeAscendReady: true,
    unlockedSpecs: unlockedSpecs,
    ascendBlessings: base.metaDepth.ascendBlessings + 1,
    dailyQuestDate: MetaSystems.dailyDateKey(clock),
    questWeekKey: GameLogic.isoWeekKey(clock),
    freshPrestige: true,
    embers: base.metaDepth.embers + 4 + nextLevel,
  );

  var preservedRoster = List<PartyHero>.from(base.heroRoster);
  if (!preservedRoster.any((h) => h.specId == HeroSpecs.ascendUnlockSpec)) {
    final seedPool = preservedRoster.isNotEmpty ? preservedRoster : base.heroes;
    final seedLevel = seedPool.isEmpty
        ? 1
        : max(
            1,
            seedPool.fold<int>(0, (s, h) => s + h.level) ~/ seedPool.length,
          );
    preservedRoster = [
      ...preservedRoster,
      PartyHero.starting(
        name: HeroSpecs.def(HeroSpecs.ascendUnlockSpec).defaultName,
        specId: HeroSpecs.ascendUnlockSpec,
        stats: PartyHero.startingStatsForSpec(HeroSpecs.ascendUnlockSpec),
        equipped: StarterGear.forSpec(HeroSpecs.ascendUnlockSpec),
        level: seedLevel,
        race: preservedRoster.isEmpty
            ? HeroRace.human
            : preservedRoster.first.race,
      ),
    ];
  }
  final maxActive = base.metaDepth.partySlot5Unlocked ? 5 : 4;
  var preservedActive = [
    for (final id in base.activeHeroIds)
      if (preservedRoster.any((h) => h.id == id)) id,
  ];
  if (preservedActive.isEmpty) {
    preservedActive = [for (final h in preservedRoster.take(maxActive)) h.id];
  }
  preservedActive = PartyRoleSlots.migrateActiveHeroIds(
    raw: preservedActive,
    roster: preservedRoster,
    maxSlots: maxActive,
  );

  final hmCap = Keystone.maxForState(
    base.copyWith(ascensionLevel: nextLevel, heroRoster: preservedRoster),
  );

  var withMeta = base.copyWith(
    heroRoster: preservedRoster,
    activeHeroIds: preservedActive,
    essence: preservedEssence,
    ascensionLevel: nextLevel,
    bossVictories: 0,
    rogueUnlocked: true,
    missions: GameLogic.createMissionBoardFor(
      base.copyWith(
        ascensionLevel: nextLevel,
        heroRoster: preservedRoster,
        activeHeroIds: preservedActive,
      ),
    ),
    metaDepth: nextMeta,
    soulboundItem: base.soulboundItem == null
        ? null
        : GameLogic.scaleSoulboundForAl(base.soulboundItem!, nextLevel),
    seenTips: [
      for (final t in base.seenTips)
        if (t != 'post_ascend') t,
    ],
    hardmodeLevel: base.hardmodeLevel.clamp(0, hmCap),
    wipeStreakKey: '',
    wipeStreakCount: 0,
    wipeAdviceLine: '',
    wipeScanLine: '',
    pushResumeFloor: 0,
    lastUpdated: now ?? DateTime.now(),
  );

  return _finishPrestigeState(
    ApexForge.rebakeOwnedForAscend(withMeta, nextLevel),
    now: now,
  );
}

/// AL20 optional Reborn: same bag wipe, AL and Blessing unchanged.
GameState _rebornAtCapGameState(GameState state, {DateTime? now}) {
  if (!GameLogic.canRebornAtCap(state)) {
    return state;
  }

  final clock = (now ?? DateTime.now()).toUtc();
  final essence =
      state.essence +
      Paragon.scaleEssence(state, GameLogic.rebornEssenceReward());
  var base = _applyPrestigeRunWipe(GameLogic.leaveDungeon(state));
  var nextMeta = base.metaDepth.copyWith(
    lifetimeAscends: base.metaDepth.lifetimeAscends + 1,
    freshPrestige: true,
    dailyQuestDate: MetaSystems.dailyDateKey(clock),
    questWeekKey: GameLogic.isoWeekKey(clock),
    noWipeAscendReady: true,
  );

  var withMeta = base.copyWith(
    essence: essence,
    bossVictories: 0,
    missions: GameLogic.createMissionBoardFor(base),
    metaDepth: nextMeta,
    seenTips: [
      for (final t in base.seenTips)
        if (t != 'post_ascend') t,
    ],
    wipeStreakKey: '',
    wipeStreakCount: 0,
    wipeAdviceLine: '',
    wipeScanLine: '',
    pushResumeFloor: 0,
    lastUpdated: now ?? DateTime.now(),
  );
  withMeta = BlessingConstellation.grantPoints(withMeta, 1);
  withMeta = Paragon.grantReborn(withMeta);
  return _finishPrestigeState(
    ApexForge.rebakeOwnedForAscend(withMeta, withMeta.ascensionLevel),
    now: now,
  );
}

GameState _finishPrestigeState(GameState withMeta, {DateTime? now}) {
  withMeta = GameLogic.ensureRogueHero(withMeta);
  withMeta = GameLogic.syncSpecUnlocks(withMeta);
  withMeta = withMeta.copyWith(
    heroes: withMeta.heroes
        .map(
          (hero) => hero.copyWith(currentHp: withMeta.effectiveHeroMaxHp(hero)),
        )
        .toList(),
  );
  withMeta = GameLogic.ensureWeeklyContract(withMeta, now: now);
  withMeta = MetaSystems.evaluateAchievements(withMeta);
  withMeta = GameLogic.syncMetaPayoffs(withMeta);
  final recommend = GameLogic.recommendedDungeonId(withMeta);
  if (recommend != withMeta.dungeonId) {
    withMeta = withMeta.copyWith(dungeonId: recommend);
  }
  return withMeta;
}

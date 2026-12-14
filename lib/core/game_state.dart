import 'dart:math';

import '../models/combat_ratings.dart';
import '../models/dungeon_mode.dart';
import '../models/dungeon_room.dart';
import '../models/dungeon_zoom.dart';
import '../models/enemy.dart';
import '../models/gear_loadout.dart';
import '../models/hero.dart';
import '../models/hero_spec.dart';
import '../models/loot.dart';
import '../models/market_listing.dart';
import '../models/meta_depth.dart';
import '../models/mission.dart';
import '../models/pet.dart';
import '../models/combat_numbers_density.dart';
import '../models/vfx_quality.dart';
import 'ad_boost.dart';
import 'home_layout.dart';
import 'blessing_constellation.dart';
import 'paragon.dart';
import 'gauntlet_pact.dart';
import 'keystone.dart';
import 'party_name_filter.dart';
import 'party_role_slots.dart';
import 'relics.dart';
import 'season_pass_premium.dart';
import 'run_bag.dart';
import 'tutorial_progress.dart';

/// New-game music and effects. A save that already stored a volume, or
/// never had the keys, keeps [kLegacySfxVolume] / [kLegacyMusicVolume].
const double kNewInstallSfxVolume = 0.70;
const double kNewInstallMusicVolume = 0.40;
const double kLegacySfxVolume = 0.45;
const double kLegacyMusicVolume = 0.22;

/// UI text scale clamps (SETTINGS slider + MediaQuery compose).
const double kUiTextScaleMin = 0.80;
const double kUiTextScaleMax = 1.45;

String _readPartyName(dynamic raw) {
  if (raw is! String || raw.trim().isEmpty) {
    return PartyNameFilter.defaultName;
  }
  return PartyNameFilter.sanitize(raw) ?? PartyNameFilter.defaultName;
}

int _jsonInt(dynamic value, [int fallback = 0]) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse('$value') ?? fallback;
}

Map<String, int> _jsonStringIntMap(dynamic raw) {
  final out = <String, int>{};
  if (raw is! Map) return out;
  for (final e in raw.entries) {
    out['${e.key}'] = _jsonInt(e.value);
  }
  return out;
}

class GameState {
  GameState({
    required this.heroRoster,
    required this.activeHeroIds,
    this.partyName = 'The Party',
    required this.enemies,
    required int gold,
    this.lifetimeGoldEarned = 0,
    required this.essence,
    required this.bossVictories,
    required this.lastUpdated,
    required this.offlineSecondsRecovered,
    required int attackBonus,
    required int defenseBonus,
    required int vitalityBonus,
    int moveSpeedBonus = 0,
    int attackSpeedBonus = 0,
    int critBonus = 0,
    int masteryBonus = 0,
    required List<LootDrop> recentLoot,
    required this.unlockedRelics,
    required this.currentRoom,
    required this.dungeonFloor,
    this.ascensionLevel = 0,
    Map<EquipmentSlot, EquipmentItem> equipped =
        const <EquipmentSlot, EquipmentItem>{},
    this.missions = const <Mission>[],
    List<EquipmentItem> gearStash = const <EquipmentItem>[],
    List<MarketListing> marketListings = const <MarketListing>[],
    this.marketListingsRefreshMs = 0,
    this.dungeonMode = DungeonMode.push,
    int highestFloorCleared = 0,
    int lastFloorClearSec = 0,
    this.highestDungeonCleared = -1,
    this.activePet,
    this.ownedPets = const <Pet>[],
    this.sanctuaryGoldLevel = 0,
    this.sanctuaryPowerLevel = 0,
    this.sanctuaryVitalityLevel = 0,
    this.sanctuaryDefenseLevel = 0,
    this.metaDepth = MetaDepthState.empty,
    this.inDungeon = false,
    this.inGauntlet = false,
    this.inRift = false,
    this.inGreaterRift = false,
    this.dungeonId = 'sandy',
    this.soulboundFragments = 0,
    this.soulboundItem,
    this.craftMaterials = const <String, int>{},
    this.craftPity = const <String, int>{},
    this.apexVault = const <EquipmentItem>[],
    this.godHandLevel = 0,
    this.layoutSeed = 0,
    this.roomHappeningClaim = '',
    this.gauntletPact = '',
    this.soundMuted = false,
    this.sfxVolume = kNewInstallSfxVolume,
    this.ambienceVolume = 0.20,
    this.musicVolume = kNewInstallMusicVolume,
    this.vfxQuality = VfxQuality.full,
    this.vfxPinned = false,
    this.combatPace = 1,
    this.autoEquipUpgrades = true,
    this.autoCaveOnLeave = true,
    this.autoSellMaxPower = 48,
    this.autoSellMaxRarity = 1,
    this.autoDisassembleMaxIlvl = 48,
    this.autoDisassembleMaxRarity = 2,
    this.rogueUnlocked = false,
    this.seenTips = const <String>[],
    List<GearLoadout> loadouts = const <GearLoadout>[],
    this.achievements = const <String>[],
    this.codexEnemies = const <String>[],
    this.codexItems = const <String>[],
    this.challengeBossRush = false,
    this.challengeTiny = false,
    this.inWorldBoss = false,
    this.worldBossPractice = false,
    this.apexTrialActive = false,
    this.challengeNoFlask = false,
    this.hardmodeLevel = 0,
    this.keystoneRunActive = false,
    this.keystoneRunLevel = 0,
    this.keystoneTimerMs = 0,
    this.keystoneParMs = 0,
    this.keystoneRunAffixes = const <String>[],
    this.keystoneOutcome = '',
    this.riftTier = 0,
    this.riftTimerMs = 0,
    this.riftParMs = 0,
    this.riftKillTarget = 0,
    this.riftKills = 0,
    this.riftProgress01 = 0,
    this.riftGuardianActive = false,
    this.riftOutcome = '',
    this.riftBestDrop = '',
    this.riftBestDropScore = 0,
    this.grTier = 0,
    this.grTimerMs = 0,
    this.grParMs = 0,
    this.grKillTarget = 0,
    this.grKills = 0,
    this.grProgress01 = 0,
    this.grGuardianActive = false,
    this.grOutcome = '',
    this.colorblindMode = false,
    this.homeLayout = HomeLayout.home,
    this.homePanelFull = true,
    this.hideHealFloaters = false,
    this.compactCombatNumbers = false,
    this.combatNumbersDensity = CombatNumbersDensity.fewer,
    this.alwaysShowEnemyHp = false,
    this.uiTextScale = 1.0,
    this.dungeonZoom = DungeonZoom.normal,
    this.dungeonViewCols,
    this.hapticsEnabled = true,
    this.screenShake = true,
    this.keepScreenAwake = true,
    this.lastDailyDate,
    this.dailyClaimed = false,
    this.seenChangelogVersion = '',
    this.wipeStreakKey = '',
    this.wipeStreakCount = 0,
    this.wipeReviveUsed = false,
    this.pushResumeFloor = 0,
    this.farmTryMult = 0,
    this.wipeAdviceLine = '',
    this.wipeScanLine = '',
    this.sessionTelemetryOptIn = false,
    this.sessionTelemetryLog = const <String>[],
    this.tutorialProgress = TutorialProgress.newGame,
  }) : run = RunBag(
         gold: gold,
         attackBonus: attackBonus,
         defenseBonus: defenseBonus,
         vitalityBonus: vitalityBonus,
         moveSpeedBonus: moveSpeedBonus,
         attackSpeedBonus: attackSpeedBonus,
         critBonus: critBonus,
         masteryBonus: masteryBonus,
         recentLoot: recentLoot,
         equipped: equipped,
         gearStash: gearStash,
         marketListings: marketListings,
         loadouts: loadouts,
         highestFloorCleared: highestFloorCleared,
         lastFloorClearSec: lastFloorClearSec,
       );

  /// All unlocked heroes (bench + active).
  final List<PartyHero> heroRoster;

  /// Ordered ids of the active party (subset of [heroRoster]).
  final List<String> activeHeroIds;

  /// Player-chosen party name. Survives Ascend. Old saves default to The Party.
  final String partyName;

  /// Active party from [activeHeroIds] (full PARTY list — never Tiny-trimmed).
  List<PartyHero> get heroes {
    final filled = activeHeroIds.where((id) => id.isNotEmpty);
    if (filled.isEmpty) return heroRoster;
    final byId = <String, PartyHero>{for (final h in heroRoster) h.id: h};
    return [
      for (final id in activeHeroIds)
        if (id.isNotEmpty && byId[id] != null) byId[id]!,
    ];
  }

  /// Party that actually fights. Tiny challenge caps at 3 **in combat only**.
  List<PartyHero> get combatHeroes {
    final active = heroes;
    if (challengeTiny && inDungeon && active.length > 3) {
      return active.take(3).toList(growable: false);
    }
    return active;
  }

  final List<EnemyUnit> enemies;

  /// This run's gold, forge, bag, and floor. JSON stays flat.
  final RunBag run;

  int get gold => run.gold;

  /// Total gold awarded across all runs. Survives Ascend; hard reset clears it.
  final int lifetimeGoldEarned;

  final int essence;
  final int bossVictories;
  final DateTime lastUpdated;
  final int offlineSecondsRecovered;
  int get attackBonus => run.attackBonus;
  int get defenseBonus => run.defenseBonus;
  int get vitalityBonus => run.vitalityBonus;

  /// Forge move-speed points (≈% before soft-cap). Reset on Ascend.
  int get moveSpeedBonus => run.moveSpeedBonus;

  /// Forge attack-speed points (≈% before soft-cap). Reset on Ascend.
  int get attackSpeedBonus => run.attackSpeedBonus;

  /// Forge crit-chance points (≈% before soft-cap). Reset on Ascend.
  int get critBonus => run.critBonus;

  /// Forge mastery rating. Reset on Ascend.
  int get masteryBonus => run.masteryBonus;

  List<LootDrop> get recentLoot => run.recentLoot;
  final List<String> unlockedRelics;
  final DungeonRoom currentRoom;
  final List<DungeonRoom> dungeonFloor;

  /// Persistent meta-progress. Survives Ascend; hard reset clears it.
  final int ascensionLevel;

  /// Legacy single-hero equip map (pre per-hero gear). Kept for save migration only.
  /// Prefer [PartyHero.equipped] and [GearLoadout] presets. Cleared after migrate.
  Map<EquipmentSlot, EquipmentItem> get equipped => run.equipped;

  /// Up to 3 active quests (Daily / Bounty / Side). Daily refreshes UTC;
  /// claimed Daily stays until next day; Bounty advances rung; Side rolls anew.
  final List<Mission> missions;

  /// Inventory / Combinator stash. Reset on Ascend (Apex pieces move to the vault).
  List<EquipmentItem> get gearStash => run.gearStash;

  /// Traveling gear listings on POWER → MARKET. Reset on Ascend.
  List<MarketListing> get marketListings => run.marketListings;

  /// UTC ms when [marketListings] last rolled (6h free refresh).
  final int marketListingsRefreshMs;

  /// Farm loops the floor; Push advances after clear.
  final DungeonMode dungeonMode;

  /// Highest floor whose wave was cleared this run (0 = none yet).
  int get highestFloorCleared => run.highestFloorCleared;

  /// Last cleared floor duration in seconds (forge tip). 0 = none yet.
  int get lastFloorClearSec => run.lastFloorClearSec;

  /// Highest dungeon catalog index cleared (meta — survives Ascend). -1 = none.
  final int highestDungeonCleared;

  /// Active combat pet (meta — survives Ascend).
  final Pet? activePet;

  /// Owned pets (meta — survives Ascend).
  final List<Pet> ownedPets;

  /// Sanctuary meta upgrades (survive Ascend).
  final int sanctuaryGoldLevel;
  final int sanctuaryPowerLevel;
  final int sanctuaryVitalityLevel;
  final int sanctuaryDefenseLevel;

  /// Meta-depth prestige progress (survives Ascend).
  final MetaDepthState metaDepth;

  /// Hub vs dungeon: combat loop only runs while in dungeon.
  final bool inDungeon;

  /// Infinity Gauntlet run (party-max-level endless climb). Cleared when leaving hub.
  final bool inGauntlet;

  /// Timed farm Rift run (party-max-level kill quota). Cleared when leaving hub.
  final bool inRift;

  /// Timed Greater Rift run (party-max-level prestige ladder). Cleared when leaving hub.
  final bool inGreaterRift;

  /// Named dungeon id (e.g. sandy).
  final String dungeonId;

  /// Legacy heirloom fragments. No longer granted; kept so old saves load.
  final int soulboundFragments;

  /// Legacy heirloom piece from retired soulbind. Still applies party meta.
  final EquipmentItem? soulboundItem;

  /// Apex crafting Materials Bag (survives Ascend). Never mixed with gear stash.
  final Map<String, int> craftMaterials;

  /// Soft/hard pity dry-streak counters per mat family (survives Ascend).
  final Map<String, int> craftPity;

  /// Unequipped Apex pieces (survives Ascend).
  final List<EquipmentItem> apexVault;

  /// God Hand upgrade level (survives Ascend).
  final int godHandLevel;

  /// Salt for procedural floor layout / encounter rolls (changes each visit).
  final int layoutSeed;

  /// Chest, trap, or altar already taken this visit. Empty if none.
  /// Resets on Ascend. Old saves load as empty.
  final String roomHappeningClaim;

  /// This Gauntlet climb: might, ward, or greed. Empty outside a chosen climb.
  final String gauntletPact;

  /// Settings — survive Ascend.
  final bool soundMuted;

  /// SFX master gain 0..1 (default 0.45). Survives Ascend.
  final double sfxVolume;

  /// Hub/dungeon ambience gain 0..1 (default 0.20). Survives Ascend.
  final double ambienceVolume;

  /// Hub/dungeon background music gain 0..1 (default 0.22). Survives Ascend.
  final double musicVolume;

  /// Combat VFX detail (full / lite / minimal).
  final VfxQuality vfxQuality;

  /// Player chose a VFX setting. Auto-ease must not override it. Survives
  /// restart and Ascend. Missing on old saves, which still auto-ease.
  final bool vfxPinned;

  /// Live fight speed, 1 or 2. Wall-clock only — offline catch-up ignores it.
  final int combatPace;

  /// True when VFX is lite or minimal (spawn gates skip bursts/floaters).
  bool get reducedVfx => vfxQuality.reduced;

  /// Ground discs + buff aura rings (Full + Lite).
  bool get spawnPersistentVfx => vfxQuality.spawnPersistentFx;

  /// Wear budget upgrades during a fight and while the app is closed.
  /// Ranked GR stays manual. Kept across Ascend.
  final bool autoEquipUpgrades;

  /// Hub absence fights the last cave through the offline sim.
  /// Off: hub gold only. Kept across Ascend. Missing saves stay on.
  final bool autoCaveOnLeave;

  /// Auto-sell *drops on pickup* / bag cleanup when itemLevel ≤ this (0 = off).
  /// Legacy field name — treat as auto-sell max item level. Pays **gold**.
  final int autoSellMaxPower;

  /// Max [LootRarity.index] inclusive for auto-sell gold (0=common … 4=legendary).
  final int autoSellMaxRarity;

  /// Auto-disassemble junk to **essence** when itemLevel ≤ this (0 = off).
  final int autoDisassembleMaxIlvl;

  /// Max [LootRarity.index] inclusive for auto-disassemble.
  final int autoDisassembleMaxRarity;

  /// Fourth hero (Rogue) unlocked after first Ascend.
  final bool rogueUnlocked;

  /// Dismissed first-run tip ids (survives Ascend).
  final List<String> seenTips;

  /// Guided tutorial for this save slot. Survives Ascend. Missing on old saves.
  final TutorialProgress tutorialProgress;

  /// Up to 3 saved gear presets (LOADOUTS UI hidden; cleared on Ascend).
  List<GearLoadout> get loadouts => run.loadouts;

  /// Unlocked local achievement ids (survives Ascend / hard reset persists
  /// only via save — no server, purely cosmetic).
  final List<String> achievements;

  /// Discovered enemy display names for the Codex (survives Ascend).
  final List<String> codexEnemies;

  /// Discovered equipment display names for the Codex (survives Ascend).
  final List<String> codexItems;

  /// Challenge toggle: packs skew to elite/boss-heavy mixes. Chosen before
  /// entering a dungeon; survives Ascend as a standing preference.
  final bool challengeBossRush;
  final bool challengeTiny;

  /// Ashen Crown ticket run (save JSON: `inWorldBoss`).
  final bool inWorldBoss;

  /// Free practice run for Ashen Crown (save JSON: `worldBossPractice`).
  final bool worldBossPractice;
  final bool apexTrialActive;

  /// Challenge toggle: flasks are disabled entirely.
  final bool challengeNoFlask;

  /// Preferred keystone level (0 = normal dungeon). Locked into a run on enter.
  final int hardmodeLevel;

  /// True while inside a keystone dungeon run (not Gauntlet / Daily).
  final bool keystoneRunActive;

  /// Locked key level for the active run.
  final int keystoneRunLevel;

  /// Elapsed run timer (ms); live ticks + offline catch-up.
  final int keystoneTimerMs;

  /// Par time (ms) for a timed clear; idle-friendly.
  final int keystoneParMs;

  /// Affixes locked at run start.
  final List<String> keystoneRunAffixes;

  /// '' | `timed` | `depleted` after boss resolution this run.
  final String keystoneOutcome;

  /// Active farm Rift tier (0 when not in a rift).
  final int riftTier;

  /// Elapsed farm Rift timer (ms).
  final int riftTimerMs;

  /// Par time for the active farm Rift.
  final int riftParMs;

  /// Kill quota for the active farm Rift.
  final int riftKillTarget;

  /// Kills banked this farm Rift run.
  final int riftKills;

  /// Nephalem-style progress 0..1 toward the Rift Guardian (farm).
  final double riftProgress01;

  /// True after farm progress hits 100% and the Guardian is up.
  final bool riftGuardianActive;

  /// '' | `timed` | `depleted` after farm Rift resolution.
  final String riftOutcome;

  /// Best gear name banked during the open Farm Rift. Empty on old saves.
  final String riftBestDrop;

  /// Rarity and item level of [riftBestDrop]. 0 when the run has no piece.
  final int riftBestDropScore;

  /// Active Greater Rift tier (0 when not in a GR).
  final int grTier;

  /// Elapsed Greater Rift timer (ms).
  final int grTimerMs;

  /// Par time for the active Greater Rift.
  final int grParMs;

  /// Kill quota for the active Greater Rift.
  final int grKillTarget;

  /// Kills banked this Greater Rift run.
  final int grKills;

  /// Greater progress 0..1 toward the Rift Guardian.
  final double grProgress01;

  /// True after GR progress hits 100% and the Guardian is up.
  final bool grGuardianActive;

  /// '' | `timed` | `depleted` after Greater Rift resolution.
  final String grOutcome;

  /// True if either farm Rift or Greater Rift is active.
  bool get inAnyRiftMode => inRift || inGreaterRift;

  /// Accessibility: colorblind-friendly combat floater palette.
  final bool colorblindMode;

  /// Play shell. Classic keeps the hub. Home is the fight-first shell.
  final HomeLayout homeLayout;

  /// Home shell: the upgrade list is a strip instead of half the screen.
  final bool homePanelFull;

  /// Skip green heal floaters.
  final bool hideHealFloaters;

  /// Show combat numbers as K/M when large.
  final bool compactCombatNumbers;

  /// Gutter combat number density (all / fewer / off). Survives Ascend.
  final CombatNumbersDensity combatNumbersDensity;

  /// Draw enemy HP bars even at full health.
  final bool alwaysShowEnemyHp;

  /// Accessibility: UI text scale multiplier.
  final double uiTextScale;

  /// Dungeon camera framing (close / normal / wide).
  final DungeonZoom dungeonZoom;

  /// Pinch override, in tiles across the screen. Null uses [dungeonZoom].
  final double? dungeonViewCols;

  /// Tiles across the dungeon view. Pinch wins over the Close / Normal / Wide preset.
  double get viewCols =>
      DungeonZoom.clampCols(dungeonViewCols ?? dungeonZoom.targetCols);

  /// Phone vibration on combat / UI cues (independent of mute).
  final bool hapticsEnabled;

  /// Camera punch on crits and God Hand. Off skips the shake. Kept on Ascend.
  final bool screenShake;

  /// Keep the screen on while in a dungeon (Android).
  final bool keepScreenAwake;

  /// Last UTC calendar date (`yyyy-mm-dd`) the Daily Run was entered.
  final String? lastDailyDate;

  /// Whether today's Daily Run reward has already been claimed.
  final bool dailyClaimed;

  /// Highest changelog version the player has seen in Settings → What's New.
  final String seenChangelogVersion;

  /// Last floor that stacked live wipes (`dungeonId:floor` or `…:g` in Gauntlet).
  final String wipeStreakKey;

  /// Consecutive live wipes on [wipeStreakKey]. Resets on a floor clear.
  final int wipeStreakCount;

  /// One rewarded revive per cave run (Gauntlet or zone PUSH/FARM).
  final bool wipeReviveUsed;

  /// Uncleared PUSH floor to return to after one clear of the floor below.
  /// 0 means the party is not farming back from a wipe.
  final int pushResumeFloor;

  /// One-room FARM TRY multiplier (0 = use [MetaDepthState.farmIntensity]).
  final int farmTryMult;

  /// Dungeon wipe-panel line after stacked wipes; empty if the sim is unsure.
  final String wipeAdviceLine;

  /// Pack leftover and damage from the wipe that wrote [wipeAdviceLine].
  /// A fresh fight world after reopen has zeros, so the card reads this.
  final String wipeScanLine;

  /// Opt-in local session log (SETTINGS). Never uploaded by Idle Party.
  final bool sessionTelemetryOptIn;

  /// Rolling session events (`ISO|kind|detail`), capped in [SessionTelemetry].
  final List<String> sessionTelemetryLog;

  /// Global room counter derived from the authoritative room position.
  int get battleNumber => currentRoom.globalBattleNumber;

  bool hasRelic(String relicId) => unlockedRelics.contains(relicId);

  /// Whether [specId] is unlocked for the roster (meta list or already owned).
  bool isSpecUnlocked(HeroSpecId specId) =>
      metaDepth.unlockedSpecs.contains(specId.name) ||
      heroRoster.any((h) => h.specId == specId);

  /// Max active party size (4, or 5 when slot 5 is unlocked).
  int get maxActivePartySize => metaDepth.partySlot5Unlocked ? 5 : 4;

  /// Looks up a roster hero by stable [id].
  PartyHero? rosterHero(String id) {
    for (final h in heroRoster) {
      if (h.id == id) return h;
    }
    return null;
  }

  /// Relic tier from meta-depth; owned relics with no tier recorded count as 1.
  int relicTierOf(String relicId) {
    final tier = metaDepth.relicTierOf(relicId);
    if (tier > 0) return tier;
    return hasRelic(relicId) ? 1 : 0;
  }

  int relicAmount(RelicEffect effect) {
    var sum = 0;
    for (final def in RelicCatalog.all) {
      if (def.effect != effect) continue;
      final tier = relicTierOf(def.id);
      if (tier > 0) sum += def.perTier * tier;
    }
    return sum;
  }

  /// Loot-find percent from Finder's Knot.
  int get relicLootFindPercent => relicAmount(RelicEffect.lootFind);

  /// Flat incoming damage mitigate from Stone Stomach.
  int get relicMitigateFlat => relicAmount(RelicEffect.mitigate);

  double get relicBossDamageMul =>
      1 + relicAmount(RelicEffect.bossDamage) / 100;

  /// Fraction removed from hits while the hero is under 40% HP.
  double get relicLowHpDr => relicAmount(RelicEffect.lowHpDr) / 100;

  int get relicStairHealPercent => relicAmount(RelicEffect.stairHeal);

  int get relicTreasureGoldPercent => relicAmount(RelicEffect.treasureGold);

  int get relicOfflineGoldPercent => relicAmount(RelicEffect.offlineGold);

  int get relicBossEssence => relicAmount(RelicEffect.bossEssence);

  int get relicMovePercent => relicAmount(RelicEffect.moveSpeed);

  int get relicFlaskPercent => relicAmount(RelicEffect.flaskHeal);

  double get relicManaPerSec => relicAmount(RelicEffect.manaRegen).toDouble();

  /// Flat attack from Ascension Level (+1 ATK per AL).
  int get ascensionAttackBonus => ascensionLevel;

  /// Flat defense from Ascension Level (+4 DEF per AL).
  int get ascensionDefenseBonus => ascensionLevel * 4;

  /// Flat vitality from Ascension Level (+12 HP per AL).
  int get ascensionVitalityBonus => ascensionLevel * 12;

  /// Extra gold percent from Ascension Level (+10% per AL).
  int get ascensionGoldBonusPercent => ascensionLevel * 10;

  /// Raw stacked gold-find before the economy soft cap.
  int get totalGoldFindPercent =>
      ascensionGoldBonusPercent +
      sanctuaryGoldBonusPercent +
      ascendBlessingGoldPercent +
      gearGoldFindPercent +
      petGoldFindPercent +
      BlessingConstellation.goldFindPercent(this) +
      Paragon.goldFindPercent(this);

  /// Combat + hub gold grants — soft-cap stacked find so AL20 KEY runs stay
  /// rich without printing infinite wallet gold.
  int get effectiveGoldFindPercent =>
      softForgePercent(totalGoldFindPercent, softAt: 220).round();

  /// Sanctuary gold find (+5% per level soft-capped, +3% per prestige).
  int get sanctuaryGoldBonusPercent =>
      softForgePercent(sanctuaryGoldLevel * 5, softAt: 100).round() +
      metaDepth.sanctuaryGoldPrestige * 3;

  int get sanctuaryAttackBonus =>
      softForgePercent(sanctuaryPowerLevel, softAt: 40).round() +
      metaDepth.sanctuaryPowerPrestige;

  /// Aegis: +4 DEF per level (matches War Altar +1 ATK), +4 DEF per prestige.
  int get sanctuaryDefenseBonus =>
      softForgePercent(sanctuaryDefenseLevel * 4, softAt: 160).round() +
      metaDepth.sanctuaryDefensePrestige * 4;

  /// Life Well: +12 HP per level (matches War Altar +1 ATK), +12 HP per prestige.
  int get sanctuaryVitalityBonus =>
      softForgePercent(sanctuaryVitalityLevel * 12, softAt: 480).round() +
      metaDepth.sanctuaryVitalityPrestige * 12;

  int get sanctuaryXpBonusPercent =>
      softForgePercent(metaDepth.sanctuaryXpLevel * 4, softAt: 80).round() +
      metaDepth.sanctuaryXpPrestige * 2;

  int get petAttackBonus {
    final pet = activePet;
    if (pet == null) return 0;
    final fav =
        metaDepth.favoritePetSpecies.isNotEmpty &&
        pet.resolvedSpecies == metaDepth.favoritePetSpecies;
    return pet.totalAttackBonus + (fav ? 1 : 0);
  }

  bool get _favoritePetActive =>
      activePet != null &&
      metaDepth.favoritePetSpecies.isNotEmpty &&
      activePet!.resolvedSpecies == metaDepth.favoritePetSpecies;

  int _favoritePassiveBoost(int value) {
    if (!_favoritePetActive || value <= 0) return value;
    final bump = max(1, (value * 5 + 99) ~/ 100); // ceil 5%, min +1
    return value + bump;
  }

  /// Gold-find pets grant percent gold via [Pet.passiveValue].
  int get petGoldFindPercent {
    final pet = activePet;
    if (pet == null || pet.passive != PetPassive.goldFind) return 0;
    return _favoritePassiveBoost(pet.passiveValue(dungeonId: dungeonId));
  }

  /// Loot-find pets grant drop-rate help via [Pet.passiveValue].
  int get petLootFindPercent {
    final pet = activePet;
    if (pet == null || pet.passive != PetPassive.lootFind) {
      return relicLootFindPercent;
    }
    return _favoritePassiveBoost(pet.passiveValue(dungeonId: dungeonId)) +
        relicLootFindPercent;
  }

  /// Kill / chest item-find: pet + relic + STAR loot node + Lucky Bag.
  int get combatLootFindPercent =>
      petLootFindPercent +
      BlessingConstellation.lootFindPercent(this) +
      (AdBoost.lootActive(metaDepth) ? AdBoost.lootFindPercent : 0);

  /// XP-find pets grant percent XP via [Pet.passiveValue].
  int get petXpFindPercent {
    final pet = activePet;
    if (pet == null || pet.passive != PetPassive.xpFind) return 0;
    return _favoritePassiveBoost(pet.passiveValue(dungeonId: dungeonId));
  }

  /// Mitigate pets grant flat damage reduction via [Pet.passiveValue].
  int get petMitigateFlat {
    final pet = activePet;
    final relic = relicMitigateFlat;
    if (pet == null || pet.passive != PetPassive.mitigate) return relic;
    return _favoritePassiveBoost(pet.passiveValue(dungeonId: dungeonId)) +
        relic;
  }

  /// Heal-boost pets grant heal potency via [Pet.passiveValue].
  int get petHealBoost {
    final pet = activePet;
    if (pet == null || pet.passive != PetPassive.healBoost) return 0;
    return _favoritePassiveBoost(pet.passiveValue(dungeonId: dungeonId));
  }

  /// Soulbound primaries → flat ATK (same conversion as worn gear / Auto Equip).
  int get soulboundAttackBonus {
    final item = soulboundItem;
    if (item == null) return 0;
    return CombatRatings.itemAttackContribution(
      strength: item.strengthBonus,
      agility: item.agilityBonus,
      intellect: item.intellectBonus,
      spellPower: item.spellPowerBonus,
      flatAttack: item.attackBonus,
    );
  }

  int get soulboundDefenseBonus {
    final item = soulboundItem;
    if (item == null) return 0;
    return item.resolvedArmor;
  }

  int get soulboundVitalityBonus {
    final item = soulboundItem;
    if (item == null) return 0;
    return item.resolvedStamina * 10;
  }

  int get soulboundRefineAttackBonus => metaDepth.soulboundRefine;

  int get soulboundRefineDefenseBonus => metaDepth.soulboundRefine * 4;

  int get legacyAttackBonus => metaDepth.legacyPoints;

  /// Ascend Blessing pack — keep in sync with [GameLogic.ascendBlessingAtk].
  int get ascendBlessingAttackBonus => metaDepth.ascendBlessings * 5;

  /// Ascend Blessing pack — keep in sync with [GameLogic.ascendBlessingDef].
  int get ascendBlessingDefenseBonus => metaDepth.ascendBlessings * 20;

  /// Ascend Blessing pack — keep in sync with [GameLogic.ascendBlessingVit].
  int get ascendBlessingVitalityBonus => metaDepth.ascendBlessings * 60;

  /// Ascend Blessing pack — keep in sync with [GameLogic.ascendBlessingGoldPct].
  int get ascendBlessingGoldPercent => metaDepth.ascendBlessings * 8;

  int get torchOfflineGoldPercent => metaDepth.torchKeepLevel * 8;

  /// Heirloom AL bonus applied to ATK when soulbound weapon is set.
  int get heirloomAttackBonus {
    if (soulboundItem == null || metaDepth.soulboundIsArmor) return 0;
    return metaDepth.heirloomAlBonus;
  }

  /// Heirloom AL bonus applied to VIT when soulbound armor is set.
  int get heirloomVitalityBonus {
    if (soulboundItem == null || !metaDepth.soulboundIsArmor) return 0;
    return metaDepth.heirloomAlBonus * 12;
  }

  /// Collection score for Will ranks.
  int get collectionScore =>
      achievements.length * 2 +
      ownedPets.length +
      unlockedRelics.length * 3 +
      (codexEnemies.length + codexItems.length) ~/ 2 +
      metaDepth.zoneTrophies.length * 3 +
      metaDepth.titles.length;

  String get willRankTitle => WillRanks.titleForScore(collectionScore);

  /// Active ascend title, else the latest unlocked title.
  String get displayTitle {
    if (metaDepth.activeTitle.isNotEmpty) return metaDepth.activeTitle;
    if (metaDepth.titles.isNotEmpty) return metaDepth.titles.last;
    return '';
  }

  /// KEY dial cap once the active party is at max hero level (0 before).
  int get effectiveMaxHardmode => Keystone.maxForState(this);

  int get gearGoldFindPercent {
    var pct = heroes.fold<int>(0, (s, h) => s + h.gearGoldFindPercent);
    if (soulboundItem?.effectId == GearEffectId.goldFind) {
      pct += soulboundItem!.effectValue;
    }
    return pct;
  }

  /// Party-wide average-ish lifesteal for legacy UI; prefer per-hero.
  int get gearLifestealPercent {
    if (heroes.isEmpty) return 0;
    final total = heroes.fold<int>(0, (s, h) => s + h.gearLifestealPercent);
    return (total / heroes.length).round();
  }

  bool get gearHasPierce =>
      heroes.any((h) => h.gearHasPierce) ||
      soulboundItem?.effectId == GearEffectId.pierce;

  ProjectilePattern get weaponPattern =>
      heroes.isEmpty ? ProjectilePattern.single : heroes.first.weaponPattern;

  /// Forge ATK on the sheet. Raw [attackBonus] still prices the track.
  /// Knee is 80 points (40 buys). Keep in sync with `GameLogic.forgeAttackSoftAt`.
  int get forgeAttackSheet => softForgePercent(attackBonus, softAt: 80).round();

  /// Forge DEF on the sheet. Knee is 320 (40 buys).
  /// Keep in sync with `GameLogic.forgeDefenseSoftAt`.
  int get forgeDefenseSheet =>
      softForgePercent(defenseBonus, softAt: 320).round();

  /// Forge STA on the sheet. Knee is 960 (40 buys).
  /// Keep in sync with `GameLogic.forgeVitalitySoftAt`.
  int get forgeVitalitySheet =>
      softForgePercent(vitalityBonus, softAt: 960).round();

  /// Forge mastery rating on the sheet. Knee is 160 (40 buys).
  /// Keep in sync with `GameLogic.forgeMasterySoftAt`.
  int get forgeMasterySheet =>
      softForgePercent(masteryBonus, softAt: 160).round();

  /// Forge / relics / AL / sanctuary / pet / soulbound — not personal gear.
  int get metaAttackBonus =>
      forgeAttackSheet +
      ascensionAttackBonus +
      sanctuaryAttackBonus +
      petAttackBonus +
      soulboundAttackBonus +
      soulboundRefineAttackBonus +
      legacyAttackBonus +
      heirloomAttackBonus +
      ascendBlessingAttackBonus;

  int get metaDefenseBonus =>
      forgeDefenseSheet +
      ascensionDefenseBonus +
      sanctuaryDefenseBonus +
      soulboundDefenseBonus +
      soulboundRefineDefenseBonus +
      ascendBlessingDefenseBonus;

  int get metaVitalityBonus =>
      forgeVitalitySheet +
      ascensionVitalityBonus +
      sanctuaryVitalityBonus +
      soulboundVitalityBonus +
      heirloomVitalityBonus +
      ascendBlessingVitalityBonus;

  int get totalAttackBonus =>
      metaAttackBonus + heroes.fold<int>(0, (s, h) => s + h.gearAttackBonus);

  int get totalAttack => heroes
      .where((hero) => hero.isAlive)
      .fold<int>(0, (sum, hero) => sum + effectiveHeroAttack(hero));

  int get aliveHeroes => heroes.where((hero) => hero.isAlive).length;

  List<EnemyUnit> get aliveEnemies =>
      enemies.where((enemy) => !enemy.isDefeated).toList();

  bool get isPartyDefeated => aliveHeroes == 0;

  bool get hasLivingCaster => heroes.any(
    (hero) => hero.isAlive && hero.spec.roleTag == SpecRoleTag.caster,
  );

  bool get hasLivingHealer =>
      heroes.any((hero) => hero.isAlive && hero.spec.isHealer);

  /// Max floor the party may enter (cleared + frontier).
  int get maxReachableFloor => max(1, highestFloorCleared + 1);

  /// Caster aura: +15% of caster spell power (min +2) while a caster lives.
  int casterAuraBonusFor(PartyHero hero) {
    if (!hasLivingCaster) {
      return 0;
    }
    PartyHero? caster;
    for (final h in heroes) {
      if (h.isAlive && h.spec.roleTag == SpecRoleTag.caster) {
        caster = h;
        break;
      }
    }
    if (caster == null) return 0;
    final mageSp = caster.grownPrimaries.intel + caster.gearSpellPowerBonus;
    return max(2, (mageSp * 12) ~/ 100);
  }

  /// Tank guard DEF — only true tanks (not Arms/Fury/Ret DPS).
  /// Scales with level so plate stays ahead of leather DPS on the ARMOR sheet.
  int tankGuardBonusFor(PartyHero hero) {
    if (!hero.spec.isTank || !hero.isAlive) return 0;
    return 1 + hero.level;
  }

  /// Healer mend amount per tick (scales lightly with healer level).
  int get healerMendAmount {
    for (final hero in heroes) {
      if (hero.isAlive && hero.spec.isHealer) {
        return 2 + (hero.level ~/ 2);
      }
    }
    return 0;
  }

  CombatRatings ratingsFor(PartyHero hero) {
    // Craft Trial: non-Apex gear contributes 0 (bag untouched).
    final apexOnly = apexTrialActive;
    int fold(int Function(EquipmentItem i) read) {
      var s = 0;
      for (final i in hero.equipped.values) {
        if (apexOnly && !i.isApex) continue;
        s += read(i);
      }
      return s;
    }

    final sheet = CombatRatings.fromHeroSheet(
      hero: hero,
      gearStrength: apexOnly
          ? fold((i) => i.strengthBonus)
          : hero.gearStrengthBonus,
      gearAgility: apexOnly
          ? fold((i) => i.agilityBonus)
          : hero.gearAgilityBonus,
      gearStamina: apexOnly
          ? fold((i) => i.staminaBonus)
          : hero.gearStaminaBonus,
      gearIntellect: apexOnly
          ? fold((i) => i.intellectBonus)
          : hero.gearIntellectBonus,
      gearSpirit: apexOnly ? fold((i) => i.spiritBonus) : hero.gearSpiritBonus,
      gearSpellPower: apexOnly
          ? fold((i) => i.spellPowerBonus)
          : hero.gearSpellPowerBonus,
      gearMasteryRating:
          (apexOnly ? fold((i) => i.masteryBonus) : hero.gearMasteryBonus) +
          forgeMasterySheet,
      gearArmor: apexOnly ? fold((i) => i.resolvedArmor) : hero.gearArmorBonus,
      gearCrit: apexOnly ? fold((i) => i.critChanceBonus) : hero.gearCritChance,
      gearFlatAttack: apexOnly
          ? fold((i) => i.attackBonus)
          : hero.gearAttackBonus,
      metaAttack: metaAttackBonus,
      metaDefense: metaDefenseBonus + BlessingConstellation.defAdd(this),
      metaVitality: metaVitalityBonus + BlessingConstellation.staAdd(this),
      guardBonus: tankGuardBonusFor(hero),
      auraBonus: casterAuraBonusFor(hero),
    );
    var atkPct = AdBoost.atkActive(metaDepth) ? AdBoost.attackPercent : 0;
    if (metaDepth.paidSeasonPass) {
      atkPct += SeasonPassPremium.attackPercent;
    }
    atkPct += ((BlessingConstellation.atkMul(this) - 1.0) * 100).round();
    return sheet.withAttackPercent(atkPct);
  }

  int effectiveHeroAttack(PartyHero hero) {
    final base = ratingsFor(hero).effectiveAttack;
    if (!inGauntlet) return base;
    final scaled =
        base * GauntletPacts.attackMul(GauntletPacts.parse(gauntletPact));
    return scaled.round();
  }

  int effectiveHeroDefense(PartyHero hero) {
    final base = ratingsFor(hero).defense;
    if (!inGauntlet) return base;
    final scaled =
        base * GauntletPacts.defenseMul(GauntletPacts.parse(gauntletPact));
    final rounded = scaled.round();
    return rounded < 1 ? 1 : rounded;
  }

  int effectiveHeroMaxHp(PartyHero hero) => ratingsFor(hero).maxHp;

  int effectiveHeroCrit(PartyHero hero) {
    final forge = softForgePercent(critBonus, softAt: 25).round();
    return (ratingsFor(hero).critChance +
            forge +
            BlessingConstellation.critAdd(this).round())
        .clamp(0, 75);
  }

  int effectiveHeroSpirit(PartyHero hero) => ratingsFor(hero).spirit;

  int effectiveHeroStrength(PartyHero hero) => ratingsFor(hero).strength;

  /// Soft-caps forge % so infinite buys stay useful but don't explode combat.
  static double softForgePercent(int points, {double softAt = 40}) {
    if (points <= 0) return 0;
    final p = points.toDouble();
    if (p <= softAt) return p;
    return softAt + (p - softAt) * 0.35;
  }

  /// Sheet-% gained by buying [gain] forge points from [points] (after soft knee).
  static double softForgeNextGain(int points, int gain, {double softAt = 40}) {
    if (gain <= 0) return 0;
    return softForgePercent(points + gain, softAt: softAt) -
        softForgePercent(points, softAt: softAt);
  }

  double effectiveHeroAttackSpeed(PartyHero hero) {
    final base = switch (hero.gearAffinity) {
      HeroRole.mage => 1.82,
      HeroRole.rogue => 1.55,
      HeroRole.healer => 1.43,
      HeroRole.warrior => 1.35,
    };
    final pct = hero.gearAttackSpeedBonus + softForgePercent(attackSpeedBonus);
    return base * (1 + pct / 100);
  }

  double effectiveHeroMoveSpeed(PartyHero hero) {
    final base = switch (hero.gearAffinity) {
      HeroRole.rogue => 3.25,
      HeroRole.healer => 3.2,
      HeroRole.warrior => 3.1,
      HeroRole.mage => 3.0,
    };
    final pct = hero.gearMoveSpeedBonus + softForgePercent(moveSpeedBonus);
    final forged = base * (1 + (pct + relicMovePercent) / 100);
    if (!AdBoost.moveActive(metaDepth)) return forged;
    return forged * (1 + AdBoost.movePercent / 100);
  }

  /// God Hand AOE radius in tiles (before style).
  double get godHandRadius => 1.8 + (godHandLevel * 0.15);

  /// God Hand base damage before AL/ATK/relic/style.
  int get godHandBaseDamage => 8 + godHandLevel * 3;

  /// Smash damage after AL / party ATK / relic / style — same as SpatialCombat.
  int godHandSmashDamage({int? baseDamage}) {
    var damage =
        (baseDamage ?? godHandBaseDamage) + ascensionLevel + (totalAttack ~/ 8);
    switch (metaDepth.godHandStyle) {
      case 1:
        return (damage * 1.22).round();
      case 2:
        return (damage * 0.88).round();
      default:
        return damage;
    }
  }

  /// Blast radius after BAL / FOCUS / WIDE — same as SpatialCombat.
  double get godHandSmashRadius {
    switch (metaDepth.godHandStyle) {
      case 1:
        return godHandRadius * 0.82;
      case 2:
        return godHandRadius * 1.22;
      default:
        return godHandRadius;
    }
  }

  /// Cooldown after damage + CD levels — same as SpatialCombat.
  double get godHandCooldownSeconds => max(
    0.45,
    1.1 -
        godHandLevel * 0.05 -
        metaDepth.godHandCdLevel * 0.06 -
        relicAmount(RelicEffect.godHandCd) / 100,
  );

  GameState copyWith({
    List<PartyHero>? heroes,
    List<PartyHero>? heroRoster,
    List<String>? activeHeroIds,
    String? partyName,
    List<EnemyUnit>? enemies,
    int? gold,
    int? lifetimeGoldEarned,
    int? essence,
    int? bossVictories,
    DateTime? lastUpdated,
    int? offlineSecondsRecovered,
    int? attackBonus,
    int? defenseBonus,
    int? vitalityBonus,
    int? moveSpeedBonus,
    int? attackSpeedBonus,
    int? critBonus,
    int? masteryBonus,
    List<LootDrop>? recentLoot,
    List<String>? unlockedRelics,
    DungeonRoom? currentRoom,
    List<DungeonRoom>? dungeonFloor,
    int? ascensionLevel,
    Map<EquipmentSlot, EquipmentItem>? equipped,
    List<Mission>? missions,
    List<EquipmentItem>? gearStash,
    List<MarketListing>? marketListings,
    int? marketListingsRefreshMs,
    DungeonMode? dungeonMode,
    int? highestFloorCleared,
    int? lastFloorClearSec,
    int? highestDungeonCleared,
    Pet? activePet,
    List<Pet>? ownedPets,
    int? sanctuaryGoldLevel,
    int? sanctuaryPowerLevel,
    int? sanctuaryVitalityLevel,
    int? sanctuaryDefenseLevel,
    MetaDepthState? metaDepth,
    bool? inDungeon,
    bool? inGauntlet,
    bool? inRift,
    bool? inGreaterRift,
    String? dungeonId,
    int? soulboundFragments,
    EquipmentItem? soulboundItem,
    Map<String, int>? craftMaterials,
    Map<String, int>? craftPity,
    List<EquipmentItem>? apexVault,
    int? godHandLevel,
    int? layoutSeed,
    String? roomHappeningClaim,
    String? gauntletPact,
    bool? soundMuted,
    double? sfxVolume,
    double? ambienceVolume,
    double? musicVolume,
    VfxQuality? vfxQuality,
    bool? vfxPinned,
    int? combatPace,
    bool? reducedVfx,
    bool? autoEquipUpgrades,
    bool? autoCaveOnLeave,
    int? autoSellMaxPower,
    int? autoSellMaxRarity,
    int? autoDisassembleMaxIlvl,
    int? autoDisassembleMaxRarity,
    bool? rogueUnlocked,
    List<String>? seenTips,
    List<GearLoadout>? loadouts,
    List<String>? achievements,
    List<String>? codexEnemies,
    List<String>? codexItems,
    bool? challengeBossRush,
    bool? challengeTiny,
    bool? inWorldBoss,
    bool? worldBossPractice,
    bool? apexTrialActive,
    bool? challengeNoFlask,
    int? hardmodeLevel,
    bool? keystoneRunActive,
    int? keystoneRunLevel,
    int? keystoneTimerMs,
    int? keystoneParMs,
    List<String>? keystoneRunAffixes,
    String? keystoneOutcome,
    int? riftTier,
    int? riftTimerMs,
    int? riftParMs,
    int? riftKillTarget,
    int? riftKills,
    double? riftProgress01,
    bool? riftGuardianActive,
    String? riftOutcome,
    String? riftBestDrop,
    int? riftBestDropScore,
    int? grTier,
    int? grTimerMs,
    int? grParMs,
    int? grKillTarget,
    int? grKills,
    double? grProgress01,
    bool? grGuardianActive,
    String? grOutcome,
    bool? colorblindMode,
    HomeLayout? homeLayout,
    bool? homePanelFull,
    bool? hideHealFloaters,
    bool? compactCombatNumbers,
    CombatNumbersDensity? combatNumbersDensity,
    bool? alwaysShowEnemyHp,
    double? uiTextScale,
    DungeonZoom? dungeonZoom,
    double? dungeonViewCols,
    bool clearDungeonViewCols = false,
    bool? hapticsEnabled,
    bool? screenShake,
    bool? keepScreenAwake,
    String? lastDailyDate,
    bool? dailyClaimed,
    String? seenChangelogVersion,
    String? wipeStreakKey,
    int? wipeStreakCount,
    bool? wipeReviveUsed,
    int? pushResumeFloor,
    int? farmTryMult,
    String? wipeAdviceLine,
    String? wipeScanLine,
    bool? sessionTelemetryOptIn,
    List<String>? sessionTelemetryLog,
    TutorialProgress? tutorialProgress,
    bool clearEquipped = false,
    bool clearActivePet = false,
    bool clearSoulboundItem = false,
  }) {
    var nextRoster = heroRoster ?? this.heroRoster;
    var nextActive = activeHeroIds ?? this.activeHeroIds;
    if (heroes != null) {
      assert(
        heroRoster != null ||
            activeHeroIds != null ||
            _sameParty(this.activeHeroIds, heroes),
        'copyWith(heroes:) updates hero data for the party that is already '
        'active. Use withActiveParty() to change who is in the party.',
      );
      nextRoster = _mergeHeroesIntoRoster(nextRoster, heroes);
    }
    return GameState(
      heroRoster: nextRoster,
      activeHeroIds: nextActive,
      partyName: partyName ?? this.partyName,
      enemies: enemies ?? this.enemies,
      gold: gold ?? this.gold,
      lifetimeGoldEarned: lifetimeGoldEarned ?? this.lifetimeGoldEarned,
      essence: essence ?? this.essence,
      bossVictories: bossVictories ?? this.bossVictories,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      offlineSecondsRecovered:
          offlineSecondsRecovered ?? this.offlineSecondsRecovered,
      attackBonus: attackBonus ?? this.attackBonus,
      defenseBonus: defenseBonus ?? this.defenseBonus,
      vitalityBonus: vitalityBonus ?? this.vitalityBonus,
      moveSpeedBonus: moveSpeedBonus ?? this.moveSpeedBonus,
      attackSpeedBonus: attackSpeedBonus ?? this.attackSpeedBonus,
      critBonus: critBonus ?? this.critBonus,
      masteryBonus: masteryBonus ?? this.masteryBonus,
      recentLoot: recentLoot ?? this.recentLoot,
      unlockedRelics: unlockedRelics ?? this.unlockedRelics,
      currentRoom: currentRoom ?? this.currentRoom,
      dungeonFloor: dungeonFloor ?? this.dungeonFloor,
      ascensionLevel: ascensionLevel ?? this.ascensionLevel,
      equipped: clearEquipped
          ? const <EquipmentSlot, EquipmentItem>{}
          : (equipped ?? this.equipped),
      missions: missions ?? this.missions,
      gearStash: gearStash ?? this.gearStash,
      marketListings: marketListings ?? this.marketListings,
      marketListingsRefreshMs:
          marketListingsRefreshMs ?? this.marketListingsRefreshMs,
      dungeonMode: dungeonMode ?? this.dungeonMode,
      highestFloorCleared: highestFloorCleared ?? this.highestFloorCleared,
      lastFloorClearSec: lastFloorClearSec ?? this.lastFloorClearSec,
      highestDungeonCleared:
          highestDungeonCleared ?? this.highestDungeonCleared,
      activePet: clearActivePet ? null : (activePet ?? this.activePet),
      ownedPets: ownedPets ?? this.ownedPets,
      sanctuaryGoldLevel: sanctuaryGoldLevel ?? this.sanctuaryGoldLevel,
      sanctuaryPowerLevel: sanctuaryPowerLevel ?? this.sanctuaryPowerLevel,
      sanctuaryVitalityLevel:
          sanctuaryVitalityLevel ?? this.sanctuaryVitalityLevel,
      sanctuaryDefenseLevel:
          sanctuaryDefenseLevel ?? this.sanctuaryDefenseLevel,
      metaDepth: metaDepth ?? this.metaDepth,
      inDungeon: inDungeon ?? this.inDungeon,
      inGauntlet: inGauntlet ?? this.inGauntlet,
      inRift: inRift ?? this.inRift,
      inGreaterRift: inGreaterRift ?? this.inGreaterRift,
      dungeonId: dungeonId ?? this.dungeonId,
      soulboundFragments: soulboundFragments ?? this.soulboundFragments,
      soulboundItem: clearSoulboundItem
          ? null
          : (soulboundItem ?? this.soulboundItem),
      craftMaterials: craftMaterials ?? this.craftMaterials,
      craftPity: craftPity ?? this.craftPity,
      apexVault: apexVault ?? this.apexVault,
      godHandLevel: godHandLevel ?? this.godHandLevel,
      layoutSeed: layoutSeed ?? this.layoutSeed,
      roomHappeningClaim: roomHappeningClaim ?? this.roomHappeningClaim,
      gauntletPact: gauntletPact ?? this.gauntletPact,
      soundMuted: soundMuted ?? this.soundMuted,
      sfxVolume: sfxVolume ?? this.sfxVolume,
      ambienceVolume: ambienceVolume ?? this.ambienceVolume,
      musicVolume: musicVolume ?? this.musicVolume,
      vfxQuality:
          vfxQuality ??
          (reducedVfx == null
              ? this.vfxQuality
              : (reducedVfx ? VfxQuality.lite : VfxQuality.full)),
      vfxPinned: vfxPinned ?? this.vfxPinned,
      combatPace: (combatPace ?? this.combatPace).clamp(
        1,
        SeasonPassPremium.maxCombatPace(metaDepth ?? this.metaDepth),
      ),
      autoEquipUpgrades: autoEquipUpgrades ?? this.autoEquipUpgrades,
      autoCaveOnLeave: autoCaveOnLeave ?? this.autoCaveOnLeave,
      autoSellMaxPower: autoSellMaxPower ?? this.autoSellMaxPower,
      autoSellMaxRarity: autoSellMaxRarity ?? this.autoSellMaxRarity,
      autoDisassembleMaxIlvl:
          autoDisassembleMaxIlvl ?? this.autoDisassembleMaxIlvl,
      autoDisassembleMaxRarity:
          autoDisassembleMaxRarity ?? this.autoDisassembleMaxRarity,
      rogueUnlocked: rogueUnlocked ?? this.rogueUnlocked,
      seenTips: seenTips ?? this.seenTips,
      loadouts: loadouts ?? this.loadouts,
      achievements: achievements ?? this.achievements,
      codexEnemies: codexEnemies ?? this.codexEnemies,
      codexItems: codexItems ?? this.codexItems,
      challengeBossRush: challengeBossRush ?? this.challengeBossRush,
      challengeTiny: challengeTiny ?? this.challengeTiny,
      inWorldBoss: inWorldBoss ?? this.inWorldBoss,
      worldBossPractice: worldBossPractice ?? this.worldBossPractice,
      apexTrialActive: apexTrialActive ?? this.apexTrialActive,
      challengeNoFlask: challengeNoFlask ?? this.challengeNoFlask,
      hardmodeLevel: hardmodeLevel ?? this.hardmodeLevel,
      keystoneRunActive: keystoneRunActive ?? this.keystoneRunActive,
      keystoneRunLevel: keystoneRunLevel ?? this.keystoneRunLevel,
      keystoneTimerMs: keystoneTimerMs ?? this.keystoneTimerMs,
      keystoneParMs: keystoneParMs ?? this.keystoneParMs,
      keystoneRunAffixes: keystoneRunAffixes ?? this.keystoneRunAffixes,
      keystoneOutcome: keystoneOutcome ?? this.keystoneOutcome,
      riftTier: riftTier ?? this.riftTier,
      riftTimerMs: riftTimerMs ?? this.riftTimerMs,
      riftParMs: riftParMs ?? this.riftParMs,
      riftKillTarget: riftKillTarget ?? this.riftKillTarget,
      riftKills: riftKills ?? this.riftKills,
      riftProgress01: riftProgress01 ?? this.riftProgress01,
      riftGuardianActive: riftGuardianActive ?? this.riftGuardianActive,
      riftOutcome: riftOutcome ?? this.riftOutcome,
      riftBestDrop: riftBestDrop ?? this.riftBestDrop,
      riftBestDropScore: riftBestDropScore ?? this.riftBestDropScore,
      grTier: grTier ?? this.grTier,
      grTimerMs: grTimerMs ?? this.grTimerMs,
      grParMs: grParMs ?? this.grParMs,
      grKillTarget: grKillTarget ?? this.grKillTarget,
      grKills: grKills ?? this.grKills,
      grProgress01: grProgress01 ?? this.grProgress01,
      grGuardianActive: grGuardianActive ?? this.grGuardianActive,
      grOutcome: grOutcome ?? this.grOutcome,
      colorblindMode: colorblindMode ?? this.colorblindMode,
      homeLayout: homeLayout ?? this.homeLayout,
      homePanelFull: homePanelFull ?? this.homePanelFull,
      hideHealFloaters: hideHealFloaters ?? this.hideHealFloaters,
      compactCombatNumbers: compactCombatNumbers ?? this.compactCombatNumbers,
      combatNumbersDensity:
          combatNumbersDensity ?? this.combatNumbersDensity,
      alwaysShowEnemyHp: alwaysShowEnemyHp ?? this.alwaysShowEnemyHp,
      uiTextScale: uiTextScale ?? this.uiTextScale,
      dungeonZoom: dungeonZoom ?? this.dungeonZoom,
      dungeonViewCols: clearDungeonViewCols
          ? null
          : (dungeonViewCols ?? this.dungeonViewCols),
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      screenShake: screenShake ?? this.screenShake,
      keepScreenAwake: keepScreenAwake ?? this.keepScreenAwake,
      lastDailyDate: lastDailyDate ?? this.lastDailyDate,
      dailyClaimed: dailyClaimed ?? this.dailyClaimed,
      seenChangelogVersion: seenChangelogVersion ?? this.seenChangelogVersion,
      wipeStreakKey: wipeStreakKey ?? this.wipeStreakKey,
      wipeStreakCount: wipeStreakCount ?? this.wipeStreakCount,
      wipeReviveUsed: wipeReviveUsed ?? this.wipeReviveUsed,
      pushResumeFloor: pushResumeFloor ?? this.pushResumeFloor,
      farmTryMult: farmTryMult ?? this.farmTryMult,
      wipeAdviceLine: wipeAdviceLine ?? this.wipeAdviceLine,
      wipeScanLine: wipeScanLine ?? this.wipeScanLine,
      sessionTelemetryOptIn:
          sessionTelemetryOptIn ?? this.sessionTelemetryOptIn,
      sessionTelemetryLog: sessionTelemetryLog ?? this.sessionTelemetryLog,
      tutorialProgress: tutorialProgress ?? this.tutorialProgress,
    );
  }

  /// Swaps *who* fights: roster keeps everyone, [party] becomes the active five.
  ///
  /// Separate from `copyWith(heroes:)` on purpose — that one means "same party,
  /// new numbers" and used to reorder the party by accident when a caller
  /// passed a different list.
  GameState withActiveParty(List<PartyHero> party) => copyWith(
    heroRoster: _mergeHeroesIntoRoster(heroRoster, party),
    activeHeroIds: PartyRoleSlots.idsFromHeroesInRoleOrder(
      party,
      maxActivePartySize,
    ),
  );

  static bool _sameParty(List<String> activeIds, List<PartyHero> heroes) {
    final filled = [
      for (final id in activeIds)
        if (id.isNotEmpty) id,
    ];
    if (filled.length != heroes.length) return false;
    for (var i = 0; i < heroes.length; i++) {
      if (filled[i] != heroes[i].id) return false;
    }
    return true;
  }

  /// Merges [updates] into [roster] by hero id (order preserved; new ids append).
  static List<PartyHero> _mergeHeroesIntoRoster(
    List<PartyHero> roster,
    List<PartyHero> updates,
  ) {
    final byId = <String, PartyHero>{for (final h in roster) h.id: h};
    for (final h in updates) {
      byId[h.id] = h;
    }
    final seen = <String>{};
    final merged = <PartyHero>[];
    for (final h in roster) {
      merged.add(byId[h.id]!);
      seen.add(h.id);
    }
    for (final h in updates) {
      if (seen.add(h.id)) merged.add(h);
    }
    return merged;
  }

  /// Save format written by [toJson]. Readers branch on it in
  /// `GameLogic.saveVersionOf`; bump it when a field changes meaning.
  static const int saveVersion = 4;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'version': saveVersion,
    'heroRoster': heroRoster.map((hero) => hero.toJson()).toList(),
    'activeHeroIds': activeHeroIds,
    'partyName': partyName,
    'heroes': heroes.map((hero) => hero.toJson()).toList(),
    'enemies': enemies.map((enemy) => enemy.toJson()).toList(),
    'gold': gold,
    'lifetimeGoldEarned': lifetimeGoldEarned,
    'essence': essence,
    'battleNumber': battleNumber,
    'bossVictories': bossVictories,
    'lastUpdated': lastUpdated.toIso8601String(),
    'offlineSecondsRecovered': offlineSecondsRecovered,
    'attackBonus': attackBonus,
    'defenseBonus': defenseBonus,
    'vitalityBonus': vitalityBonus,
    'moveSpeedBonus': moveSpeedBonus,
    'attackSpeedBonus': attackSpeedBonus,
    'critBonus': critBonus,
    'masteryBonus': masteryBonus,
    'recentLoot': recentLoot.map((loot) => loot.toJson()).toList(),
    'unlockedRelics': unlockedRelics,
    'currentRoom': currentRoom.toJson(),
    'dungeonFloor': dungeonFloor.map((room) => room.toJson()).toList(),
    'ascensionLevel': ascensionLevel,
    'equipped': equipped.map(
      (slot, item) => MapEntry(slot.name, item.toJson()),
    ),
    'missions': missions.map((mission) => mission.toJson()).toList(),
    'gearStash': gearStash.map((item) => item.toJson()).toList(),
    'marketListings': marketListings.map((l) => l.toJson()).toList(),
    'marketListingsRefreshMs': marketListingsRefreshMs,
    'dungeonMode': dungeonMode.name,
    'highestFloorCleared': highestFloorCleared,
    'lastFloorClearSec': lastFloorClearSec,
    'highestDungeonCleared': highestDungeonCleared,
    if (activePet != null) 'activePet': activePet!.toJson(),
    'ownedPets': ownedPets.map((pet) => pet.toJson()).toList(),
    'sanctuaryGoldLevel': sanctuaryGoldLevel,
    'sanctuaryPowerLevel': sanctuaryPowerLevel,
    'sanctuaryVitalityLevel': sanctuaryVitalityLevel,
    'sanctuaryDefenseLevel': sanctuaryDefenseLevel,
    'metaDepth': metaDepth.toJson(),
    'inDungeon': inDungeon,
    'inGauntlet': inGauntlet,
    'inRift': inRift,
    'inGreaterRift': inGreaterRift,
    'dungeonId': dungeonId,
    'soulboundFragments': soulboundFragments,
    if (soulboundItem != null) 'soulboundItem': soulboundItem!.toJson(),
    'craftMaterials': craftMaterials,
    'craftPity': craftPity,
    'apexVault': apexVault.map((item) => item.toJson()).toList(),
    'godHandLevel': godHandLevel,
    'layoutSeed': layoutSeed,
    'roomHappeningClaim': roomHappeningClaim,
    'gauntletPact': gauntletPact,
    'soundMuted': soundMuted,
    'sfxVolume': sfxVolume,
    'ambienceVolume': ambienceVolume,
    'musicVolume': musicVolume,
    'vfxQuality': vfxQuality.name,
    'vfxPinned': vfxPinned,
    'combatPace': combatPace,
    'reducedVfx': reducedVfx,
    'autoEquipUpgrades': autoEquipUpgrades,
    'autoCaveOnLeave': autoCaveOnLeave,
    'autoSellMaxPower': autoSellMaxPower,
    'autoSellMaxRarity': autoSellMaxRarity,
    'autoDisassembleMaxIlvl': autoDisassembleMaxIlvl,
    'autoDisassembleMaxRarity': autoDisassembleMaxRarity,
    'rogueUnlocked': rogueUnlocked,
    'loadouts': loadouts.map((l) => l.toJson()).toList(),
    'achievements': achievements,
    'codexEnemies': codexEnemies,
    'codexItems': codexItems,
    'challengeBossRush': challengeBossRush,
    'challengeTiny': challengeTiny,
    'inWorldBoss': inWorldBoss,
    'worldBossPractice': worldBossPractice,
    'apexTrialActive': apexTrialActive,
    'challengeNoFlask': challengeNoFlask,
    'hardmodeLevel': hardmodeLevel,
    'keystoneRunActive': keystoneRunActive,
    'keystoneRunLevel': keystoneRunLevel,
    'keystoneTimerMs': keystoneTimerMs,
    'keystoneParMs': keystoneParMs,
    'keystoneRunAffixes': keystoneRunAffixes,
    'keystoneOutcome': keystoneOutcome,
    'riftTier': riftTier,
    'riftTimerMs': riftTimerMs,
    'riftParMs': riftParMs,
    'riftKillTarget': riftKillTarget,
    'riftKills': riftKills,
    'riftProgress01': riftProgress01,
    'riftGuardianActive': riftGuardianActive,
    'riftOutcome': riftOutcome,
    'riftBestDrop': riftBestDrop,
    'riftBestDropScore': riftBestDropScore,
    'grTier': grTier,
    'grTimerMs': grTimerMs,
    'grParMs': grParMs,
    'grKillTarget': grKillTarget,
    'grKills': grKills,
    'grProgress01': grProgress01,
    'grGuardianActive': grGuardianActive,
    'grOutcome': grOutcome,
    'colorblindMode': colorblindMode,
    'homeLayout': homeLayout.name,
    'homePanelFull': homePanelFull,
    'hideHealFloaters': hideHealFloaters,
    'compactCombatNumbers': compactCombatNumbers,
    'combatNumbersDensity': combatNumbersDensity.name,
    'alwaysShowEnemyHp': alwaysShowEnemyHp,
    'uiTextScale': uiTextScale,
    'dungeonZoom': dungeonZoom.name,
    if (dungeonViewCols != null) 'dungeonViewCols': dungeonViewCols,
    'hapticsEnabled': hapticsEnabled,
    'screenShake': screenShake,
    'keepScreenAwake': keepScreenAwake,
    if (lastDailyDate != null) 'lastDailyDate': lastDailyDate,
    'dailyClaimed': dailyClaimed,
    'seenChangelogVersion': seenChangelogVersion,
    'wipeStreakKey': wipeStreakKey,
    'wipeStreakCount': wipeStreakCount,
    'wipeReviveUsed': wipeReviveUsed,
    'pushResumeFloor': pushResumeFloor,
    'farmTryMult': farmTryMult,
    'wipeAdviceLine': wipeAdviceLine,
    'wipeScanLine': wipeScanLine,
    'sessionTelemetryOptIn': sessionTelemetryOptIn,
    'sessionTelemetryLog': sessionTelemetryLog,
    'tutorialProgress': tutorialProgress.toJson(),
    'seenTips': <String>[
      for (final tip in seenTips)
        if (!tip.startsWith(TutorialProgress.ledgerPrefix)) tip,
      tutorialProgress.toLedger(),
    ],
  };

  static bool jsonHasForgePurchases(Map<String, dynamic> json) {
    int n(Object? v) => _jsonInt(v);
    return n(json['attackBonus']) > 0 ||
        n(json['defenseBonus']) > 0 ||
        n(json['vitalityBonus']) > 0 ||
        n(json['moveSpeedBonus']) > 0 ||
        n(json['attackSpeedBonus']) > 0 ||
        n(json['critBonus']) > 0 ||
        n(json['masteryBonus']) > 0;
  }

  /// Missing [homePanelFull]: home + any forge buy → SPLIT under fight.
  /// A classic save had no split panel, so a missing flag stays full.
  static bool defaultHomePanelFullFromJson(Map<String, dynamic> json) {
    if (json['homeLayout'] == 'classic') return true;
    if (jsonHasForgePurchases(json)) return false;
    return true;
  }

  /// Parses a v2-v4 save. Legacy fields are migrated.
  factory GameState.fromJson(Map<String, dynamic> json) {
    final recentLootJson = json['recentLoot'] as List<dynamic>?;
    final unlockedRelicsJson = json['unlockedRelics'] as List<dynamic>?;
    final missionsJson = json['missions'] as List<dynamic>?;
    final stashJson = json['gearStash'] as List<dynamic>?;
    final marketJson = json['marketListings'] as List<dynamic>?;
    final petsJson = json['ownedPets'] as List<dynamic>?;
    final activePetJson = json['activePet'] as Map<String, dynamic>?;
    final modeRaw = json['dungeonMode'] as String?;
    final soulboundJson = json['soulboundItem'] as Map<String, dynamic>?;

    final ownedPetsRaw = petsJson == null
        ? <Pet>[]
        : petsJson.cast<Map<String, dynamic>>().map(Pet.fromJson).toList();
    final activePetRaw = activePetJson == null
        ? null
        : Pet.fromJson(activePetJson);
    // Keep active pet in roster (and drop orphan active if roster empty).
    final syncedOwnedPets = activePetRaw == null
        ? ownedPetsRaw
        : ownedPetsRaw.any((p) => p.id == activePetRaw.id)
        ? ownedPetsRaw
        : [...ownedPetsRaw, activePetRaw];
    final syncedActivePet = activePetRaw == null
        ? null
        : () {
            for (final p in syncedOwnedPets) {
              if (p.id == activePetRaw.id) return p;
            }
            return syncedOwnedPets.isEmpty ? null : syncedOwnedPets.first;
          }();

    final equipped = <EquipmentSlot, EquipmentItem>{};
    final equippedJson = json['equipped'] as Map<String, dynamic>?;
    if (equippedJson != null) {
      for (final entry in equippedJson.entries) {
        final slot = EquipmentSlotX.parse(entry.key);
        equipped[slot] = EquipmentItem.fromJson(
          entry.value as Map<String, dynamic>,
        );
      }
    } else {
      // v2: equippedWeapon / equippedArmor
      final weaponJson = json['equippedWeapon'] as Map<String, dynamic>?;
      final armorJson = json['equippedArmor'] as Map<String, dynamic>?;
      if (weaponJson != null) {
        equipped[EquipmentSlot.weapon] = EquipmentItem.fromJson(weaponJson);
      }
      if (armorJson != null) {
        equipped[EquipmentSlot.cloak] = EquipmentItem.fromJson(armorJson);
      }
    }

    var heroes =
        (json['heroes'] as List<dynamic>?)
            ?.cast<Map<String, dynamic>>()
            .map(PartyHero.fromJson)
            .toList() ??
        const <PartyHero>[];
    final rosterJson = json['heroRoster'] as List<dynamic>?;
    var heroRoster = rosterJson == null
        ? List<PartyHero>.from(heroes)
        : rosterJson
              .cast<Map<String, dynamic>>()
              .map(PartyHero.fromJson)
              .toList();
    // Migrate legacy party loadout onto first hero without per-hero gear.
    final anyHeroGear = heroRoster.any((h) => h.equipped.isNotEmpty);
    var legacyEquipped = equipped;
    if (!anyHeroGear && equipped.isNotEmpty && heroRoster.isNotEmpty) {
      heroRoster = [
        heroRoster.first.copyWith(
          equipped: Map<EquipmentSlot, EquipmentItem>.from(equipped),
        ),
        ...heroRoster.skip(1),
      ];
      legacyEquipped = const <EquipmentSlot, EquipmentItem>{};
    }

    final activeRaw = json['activeHeroIds'] as List<dynamic>?;
    var activeHeroIds =
        activeRaw?.map((e) => e.toString()).toList() ??
        [for (final h in heroRoster) h.id];
    // Old saves only had `heroes` — treat that list as both roster and active.
    if (rosterJson == null && heroes.isNotEmpty) {
      heroRoster = heroes;
      activeHeroIds = [for (final h in heroes) h.id];
    }

    final rogueUnlocked = (json['rogueUnlocked'] as bool?) ?? false;
    var metaDepth = MetaDepthState.fromJson(
      json['metaDepth'] as Map<String, dynamic>?,
    );
    if (metaDepth.unlockedSpecs.isEmpty) {
      final specs = <String>{
        for (final s in HeroSpecs.starterUnlocked) s.name,
        for (final h in heroRoster) h.specId.name,
        if (rogueUnlocked) HeroSpecId.combat.name,
      };
      metaDepth = metaDepth.copyWith(unlockedSpecs: specs.toList());
    }

    final maxPartySlots = metaDepth.partySlot5Unlocked ? 5 : 4;
    activeHeroIds = PartyRoleSlots.migrateActiveHeroIds(
      raw: activeHeroIds,
      roster: heroRoster,
      maxSlots: maxPartySlots,
    );

    final seenTipRaw =
        (json['seenTips'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];
    final tutorialProgress = TutorialProgress.decodeSave(
      field: json[TutorialProgress.tutorialProgressKey],
      seenTips: seenTipRaw,
      fieldPresent: json.containsKey(TutorialProgress.tutorialProgressKey),
    );
    final seenTips = <String>[
      for (final tip in seenTipRaw)
        if (!tip.startsWith(TutorialProgress.ledgerPrefix)) tip,
    ];

    return GameState(
      heroRoster: heroRoster,
      activeHeroIds: activeHeroIds,
      partyName: _readPartyName(json['partyName']),
      enemies: (json['enemies'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(EnemyUnit.fromJson)
          .toList(),
      gold: _jsonInt(json['gold']),
      lifetimeGoldEarned: _jsonInt(json['lifetimeGoldEarned']),
      essence: _jsonInt(json['essence']),
      bossVictories: _jsonInt(json['bossVictories']),
      lastUpdated: DateTime.parse(json['lastUpdated'] as String),
      offlineSecondsRecovered: _jsonInt(json['offlineSecondsRecovered']),
      attackBonus: _jsonInt(json['attackBonus']),
      defenseBonus: _jsonInt(json['defenseBonus']),
      vitalityBonus: _jsonInt(json['vitalityBonus']),
      moveSpeedBonus: _jsonInt(json['moveSpeedBonus']),
      attackSpeedBonus: _jsonInt(json['attackSpeedBonus']),
      critBonus: _jsonInt(json['critBonus']),
      masteryBonus: _jsonInt(json['masteryBonus']),
      recentLoot: recentLootJson == null
          ? <LootDrop>[]
          : recentLootJson
                .cast<Map<String, dynamic>>()
                .map(LootDrop.fromJson)
                .toList(),
      unlockedRelics: unlockedRelicsJson == null
          ? <String>[]
          : unlockedRelicsJson.cast<String>(),
      currentRoom: DungeonRoom.fromJson(
        json['currentRoom'] as Map<String, dynamic>,
      ),
      dungeonFloor: (json['dungeonFloor'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(DungeonRoom.fromJson)
          .toList(),
      ascensionLevel: _jsonInt(json['ascensionLevel']),
      equipped: legacyEquipped,
      missions: missionsJson == null
          ? <Mission>[]
          : missionsJson
                .cast<Map<String, dynamic>>()
                .map(Mission.fromJson)
                .toList(),
      gearStash: stashJson == null
          ? <EquipmentItem>[]
          : stashJson
                .cast<Map<String, dynamic>>()
                .map(EquipmentItem.fromJson)
                .toList(),
      marketListings: marketJson == null
          ? const <MarketListing>[]
          : marketJson
                .cast<Map<String, dynamic>>()
                .map(MarketListing.fromJson)
                .toList(),
      marketListingsRefreshMs: _jsonInt(json['marketListingsRefreshMs']),
      dungeonMode: modeRaw == null
          ? DungeonMode.push
          : DungeonMode.values.byName(modeRaw),
      highestFloorCleared: _jsonInt(json['highestFloorCleared']),
      lastFloorClearSec: _jsonInt(json['lastFloorClearSec']),
      highestDungeonCleared: _jsonInt(json['highestDungeonCleared'], -1),
      activePet: syncedActivePet,
      ownedPets: syncedOwnedPets,
      sanctuaryGoldLevel: _jsonInt(json['sanctuaryGoldLevel']),
      sanctuaryPowerLevel: _jsonInt(json['sanctuaryPowerLevel']),
      sanctuaryVitalityLevel: _jsonInt(json['sanctuaryVitalityLevel']),
      sanctuaryDefenseLevel: _jsonInt(json['sanctuaryDefenseLevel']),
      metaDepth: metaDepth,
      inDungeon: (json['inDungeon'] as bool?) ?? false,
      inGauntlet: (json['inGauntlet'] as bool?) ?? false,
      inRift: (json['inRift'] as bool?) ?? false,
      inGreaterRift: (json['inGreaterRift'] as bool?) ?? false,
      dungeonId: (json['dungeonId'] as String?) ?? 'sandy',
      soulboundFragments: _jsonInt(json['soulboundFragments']),
      soulboundItem: soulboundJson == null
          ? null
          : EquipmentItem.fromJson(soulboundJson),
      craftMaterials: _jsonStringIntMap(json['craftMaterials']),
      craftPity: _jsonStringIntMap(json['craftPity']),
      apexVault:
          (json['apexVault'] as List<dynamic>?)
              ?.cast<Map<String, dynamic>>()
              .map(EquipmentItem.fromJson)
              .toList() ??
          const <EquipmentItem>[],
      godHandLevel: _jsonInt(json['godHandLevel']),
      layoutSeed: _jsonInt(json['layoutSeed']),
      roomHappeningClaim: json['roomHappeningClaim'] as String? ?? '',
      gauntletPact: json['gauntletPact'] as String? ?? '',
      soundMuted: (json['soundMuted'] as bool?) ?? false,
      sfxVolume: ((json['sfxVolume'] as num?)?.toDouble() ?? kLegacySfxVolume)
          .clamp(0.0, 1.0),
      ambienceVolume: ((json['ambienceVolume'] as num?)?.toDouble() ?? 0.20)
          .clamp(0.0, 1.0),
      musicVolume:
          ((json['musicVolume'] as num?)?.toDouble() ?? kLegacyMusicVolume)
              .clamp(0.0, 1.0),
      vfxQuality: VfxQuality.fromJson(
        json['vfxQuality'],
        legacyReduced: json['reducedVfx'] as bool?,
      ),
      vfxPinned: (json['vfxPinned'] as bool?) ?? false,
      combatPace: _jsonInt(json['combatPace'], 1).clamp(
        1,
        SeasonPassPremium.maxCombatPace(metaDepth),
      ),
      autoEquipUpgrades: (json['autoEquipUpgrades'] as bool?) ?? true,
      autoCaveOnLeave: (json['autoCaveOnLeave'] as bool?) ?? true,
      autoSellMaxPower: _jsonInt(json['autoSellMaxPower'], 48),
      autoSellMaxRarity: _jsonInt(json['autoSellMaxRarity'], 1).clamp(0, 4),
      autoDisassembleMaxIlvl: _jsonInt(json['autoDisassembleMaxIlvl'], 48),
      autoDisassembleMaxRarity: _jsonInt(
        json['autoDisassembleMaxRarity'],
        2,
      ).clamp(0, 4),
      rogueUnlocked: rogueUnlocked,
      seenTips: seenTips,
      tutorialProgress: tutorialProgress,
      loadouts:
          (json['loadouts'] as List<dynamic>?)
              ?.map((e) => GearLoadout.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <GearLoadout>[],
      achievements:
          (json['achievements'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const <String>[],
      codexEnemies:
          (json['codexEnemies'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const <String>[],
      codexItems:
          (json['codexItems'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const <String>[],
      challengeBossRush: (json['challengeBossRush'] as bool?) ?? false,
      challengeTiny: (json['challengeTiny'] as bool?) ?? false,
      inWorldBoss: (json['inWorldBoss'] as bool?) ?? false,
      worldBossPractice: (json['worldBossPractice'] as bool?) ?? false,
      apexTrialActive: (json['apexTrialActive'] as bool?) ?? false,
      challengeNoFlask: (json['challengeNoFlask'] as bool?) ?? false,
      hardmodeLevel: ((json['hardmodeLevel'] as num?)?.toInt() ?? 0).clamp(
        0,
        Keystone.maxLevel,
      ),
      keystoneRunActive: (json['keystoneRunActive'] as bool?) ?? false,
      keystoneRunLevel: ((json['keystoneRunLevel'] as num?)?.toInt() ?? 0)
          .clamp(0, Keystone.maxLevel),
      keystoneTimerMs: max(0, (json['keystoneTimerMs'] as num?)?.toInt() ?? 0),
      keystoneParMs: max(0, (json['keystoneParMs'] as num?)?.toInt() ?? 0),
      keystoneRunAffixes:
          (json['keystoneRunAffixes'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const <String>[],
      keystoneOutcome: (json['keystoneOutcome'] as String?) ?? '',
      riftTier: max(0, (json['riftTier'] as num?)?.toInt() ?? 0),
      riftTimerMs: max(0, (json['riftTimerMs'] as num?)?.toInt() ?? 0),
      riftParMs: max(0, (json['riftParMs'] as num?)?.toInt() ?? 0),
      riftKillTarget: max(0, (json['riftKillTarget'] as num?)?.toInt() ?? 0),
      riftKills: max(0, (json['riftKills'] as num?)?.toInt() ?? 0),
      riftProgress01: ((json['riftProgress01'] as num?)?.toDouble() ?? 0).clamp(
        0.0,
        1.0,
      ),
      riftGuardianActive: (json['riftGuardianActive'] as bool?) ?? false,
      riftOutcome: (json['riftOutcome'] as String?) ?? '',
      riftBestDrop: (json['riftBestDrop'] as String?) ?? '',
      riftBestDropScore: (json['riftBestDropScore'] as num?)?.toInt() ?? 0,
      grTier: max(0, (json['grTier'] as num?)?.toInt() ?? 0),
      grTimerMs: max(0, (json['grTimerMs'] as num?)?.toInt() ?? 0),
      grParMs: max(0, (json['grParMs'] as num?)?.toInt() ?? 0),
      grKillTarget: max(0, (json['grKillTarget'] as num?)?.toInt() ?? 0),
      grKills: max(0, (json['grKills'] as num?)?.toInt() ?? 0),
      grProgress01: ((json['grProgress01'] as num?)?.toDouble() ?? 0).clamp(
        0.0,
        1.0,
      ),
      grGuardianActive: (json['grGuardianActive'] as bool?) ?? false,
      grOutcome: (json['grOutcome'] as String?) ?? '',
      colorblindMode: (json['colorblindMode'] as bool?) ?? false,
      homeLayout: HomeLayout.fromJson(json['homeLayout']),
      homePanelFull: (json['homePanelFull'] as bool?) ??
          GameState.defaultHomePanelFullFromJson(json),
      hideHealFloaters: (json['hideHealFloaters'] as bool?) ?? false,
      compactCombatNumbers: (json['compactCombatNumbers'] as bool?) ?? false,
      combatNumbersDensity: CombatNumbersDensity.fromJson(
        json['combatNumbersDensity'],
      ),
      alwaysShowEnemyHp: (json['alwaysShowEnemyHp'] as bool?) ?? false,
      uiTextScale: ((json['uiTextScale'] as num?)?.toDouble() ?? 1.0).clamp(
        kUiTextScaleMin,
        kUiTextScaleMax,
      ),
      dungeonZoom: DungeonZoom.fromJson(json['dungeonZoom']),
      dungeonViewCols: json['dungeonViewCols'] == null
          ? null
          : DungeonZoom.clampCols((json['dungeonViewCols'] as num).toDouble()),
      hapticsEnabled: (json['hapticsEnabled'] as bool?) ?? true,
      screenShake: (json['screenShake'] as bool?) ?? true,
      keepScreenAwake: (json['keepScreenAwake'] as bool?) ?? true,
      lastDailyDate: json['lastDailyDate'] as String?,
      dailyClaimed: (json['dailyClaimed'] as bool?) ?? false,
      seenChangelogVersion: (json['seenChangelogVersion'] as String?) ?? '',
      wipeStreakKey: (json['wipeStreakKey'] as String?) ?? '',
      wipeStreakCount: _jsonInt(json['wipeStreakCount']),
      wipeReviveUsed: (json['wipeReviveUsed'] as bool?) ?? false,
      pushResumeFloor: _jsonInt(json['pushResumeFloor']),
      farmTryMult: _jsonInt(json['farmTryMult']),
      wipeAdviceLine: (json['wipeAdviceLine'] as String?) ?? '',
      wipeScanLine: (json['wipeScanLine'] as String?) ?? '',
      sessionTelemetryOptIn: (json['sessionTelemetryOptIn'] as bool?) ?? false,
      sessionTelemetryLog:
          (json['sessionTelemetryLog'] as List<dynamic>?)?.cast<String>() ??
          const <String>[],
    );
  }
}

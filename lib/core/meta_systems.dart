import 'dart:math';

import '../models/apex_craft.dart';
import '../models/achievement_def.dart';
import '../models/dungeon_def.dart';
import '../models/enemy.dart';
import '../models/hero_spec.dart';
import '../models/loot.dart';
import '../models/pet.dart';
import '../models/roi2_persist.dart';
import 'day_clock.dart';
import 'game_state.dart';
import 'keystone.dart';

import 'changelog.dart';

export 'changelog.dart';

/// Free, offline meta systems: daily run seeding, local achievements,
/// codex discovery tracking, and the in-app changelog. No servers, no
/// monetization — everything here is a pure function over [GameState].
abstract final class MetaSystems {
  /// Current build's changelog version. Keep in sync with pubspec version.
  static const String currentVersion = ChangelogCatalog.currentVersion;

  /// Structured releases, newest first. Older highlights are condensed.
  static const List<ChangelogRelease> releases = ChangelogCatalog.releases;

  /// In-app PATCH NOTES: last three player-facing versions.
  static List<ChangelogRelease> get playerNotes => ChangelogCatalog.playerNotes;

  /// Flat bullets for backward compat — all releases, newest first.
  static List<String> get changelog => [for (final r in releases) ...r.bullets];

  /// True when the player has not acknowledged [currentVersion].
  static bool hasUnseenChangelog(GameState s) =>
      s.seenChangelogVersion != currentVersion;

  /// Releases newer than [GameState.seenChangelogVersion].
  /// Empty/unknown seen → current only; older major.minor → current + previous.
  static List<ChangelogRelease> unseenReleases(GameState s) {
    if (!hasUnseenChangelog(s) || releases.isEmpty) return const [];
    final current = releases.first;
    final seen = s.seenChangelogVersion;
    if (seen.isEmpty) return <ChangelogRelease>[current];
    if (_isOlderMajorMinor(seen, currentVersion)) {
      return releases.take(2).toList(growable: false);
    }
    return <ChangelogRelease>[current];
  }

  /// Compares `major.minor` (patch ignored). Non-semver [seen] counts as older.
  static bool _isOlderMajorMinor(String seen, String current) {
    final a = _versionMajorMinor(seen);
    final b = _versionMajorMinor(current);
    if (a == null || b == null) return true;
    if (a.$1 != b.$1) return a.$1 < b.$1;
    return a.$2 < b.$2;
  }

  static (int, int)? _versionMajorMinor(String version) {
    final cleaned = version.endsWith('.x')
        ? version.substring(0, version.length - 2)
        : version;
    final parts = cleaned.split('.');
    if (parts.length < 2) return null;
    final major = int.tryParse(parts[0]);
    final minor = int.tryParse(parts[1]);
    if (major == null || minor == null) return null;
    return (major, minor);
  }

  // —— Daily run ——————————————————————————————————————————————

  /// Stable `yyyy-mm-dd` key for the local calendar day of [instant].
  ///
  /// [roi] carries the time-zone guard and the one-day migration hold.
  static String dailyDateKey(DateTime instant, [Roi2Persist? roi]) {
    return DayClock.effective(roi ?? const Roi2Persist(), instant);
  }

  /// Deterministic seed for a given UTC date — same calendar date always
  /// yields the same seed. Derived from the date string's hash (stable,
  /// content-based) rather than raw integer math so it can't overflow
  /// differently across the VM vs. web (dart2js) number representations.
  static int dailySeed(DateTime instant, [Roi2Persist? roi]) {
    final key = dailyDateKey(instant, roi);
    return key.hashCode & 0x3fffffff;
  }

  /// Stable day-of-epoch counter for the local calendar day.
  static int _epochDay(DateTime instant, [Roi2Persist? roi]) {
    final parts = dailyDateKey(instant, roi).split('-');
    final day = DateTime.utc(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
    return day.millisecondsSinceEpoch ~/ 86400000;
  }

  /// Rotates through the dungeon catalog by day-of-epoch so every unlocked
  /// (or not) zone gets a turn as the free Daily Run.
  static String dailyDungeonId(DateTime utc) {
    final all = DungeonCatalog.all;
    if (all.isEmpty) return 'sandy';
    final index = _epochDay(utc) % all.length;
    return all[index].id;
  }

  /// Local calendar day immediately before [instant].
  static String yesterdayDateKey(DateTime instant, [Roi2Persist? roi]) {
    final parts = dailyDateKey(instant, roi).split('-');
    final day = DateTime.utc(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    ).subtract(const Duration(days: 1));
    final y = day.year.toString().padLeft(4, '0');
    final m = day.month.toString().padLeft(2, '0');
    final d = day.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Best PUSH floor from yesterday (or today's so-far peak / stale peak).
  /// Used so Daily Run tracks real crawl progress instead of always floor 1.
  static int dailyEchoBaseFloor(GameState state, DateTime utc) {
    final today = dailyDateKey(utc);
    final yday = yesterdayDateKey(utc);
    final md = state.metaDepth;
    if (md.prevPushPeakDate == yday && md.prevPushPeakFloor > 0) {
      return md.prevPushPeakFloor;
    }
    if (md.pushPeakDate == yday && md.pushPeakFloor > 0) {
      return md.pushPeakFloor;
    }
    if (md.pushPeakDate == today && md.pushPeakFloor > 0) {
      return md.pushPeakFloor;
    }
    if (md.prevPushPeakFloor > 0) return md.prevPushPeakFloor;
    if (md.pushPeakFloor > 0) return md.pushPeakFloor;
    if (state.highestFloorCleared > 0) return state.highestFloorCleared;
    // Cold start after Ascend / brand-new: aim near the AL boss rung.
    final boss = DungeonCatalog.bossFloor(state.ascensionLevel);
    return max(1, boss ~/ 2);
  }

  /// Daily Run floor: one step past yesterday's PUSH peak so it needs a push.
  static int dailyEchoFloor(GameState state, DateTime utc) {
    final base = dailyEchoBaseFloor(state, utc);
    final boss = DungeonCatalog.bossFloor(state.ascensionLevel);
    // Soft cap: boss + 2 keeps echoes inside a stretch fight, not endless.
    final cap = max(boss + 2, 6);
    return (base + 1).clamp(1, cap);
  }

  /// Whether today's Daily Run has already been claimed on [state].
  static bool isDailyClaimedToday(GameState state, {DateTime? now}) {
    final t = now ?? DateTime.now().toUtc();
    // A Daily claimed on a day ahead of the clock still counts as claimed.
    return state.dailyClaimed &&
        !DayClock.isLaterDay(state.lastDailyDate ?? '', dailyDateKey(t));
  }

  /// Parses [dailyDateKey] (`YYYY-MM-DD`) to a UTC calendar day, or null.
  static DateTime? parseDailyDateKey(String? key) {
    if (key == null || key.isEmpty) return null;
    final parts = key.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    if (m < 1 || m > 12 || d < 1 || d > 31) return null;
    return DateTime.utc(y, m, d);
  }

  /// True while inside a seeded Daily echo (one-floor trial).
  /// Identity is [lastDailyDate] + dungeon + layout seed — not wall-clock
  /// “today”, so midnight crossover mid-run still counts as Daily.
  /// When [now] is passed (tests), also require that calendar day.
  static bool isActiveDailyRun(GameState state, {DateTime? now}) {
    if (!state.inDungeon || state.inGauntlet) return false;
    final dayKey = state.lastDailyDate;
    if (dayKey == null || dayKey.isEmpty) return false;
    final day = parseDailyDateKey(dayKey);
    if (day == null) return false;
    if (now != null && dayKey != dailyDateKey(now.toUtc())) {
      return false;
    }
    if (state.dungeonId != dailyDungeonId(day)) return false;
    return state.layoutSeed == dailySeed(day);
  }

  // —— Collection score ——————————————————————————————————————

  /// Will-rank collection score (achievements, pets, relics, codex, trophies).
  static int collectionScore(GameState state) =>
      state.achievements.length * 2 +
      state.ownedPets.length +
      state.unlockedRelics.length * 3 +
      (state.codexEnemies.length + state.codexItems.length) ~/ 2 +
      state.metaDepth.zoneTrophies.length * 3 +
      state.metaDepth.titles.length;

  // —— Achievements ————————————————————————————————————————————

  static final Map<String, bool Function(GameState)> _conditions =
      <String, bool Function(GameState)>{
        'first_floor': (s) =>
            s.highestFloorCleared >= 1 || s.metaDepth.lifetimeFloorClears >= 1,
        'first_boss': (s) =>
            s.bossVictories >= 1 || s.metaDepth.lifetimeBossKills >= 1,
        'first_ascend': (s) =>
            s.ascensionLevel >= 1 || s.metaDepth.lifetimeAscends >= 1,
        'clear_goblin': (s) => s.highestDungeonCleared >= 1,
        'hatch_pet': (s) =>
            s.ownedPets.isNotEmpty || s.metaDepth.lifetimePetHatches >= 1,
        'daily_clear': (s) => s.dailyClaimed,
        'full_party': (s) => s.heroes.length >= 4,
        'party_five': (s) =>
            s.metaDepth.partySlot5Unlocked && s.heroes.length >= 5,
        'specs_10': (s) => s.metaDepth.unlockedSpecs.length >= 10,
        'specs_all': (s) =>
            s.metaDepth.unlockedSpecs.length >= HeroSpecId.values.length,
        'clear_sandy': (s) => s.highestDungeonCleared >= 0,
        'clear_king': (s) => s.highestDungeonCleared >= 2,
        'clear_underworld': (s) => s.highestDungeonCleared >= 3,
        'clear_dead': (s) => s.highestDungeonCleared >= 4,
        'clear_hell': (s) => s.highestDungeonCleared >= 5,
        'clear_crystal': (s) => s.highestDungeonCleared >= 6,
        'clear_tide': (s) => s.highestDungeonCleared >= 7,
        'clear_ember': (s) => s.highestDungeonCleared >= 8,
        'clear_grove': (s) => s.highestDungeonCleared >= 9,
        'clear_storm': (s) => s.highestDungeonCleared >= 10,
        'clear_rime': (s) => s.highestDungeonCleared >= 11,
        'clear_fen': (s) => s.highestDungeonCleared >= 12,
        'clear_brass': (s) => s.highestDungeonCleared >= 13,
        'clear_veil': (s) => s.highestDungeonCleared >= 14,
        'hm_1': (s) => s.metaDepth.highestHardmodeCleared >= 1,
        'hm_5': (s) => s.metaDepth.highestHardmodeCleared >= 5,
        'hm_10': (s) => s.metaDepth.highestHardmodeCleared >= 10,
        'gold_10k': (s) => s.lifetimeGoldEarned >= 10000,
        'gold_100k': (s) => s.lifetimeGoldEarned >= 100000,
        'gold_1m': (s) => s.lifetimeGoldEarned >= 1000000,
        'codex_10': (s) => s.codexEnemies.length + s.codexItems.length >= 10,
        'codex_25': (s) => s.codexEnemies.length + s.codexItems.length >= 25,
        'codex_50': (s) => s.codexEnemies.length + s.codexItems.length >= 50,
        'pets_3': (s) => s.ownedPets.length >= 3,
        'pet_merge': (s) => s.metaDepth.lifetimePetMerges >= 1,
        'pet_legendary': (s) =>
            s.ownedPets.any((p) => p.rarity == PetRarity.legendary),
        'favorite_pet': (s) => s.metaDepth.favoritePetSpecies.isNotEmpty,
        'ascend_streak_3': (s) => s.metaDepth.ascendStreak >= 3,
        'al_5': (s) => s.ascensionLevel >= 5,
        'al_10': (s) => s.ascensionLevel >= 10,
        'gauntlet_enter': (s) =>
            s.inGauntlet || s.metaDepth.lifetimeGauntletFloors > 0,
        'gauntlet_10': (s) => s.metaDepth.gauntletBestFloor >= 10,
        'casts_100': (s) => s.metaDepth.lifetimeAbilityCasts >= 100,
        'floors_50': (s) => s.metaDepth.lifetimeFloorClears >= 50,
        'relic_all': (s) => s.unlockedRelics.length >= 6,
        'sanctuary_12': (s) =>
            s.sanctuaryGoldLevel >= 12 ||
            s.sanctuaryPowerLevel >= 12 ||
            s.sanctuaryVitalityLevel >= 12 ||
            s.sanctuaryDefenseLevel >= 12 ||
            s.metaDepth.sanctuaryXpLevel >= 12,
        'god_hand_5': (s) => s.godHandLevel >= 5,
        'weekly_clear': (s) => s.metaDepth.dailyVaultClaimed,
        'gauntlet_25': (s) => s.metaDepth.gauntletBestFloor >= 25,
        'gauntlet_50': (s) => s.metaDepth.gauntletBestFloor >= 50,
        'gauntlet_100': (s) => s.metaDepth.gauntletBestFloor >= 100,
        'gauntlet_150': (s) => s.metaDepth.gauntletBestFloor >= 150,
        'gauntlet_200': (s) => s.metaDepth.gauntletBestFloor >= 200,
        'apex_first': (s) => _apexPieces(s).isNotEmpty,
        'apex_set_r1': (s) => _hasFullApexSetR1(s),
        'apex_r3': (s) => _apexPieces(s).any((i) => i.apexRank >= 3),
        'hidden_egg': (s) => s.metaDepth.lifetimePetHatches >= 10,
      };

  static List<EquipmentItem> _apexPieces(GameState s) {
    final out = <EquipmentItem>[];
    for (final h in s.heroRoster) {
      for (final i in h.equipped.values) {
        if (i.isApex) out.add(i);
      }
    }
    out.addAll(s.apexVault.where((i) => i.isApex));
    out.addAll(s.gearStash.where((i) => i.isApex));
    return out;
  }

  static bool _hasFullApexSetR1(GameState s) {
    final pieces = _apexPieces(s);
    for (final classId in HeroClassId.values) {
      for (final role in ApexCraft.validRolesFor(classId)) {
        var ok = true;
        for (final slot in ApexCraft.craftSlotsFor(classId, role)) {
          final id = ApexCraft.pieceId(
            classId: classId,
            role: role,
            slot: slot,
          );
          if (!pieces.any((p) => p.id == id && p.apexRank >= 1)) {
            ok = false;
            break;
          }
        }
        if (ok) return true;
      }
    }
    return false;
  }

  /// Pure: adds any newly-met achievement ids and grants their essence reward.
  /// Never removes an id, so it's safe to call repeatedly.
  static GameState evaluateAchievements(GameState state) {
    final before = state.achievements.toSet();
    List<String>? unlocked;
    var essenceGain = 0;
    for (final entry in _conditions.entries) {
      if (!before.contains(entry.key) && entry.value(state)) {
        unlocked ??= List<String>.from(state.achievements);
        unlocked.add(entry.key);
        essenceGain += AchievementCatalog.byId(entry.key)?.essenceReward ?? 0;
      }
    }
    if (unlocked == null) return state;
    return state.copyWith(
      achievements: unlocked,
      essence: state.essence + essenceGain,
    );
  }

  /// Ascension levels that grant a one-time milestone essence bonus.
  static const List<int> ascendMilestones = <int>[1, 3, 5, 10, 15, 20];

  static int ascendMilestoneEssence(int level) => 2 + level;

  /// Essence for newly crossed AL milestones when going from [fromLevel] → [toLevel].
  static int ascendMilestoneReward(int fromLevel, int toLevel) {
    var total = 0;
    for (final m in ascendMilestones) {
      if (fromLevel < m && toLevel >= m) {
        total += ascendMilestoneEssence(m);
      }
    }
    return total;
  }

  /// Extra essence on every 3rd no-wipe Ascend. Same number the grant uses.
  static int ascendStreakEssence(GameState state) {
    final streak = state.metaDepth.noWipeAscendReady
        ? state.metaDepth.ascendStreak + 1
        : 0;
    if (streak <= 0 || streak % 3 != 0) return 0;
    return 10 + streak * 2;
  }

  /// Extra essence on floor clear during a keystone run / personal extras.
  /// Farm loops must not mint this (would be unbounded AFK essence).
  static int challengeClearEssenceBonus(
    GameState state, {
    bool farmLoop = false,
  }) {
    if (farmLoop) return 0;
    var bonus = 0;
    if (state.challengeBossRush) bonus += 2;
    if (state.challengeNoFlask) bonus += 2;
    if (state.challengeTiny) bonus += 2;
    final key = state.keystoneRunActive ? state.keystoneRunLevel : 0;
    bonus += key.clamp(0, Keystone.campaignCap);
    return bonus;
  }

  // —— Codex —————————————————————————————————————————————————

  /// Registers every enemy currently on the floor as "discovered".
  static GameState registerEnemyEncounters(
    GameState state,
    List<EnemyUnit> enemies,
  ) {
    if (enemies.isEmpty) return state;
    Set<String>? known;
    for (final enemy in enemies) {
      if (!state.codexEnemies.contains(enemy.name)) {
        known ??= Set<String>.from(state.codexEnemies);
        known.add(enemy.name);
      }
    }
    if (known == null) return state;
    final list = known.toList()..sort();
    return state.copyWith(codexEnemies: list);
  }

  /// Registers every dropped equipment piece's display name as "discovered".
  static GameState registerItemDrops(GameState state, List<LootDrop> drops) {
    if (drops.isEmpty) return state;
    final names = <String>{};
    for (final drop in drops) {
      final item = drop.equipment;
      names.add(item != null ? item.name : drop.name);
    }
    return registerItemNames(state, names);
  }

  /// Adds item display names to the Codex (used by drops and inventory backfill).
  static GameState registerItemNames(GameState state, Iterable<String> names) {
    Set<String>? known;
    for (final key in names) {
      if (key.isEmpty) continue;
      if (!state.codexItems.contains(key)) {
        known ??= Set<String>.from(state.codexItems);
        known.add(key);
      }
    }
    if (known == null) return state;
    final list = known.toList()..sort();
    return state.copyWith(codexItems: list);
  }
}

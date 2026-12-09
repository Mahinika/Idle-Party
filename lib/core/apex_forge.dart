import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/apex_craft.dart';
import '../models/dungeon_mode.dart';
import '../models/hero.dart';
import '../models/hero_spec.dart';
import '../models/loot.dart';
import '../models/proficiency.dart';
import 'game_logic.dart';
import 'game_state.dart';
import 'gear_service.dart';
import 'keystone.dart';
import 'logic_notices.dart';
import 'meta_systems.dart';

/// Result of equipping all Apex from the vault.
class ApexAutoEquipResult {
  const ApexAutoEquipResult({
    required this.state,
    this.equipped = 0,
    this.skipped = 0,
  });

  final GameState state;
  final int equipped;
  final int skipped;
}

/// Apex weapons: the gear that survives Ascend.
///
/// Boss-only mats with pity (farm loops are diluted on purpose), crafting,
/// rank upgrades, and the vault that keeps an Apex through Ascend.
abstract final class ApexForge {
  static int craftMatCount(GameState state, String matId) =>
      state.craftMaterials[matId] ?? 0;

  static int _haveForCost(GameState state, String matId) {
    if (matId == ApexCraft.shardAnyId) {
      return ApexCraft.ownedShardCount(state.craftMaterials);
    }
    return craftMatCount(state, matId);
  }

  static bool canAffordCraftCosts(GameState state, Map<String, int> costs) {
    for (final e in costs.entries) {
      if (_haveForCost(state, e.key) < e.value) return false;
    }
    return true;
  }

  static GameState _spendCraftMats(GameState state, Map<String, int> costs) {
    var next = Map<String, int>.from(state.craftMaterials);
    for (final e in costs.entries) {
      if (e.key == ApexCraft.shardAnyId) {
        next = ApexCraft.spendZoneShards(next, e.value);
        continue;
      }
      final left = (next[e.key] ?? 0) - e.value;
      if (left <= 0) {
        next.remove(e.key);
      } else {
        next[e.key] = left;
      }
    }
    return state.copyWith(craftMaterials: next);
  }

  static GameState _addCraftMat(GameState state, String matId, [int qty = 1]) {
    final next = Map<String, int>.from(state.craftMaterials);
    next[matId] = (next[matId] ?? 0) + qty;
    return state.copyWith(craftMaterials: next);
  }

  /// Boss-only craft mat grants with soft/hard pity. Farm loops are diluted.
  static GameState grantBossCraftMats(
    GameState state, {
    required bool clearedBoss,
  }) {
    LogicNotices.startCraftMats();
    if (!clearedBoss) return state;

    final farm = state.dungeonMode == DungeonMode.farm;
    final weight = farm ? ApexCraft.farmPityWeight : 1.0;
    var pity = Map<String, int>.from(state.craftPity);
    var next = state;

    void bumpPity(String key, double amount) {
      final add = max(1, (amount * 10).round()); // store tenths for dilution
      pity[key] = (pity[key] ?? 0) + add;
    }

    int pityUnits(String key) => pity[key] ?? 0;

    bool rollFamily({
      required String pityKey,
      required double pBase,
      required String matId,
      required double weightMul,
    }) {
      final units = pityUnits(pityKey);
      // Convert tenths back to boss-equivalent streak.
      final streak = (units / 10).floor();
      final chance = ApexCraft.pityChance(streak, pBase: pBase) * weightMul;
      final hit = chance >= 1.0 || GameLogic.random.nextDouble() < chance;
      if (hit) {
        next = _addCraftMat(next, matId);
        LogicNotices.addCraftMat(matId);
        pity[pityKey] = 0;
        return true;
      }
      bumpPity(pityKey, weight);
      return false;
    }

    // Zone shard
    final shardId = ApexCraft.shardIdForDungeon(state.dungeonId);
    if (ApexCraft.materialsById.containsKey(shardId)) {
      rollFamily(
        pityKey: 'pity_$shardId',
        pBase: ApexCraft.shardPBase,
        matId: shardId,
        weightMul: 1.0,
      );
    } else {
      bumpPity('pity_$shardId', weight);
    }

    // Role core — bias toward party roles
    final roleWeights = <SpecRoleTag, int>{
      for (final r in SpecRoleTag.values) r: 1,
    };
    for (final h in state.heroes) {
      roleWeights[h.spec.roleTag] = (roleWeights[h.spec.roleTag] ?? 1) + 3;
    }
    var rolePick = SpecRoleTag.meleeDps;
    var total = roleWeights.values.fold<int>(0, (s, v) => s + v);
    var roll = GameLogic.random.nextInt(max(1, total));
    for (final e in roleWeights.entries) {
      roll -= e.value;
      if (roll < 0) {
        rolePick = e.key;
        break;
      }
    }
    final coreId = ApexCraft.coreIdForRole(rolePick);
    rollFamily(
      pityKey: 'pity_$coreId',
      pBase: ApexCraft.corePBase,
      matId: coreId,
      weightMul: 1.0,
    );

    // Class catalyst — bias toward party classes
    final classWeights = <HeroClassId, int>{
      for (final c in HeroClassId.values) c: 1,
    };
    for (final h in state.heroes) {
      classWeights[h.spec.classId] = (classWeights[h.spec.classId] ?? 1) + 4;
    }
    var classPick = HeroClassId.warrior;
    total = classWeights.values.fold<int>(0, (s, v) => s + v);
    roll = GameLogic.random.nextInt(max(1, total));
    for (final e in classWeights.entries) {
      roll -= e.value;
      if (roll < 0) {
        classPick = e.key;
        break;
      }
    }
    final catId = ApexCraft.catalystIdForClass(classPick);
    rollFamily(
      pityKey: 'pity_$catId',
      pBase: ApexCraft.catalystPBase,
      matId: catId,
      weightMul: farm ? 0.5 : 1.0,
    );

    // Apex slag — gauntlet / crystal only
    if (state.inGauntlet || state.dungeonId == 'crystal') {
      rollFamily(
        pityKey: 'pity_${ApexCraft.slagId}',
        pBase: ApexCraft.slagPBase,
        matId: ApexCraft.slagId,
        weightMul: state.inGauntlet ? 1.25 : 1.0,
      );
    }

    // Keystone / challenge slight pity acceleration (still boss-gated).
    final keyCombat = Keystone.combatLevel(state);
    if (keyCombat > 0 || state.challengeBossRush || state.challengeNoFlask) {
      for (final key in pity.keys.toList()) {
        if ((pity[key] ?? 0) > 0) {
          pity[key] = pity[key]! + (farm ? 1 : 2);
        }
      }
    }

    // Target-material meter (deterministic progress; RNG/pity still run above).
    next = _ensureDefaultCraftGoal(next);
    next = _tickTargetMeter(next, farm: farm);

    return next.copyWith(craftPity: pity, lastUpdated: DateTime.now());
  }

  /// Persist the party default goal so boss clears fill the meter before CRAFT opens.
  static GameState _ensureDefaultCraftGoal(GameState state) {
    if (craftGoalFromState(state) != null) return state;
    if (GameLogic.plainPlayerChrome(state) || state.heroes.isEmpty) {
      return state;
    }
    final h = state.heroes.first;
    final classId = h.spec.classId;
    final role = h.spec.roleTag;
    if (!ApexCraft.isValidPair(classId, role)) return state;
    final slot = nextSlotForPair(state, classId, role) ?? EquipmentSlot.weapon;
    return setApexCraftGoal(state, classId: classId, role: role, slot: slot);
  }

  /// Zone-shard recipe pool grants a real named shard (current dungeon when
  /// possible) — [ApexCraft.shardAnyId] is never stored in the bag.
  static String _grantIdForTarget(GameState state, String targetId) {
    if (targetId != ApexCraft.shardAnyId) return targetId;
    final dungeonShard = ApexCraft.shardIdForDungeon(state.dungeonId);
    if (ApexCraft.isZoneShardId(dungeonShard)) return dungeonShard;
    return ApexCraft.shardIdForDungeon('sandy');
  }

  static GameState _tickTargetMeter(GameState state, {required bool farm}) {
    final targetId = resolveTargetMatId(state);
    if (targetId == null || targetId.isEmpty) return state;
    final tick = farm
        ? ApexCraft.targetMeterFarmTick
        : ApexCraft.targetMeterPushTick;
    var progress = state.metaDepth.apexTargetProgress + tick;
    var next = state;
    if (progress >= ApexCraft.targetMeterRequired) {
      final grantId = _grantIdForTarget(next, targetId);
      next = _addCraftMat(next, grantId);
      LogicNotices.addCraftMat(grantId);
      progress = 0;
    }
    return next.copyWith(
      metaDepth: next.metaDepth.copyWith(apexTargetProgress: progress),
    );
  }

  /// Craft goal from meta, if valid.
  static ({HeroClassId classId, SpecRoleTag role, EquipmentSlot slot})?
  craftGoalFromState(GameState state) {
    final md = state.metaDepth;
    if (md.apexCraftClassId.isEmpty ||
        md.apexCraftRoleTag.isEmpty ||
        md.apexCraftSlot.isEmpty) {
      return null;
    }
    try {
      final classId = HeroClassId.values.byName(md.apexCraftClassId);
      final role = SpecRoleTag.values.byName(md.apexCraftRoleTag);
      final slot = EquipmentSlot.values.byName(md.apexCraftSlot);
      if (!ApexCraft.isValidPair(classId, role)) return null;
      if (!ApexCraft.craftSlotsFor(classId, role).contains(slot)) return null;
      return (classId: classId, role: role, slot: slot);
    } catch (e, st) {
      if (kDebugMode) debugPrint('ApexForge craft goal parse failed: $e\n$st');
      return null;
    }
  }

  static GameState setApexCraftGoal(
    GameState state, {
    required HeroClassId classId,
    required SpecRoleTag role,
    required EquipmentSlot slot,
  }) {
    if (!ApexCraft.isValidPair(classId, role)) return state;
    if (!ApexCraft.craftSlotsFor(classId, role).contains(slot)) return state;
    final md = state.metaDepth;
    // Retapping the hero or slot the sheet already shows must not wipe
    // the meter or a material the player pinned.
    if (md.apexCraftClassId == classId.name &&
        md.apexCraftRoleTag == role.name &&
        md.apexCraftSlot == slot.name) {
      return state;
    }
    return state.copyWith(
      metaDepth: md.copyWith(
        apexCraftClassId: classId.name,
        apexCraftRoleTag: role.name,
        apexCraftSlot: slot.name,
        apexTargetMatId: '',
        apexTargetProgress: 0,
      ),
      lastUpdated: DateTime.now(),
    );
  }

  static GameState setApexTargetMat(GameState state, String matId) {
    if (!ApexCraft.materialsById.containsKey(matId)) return state;
    if (state.metaDepth.apexTargetMatId == matId) return state;
    // Pinning the mat the meter is already filling keeps the bar.
    // A different mat still starts over.
    if (state.metaDepth.apexTargetMatId.isEmpty &&
        resolveTargetMatId(state) == matId) {
      return state.copyWith(
        metaDepth: state.metaDepth.copyWith(apexTargetMatId: matId),
        lastUpdated: DateTime.now(),
      );
    }
    return state.copyWith(
      metaDepth: state.metaDepth.copyWith(
        apexTargetMatId: matId,
        apexTargetProgress: 0,
      ),
      lastUpdated: DateTime.now(),
    );
  }

  static GameState clearApexTargetMatOverride(GameState state) {
    if (state.metaDepth.apexTargetMatId.isEmpty) return state;
    final pinned = state.metaDepth.apexTargetMatId;
    final progress = state.metaDepth.apexTargetProgress;
    final cleared = state.copyWith(
      metaDepth: state.metaDepth.copyWith(apexTargetMatId: ''),
    );
    final autoTarget = resolveTargetMatId(cleared);
    final keepProgress = autoTarget != null && autoTarget == pinned;
    return cleared.copyWith(
      metaDepth: cleared.metaDepth.copyWith(
        apexTargetProgress: keepProgress ? progress : 0,
      ),
      lastUpdated: DateTime.now(),
    );
  }

  /// Missing mats for a craft/upgrade goal, largest shortage first.
  ///
  /// Pass [fromRank] > 0 with [rank] = next rank to price an upgrade delta.
  static List<MapEntry<String, int>> sortedMatShortages(
    GameState state, {
    required HeroClassId classId,
    required SpecRoleTag role,
    required EquipmentSlot slot,
    int rank = 1,
    int fromRank = 0,
  }) {
    final costs = fromRank > 0 && rank > fromRank
        ? ApexCraft.upgradeDeltaCost(
            classId: classId,
            role: role,
            slot: slot,
            fromRank: fromRank,
            toRank: rank,
          )
        : ApexCraft.absoluteCost(
            classId: classId,
            role: role,
            slot: slot,
            rank: rank,
          );
    final missing = <MapEntry<String, int>>[];
    for (final e in costs.entries) {
      final have = _haveForCost(state, e.key);
      final need = e.value - have;
      if (need > 0) missing.add(MapEntry(e.key, need));
    }
    missing.sort((a, b) => b.value.compareTo(a.value));
    return missing;
  }

  /// Active target mat: manual override, else largest shortage for craft goal.
  static String? resolveTargetMatId(GameState state) {
    final manual = state.metaDepth.apexTargetMatId;
    if (manual.isNotEmpty) return manual;
    final goal = craftGoalFromState(state);
    if (goal == null) return null;
    final pieceId = ApexCraft.pieceId(
      classId: goal.classId,
      role: goal.role,
      slot: goal.slot,
    );
    final owned = _findApexItem(state, pieceId);
    final fromRank = owned?.apexRank ?? 0;
    final cap = ApexCraft.maxRank(state.ascensionLevel);
    final toRank = owned == null
        ? 1
        : (owned.apexRank < cap ? owned.apexRank + 1 : owned.apexRank);
    if (owned != null && owned.apexRank >= cap) return null;
    final shortages = sortedMatShortages(
      state,
      classId: goal.classId,
      role: goal.role,
      slot: goal.slot,
      rank: toRank,
      fromRank: fromRank,
    );
    return shortages.isEmpty ? null : shortages.first.key;
  }

  static int bossesUntilTargetGrant(GameState state) {
    final farm = state.dungeonMode == DungeonMode.farm;
    final tick = farm
        ? ApexCraft.targetMeterFarmTick
        : ApexCraft.targetMeterPushTick;
    if (tick <= 0) return 0;
    final left =
        ApexCraft.targetMeterRequired - state.metaDepth.apexTargetProgress;
    return (left / tick).ceil();
  }

  static bool heroMatchesApexPiece(PartyHero hero, EquipmentItem item) {
    if (!item.isApex) return false;
    final cls = item.apexClassId;
    final role = item.apexRoleTag;
    if (cls != null && cls != hero.spec.classId.name) return false;
    if (role != null && role != hero.spec.roleTag.name) return false;
    return true;
  }

  /// Best active-party hero index for an Apex vault piece, or null.
  static int? bestHeroIndexForApex(GameState state, EquipmentItem item) {
    final candidates = <int>[];
    for (var i = 0; i < state.heroes.length; i++) {
      if (heroMatchesApexPiece(state.heroes[i], item)) {
        candidates.add(i);
      }
    }
    if (candidates.isEmpty) return null;
    if (candidates.length == 1) return candidates.first;

    int apexCount(PartyHero h) =>
        h.equipped.values.where((g) => g.isApex).length;

    candidates.sort((a, b) {
      final ha = state.heroes[a];
      final hb = state.heroes[b];
      final slot = item.slot;
      final ia = ha.itemIn(slot)?.effectiveItemLevel ?? 0;
      final ib = hb.itemIn(slot)?.effectiveItemLevel ?? 0;
      final cmpIlvl = ia.compareTo(ib);
      if (cmpIlvl != 0) return cmpIlvl;
      return apexCount(ha).compareTo(apexCount(hb));
    });
    return candidates.first;
  }

  static String? equipBlockReason(
    GameState state,
    String itemId, {
    int? heroIndex,
  }) {
    EquipmentItem? item;
    for (final candidate in state.apexVault) {
      if (candidate.id == itemId) {
        item = candidate;
        break;
      }
    }
    if (item == null) return 'Not in vault';
    final idx = heroIndex ?? bestHeroIndexForApex(state, item);
    if (idx == null) return 'No matching hero in party';
    if (idx < 0 || idx >= state.heroes.length) return 'Invalid hero';
    final targetSlot = item.slot;
    if (!GearService.equipTargetsFor(item).contains(targetSlot)) {
      return 'Invalid slot';
    }
    if (!GearService.canHeroReceive(
      state.heroes[idx],
      item,
      slot: targetSlot,
    )) {
      return 'Hero cannot wear this piece';
    }
    return null;
  }

  static int _slotEquipPriority(EquipmentSlot slot) => switch (slot) {
    EquipmentSlot.weapon => 0,
    EquipmentSlot.offHand => 1,
    EquipmentSlot.head => 2,
    EquipmentSlot.shoulder => 3,
    EquipmentSlot.chest => 4,
    EquipmentSlot.hands => 5,
    EquipmentSlot.waist => 6,
    EquipmentSlot.legs => 7,
    EquipmentSlot.boots => 8,
    EquipmentSlot.wrist => 9,
    EquipmentSlot.cloak => 10,
    _ => 20,
  };

  static ApexAutoEquipResult autoEquipAllApexVault(GameState state) {
    var next = state;
    var equipped = 0;
    var skipped = 0;
    for (var pass = 0; pass < 8; pass++) {
      if (next.apexVault.isEmpty) break;
      final vault = [...next.apexVault]
        ..sort(
          (a, b) =>
              _slotEquipPriority(a.slot).compareTo(_slotEquipPriority(b.slot)),
        );
      var passEquipped = 0;
      for (final item in vault) {
        if (!next.apexVault.any((g) => g.id == item.id)) continue;
        final before = next.apexVault.length;
        next = equipFromApexVault(next, item.id);
        if (next.apexVault.length < before) {
          equipped++;
          passEquipped++;
        } else {
          skipped++;
        }
      }
      if (passEquipped == 0) break;
    }
    return ApexAutoEquipResult(
      state: next,
      equipped: equipped,
      skipped: skipped,
    );
  }

  static GameState _updateHeroRosterGear(GameState state, PartyHero updated) {
    final roster = [...state.heroRoster];
    final ri = roster.indexWhere((h) => h.id == updated.id);
    if (ri < 0) return state;
    roster[ri] = updated;
    return state.copyWith(heroRoster: roster);
  }

  static bool hasApexWeaponRank1(
    GameState state,
    HeroClassId classId,
    SpecRoleTag role,
  ) {
    final id = ApexCraft.pieceId(
      classId: classId,
      role: role,
      slot: EquipmentSlot.weapon,
    );
    return _findApexItem(state, id) != null;
  }

  /// Equipped first, then vault, then bag. The upgrade prices this copy.
  static EquipmentItem? findOwnedApex(GameState state, String itemId) =>
      _findApexItem(state, itemId);

  static EquipmentItem? _findApexItem(GameState state, String itemId) {
    for (final h in state.heroRoster) {
      for (final item in h.equipped.values) {
        if (item.id == itemId && item.isApex) return item;
      }
    }
    EquipmentItem? best;
    void consider(EquipmentItem item) {
      if (!item.isApex || item.id != itemId) return;
      if (best == null || _apexItemRankOrder(item, best!) < 0) {
        best = item;
      }
    }

    for (final item in state.apexVault) {
      consider(item);
    }
    for (final item in state.gearStash) {
      consider(item);
    }
    return best;
  }

  /// Lower sorts first: higher rank, then higher item level.
  static int _apexItemRankOrder(EquipmentItem a, EquipmentItem b) {
    final rank = b.apexRank.compareTo(a.apexRank);
    if (rank != 0) return rank;
    return b.itemLevel.compareTo(a.itemLevel);
  }

  /// Positive craft-material counts gained between two saves.
  ///
  /// A spend while away is not shown as a drop. Hub rest changes nothing.
  static Map<String, int> materialGain(GameState before, GameState after) {
    final ids = <String>{
      ...before.craftMaterials.keys,
      ...after.craftMaterials.keys,
    }.toList()..sort();
    final gained = <String, int>{};
    for (final id in ids) {
      final delta =
          (after.craftMaterials[id] ?? 0) - (before.craftMaterials[id] ?? 0);
      if (delta > 0) gained[id] = delta;
    }
    return gained;
  }

  static String materialGainLine(Map<String, int> gained) =>
      ApexCraft.gainedLine(gained);

  static bool canCraftApex(
    GameState state, {
    required HeroClassId classId,
    required SpecRoleTag role,
    required EquipmentSlot slot,
  }) {
    if (!ApexCraft.isValidPair(classId, role)) return false;
    if (!ApexCraft.craftSlotsFor(classId, role).contains(slot)) return false;
    if (_findApexItem(
          state,
          ApexCraft.pieceId(classId: classId, role: role, slot: slot),
        ) !=
        null) {
      return false;
    }
    if (slot != EquipmentSlot.weapon &&
        !hasApexWeaponRank1(state, classId, role)) {
      return false;
    }
    final costs = ApexCraft.absoluteCost(
      classId: classId,
      role: role,
      slot: slot,
      rank: 1,
    );
    return canAffordCraftCosts(state, costs);
  }

  static GameState craftApex(
    GameState state, {
    required HeroClassId classId,
    required SpecRoleTag role,
    required EquipmentSlot slot,
  }) {
    final normalized = normalizeApexDuplicates(state);
    if (!canCraftApex(normalized, classId: classId, role: role, slot: slot)) {
      return normalized;
    }
    final costs = ApexCraft.absoluteCost(
      classId: classId,
      role: role,
      slot: slot,
      rank: 1,
    );
    var next = _spendCraftMats(normalized, costs);
    final item = ApexCraft.buildItem(
      classId: classId,
      role: role,
      slot: slot,
      rank: 1,
      ascensionLevel: normalized.ascensionLevel,
    );
    next = next.copyWith(
      apexVault: [...next.apexVault, item],
      lastUpdated: DateTime.now(),
    );
    next = MetaSystems.evaluateAchievements(next);
    final idx = bestHeroIndexForApex(next, item);
    if (idx != null) {
      final equipped = equipFromApexVault(next, item.id, heroIndex: idx);
      if (equipped.apexVault.length < next.apexVault.length) {
        return equipped;
      }
    }
    return next;
  }

  /// Rewrite every Apex piece's item level for [ascensionLevel].
  ///
  /// Rank, affixes, and effects stay. Called from Ascend and from Reborn
  /// at the AL cap, after bag Apex has been moved into the vault.
  static GameState rebakeOwnedForAscend(GameState state, int ascensionLevel) {
    EquipmentItem bake(EquipmentItem item) {
      if (!item.isApex) return item;
      return ApexCraft.rebakeForAscend(item, ascensionLevel);
    }

    return state.copyWith(
      apexVault: [for (final item in state.apexVault) bake(item)],
      gearStash: [for (final item in state.gearStash) bake(item)],
      heroRoster: [
        for (final hero in state.heroRoster)
          hero.copyWith(
            equipped: {
              for (final entry in hero.equipped.entries)
                entry.key: bake(entry.value),
            },
          ),
      ],
    );
  }

  static bool canUpgradeApex(GameState state, String itemId) {
    final item = _findApexItem(state, itemId);
    if (item == null || !item.isApex) return false;
    if (item.apexRank >= ApexCraft.maxRank(state.ascensionLevel)) return false;
    final classId = HeroClassId.values.byName(item.apexClassId!);
    final role = SpecRoleTag.values.byName(item.apexRoleTag!);
    final costs = ApexCraft.upgradeDeltaCost(
      classId: classId,
      role: role,
      slot: item.slot,
      fromRank: item.apexRank,
      toRank: item.apexRank + 1,
    );
    return canAffordCraftCosts(state, costs);
  }

  static GameState upgradeApex(GameState state, String itemId) {
    final normalized = normalizeApexDuplicates(state);
    if (!canUpgradeApex(normalized, itemId)) return normalized;
    final item = _findApexItem(normalized, itemId)!;
    final classId = HeroClassId.values.byName(item.apexClassId!);
    final role = SpecRoleTag.values.byName(item.apexRoleTag!);
    final nextRank = item.apexRank + 1;
    final costs = ApexCraft.upgradeDeltaCost(
      classId: classId,
      role: role,
      slot: item.slot,
      fromRank: item.apexRank,
      toRank: nextRank,
    );
    var next = _spendCraftMats(normalized, costs);
    final upgraded = ApexCraft.withKeptAffixes(
      ApexCraft.buildItem(
        classId: classId,
        role: role,
        slot: item.slot,
        rank: nextRank,
        ascensionLevel: normalized.ascensionLevel,
      ),
      item,
    );

    // Price and replace the copy the player is wearing. A vault twin is
    // not the piece the meter and the sheet just quoted.
    for (var i = 0; i < next.heroRoster.length; i++) {
      final hero = next.heroRoster[i];
      for (final e in hero.equipped.entries) {
        if (e.value.id == itemId && e.value.apexRank == item.apexRank) {
          final gear = Map<EquipmentSlot, EquipmentItem>.from(hero.equipped);
          gear[e.key] = upgraded;
          final roster = [...next.heroRoster];
          roster[i] = hero.copyWith(equipped: gear);
          return MetaSystems.evaluateAchievements(
            next.copyWith(heroRoster: roster, lastUpdated: DateTime.now()),
          );
        }
      }
    }
    final stashIdx = next.gearStash.indexWhere(
      (e) => e.id == itemId && e.isApex && e.apexRank == item.apexRank,
    );
    if (stashIdx >= 0) {
      final stash = [...next.gearStash];
      stash[stashIdx] = upgraded;
      return MetaSystems.evaluateAchievements(
        next.copyWith(gearStash: stash, lastUpdated: DateTime.now()),
      );
    }
    final vaultIdx = next.apexVault.indexWhere(
      (e) => e.id == itemId && e.isApex && e.apexRank == item.apexRank,
    );
    if (vaultIdx >= 0) {
      final vault = [...next.apexVault];
      vault[vaultIdx] = upgraded;
      return MetaSystems.evaluateAchievements(
        next.copyWith(apexVault: vault, lastUpdated: DateTime.now()),
      );
    }
    return normalized;
  }

  static GameState equipFromApexVault(
    GameState state,
    String itemId, {
    int? heroIndex,
    EquipmentSlot? intoSlot,
  }) {
    final normalized = normalizeApexDuplicates(state);
    EquipmentItem? item;
    for (final candidate in normalized.apexVault) {
      if (candidate.id == itemId && candidate.isApex) {
        item = candidate;
        break;
      }
    }
    if (item == null) return normalized;

    final resolvedHero = heroIndex ?? bestHeroIndexForApex(normalized, item);
    if (resolvedHero == null ||
        resolvedHero < 0 ||
        resolvedHero >= normalized.heroes.length) {
      return normalized;
    }

    final targetSlot = intoSlot ?? item.slot;
    if (!GearService.equipTargetsFor(item).contains(targetSlot)) {
      return normalized;
    }
    final heroCheck = normalized.heroes[resolvedHero];
    if (!GearService.canHeroReceive(heroCheck, item, slot: targetSlot)) {
      return normalized;
    }

    final equippedItem = item.slot == targetSlot
        ? item
        : item.copyWith(slot: targetSlot);
    final vault = [...normalized.apexVault];
    final taken = vault.indexWhere((g) => identical(g, item));
    if (taken >= 0) vault.removeAt(taken);
    var next = normalized.copyWith(apexVault: vault);
    final hero = next.heroes[resolvedHero];
    final prev = hero.itemIn(targetSlot);
    final gear = Map<EquipmentSlot, EquipmentItem>.from(hero.equipped);
    gear[targetSlot] = equippedItem;
    if (targetSlot == EquipmentSlot.weapon &&
        ClassProficiency.weaponBlocksOffHand(equippedItem)) {
      final off = gear.remove(EquipmentSlot.offHand);
      next = _holdDisplaced(next, off);
    }
    next = _holdDisplaced(next, prev);
    final updatedHero = hero.copyWith(equipped: gear);
    next = _updateHeroRosterGear(next, updatedHero);
    return next.copyWith(lastUpdated: DateTime.now());
  }

  /// Moves an Apex piece from the bag into the vault, where CRAFT can
  /// list and equip it. Old saves and bag overflow can leave Apex in the bag.
  static GameState moveBagApexToVault(GameState state, String itemId) {
    final idx = state.gearStash.indexWhere((g) => g.id == itemId && g.isApex);
    if (idx < 0) return state;
    final stash = [...state.gearStash];
    final item = stash.removeAt(idx);
    return state.copyWith(
      gearStash: stash,
      apexVault: [...state.apexVault, item],
      lastUpdated: DateTime.now(),
    );
  }

  /// Taken-off gear uses the bag cap. Apex still goes to the vault.
  static GameState _holdDisplaced(GameState state, EquipmentItem? item) {
    if (item == null) return state;
    if (item.isApex) {
      return state.copyWith(apexVault: [...state.apexVault, item]);
    }
    return GearService.stashEquipment(state, item);
  }

  /// Collapses only a copy that is strictly worse, or an exact duplicate.
  ///
  /// A higher rank, a higher item level, or a better stat keeps its item.
  /// A proc or affix the other copy does not carry is kept, even at a lower
  /// rank. Same rank and item level with different stats are left alone. The
  /// equipped copy wins an exact tie. Running this twice changes nothing.
  ///
  /// The save clock is not moved. Load and journal restore call this before
  /// offline catch-up reads [GameState.lastUpdated].
  static GameState normalizeApexDuplicates(GameState state) {
    final located = <_ApexLoc>[];
    for (var hi = 0; hi < state.heroRoster.length; hi++) {
      for (final e in state.heroRoster[hi].equipped.entries) {
        final item = e.value;
        if (item.isApex && item.id.isNotEmpty) {
          located.add(
            _ApexLoc(item, _ApexPlace.equipped, hi, e.key, located.length),
          );
        }
      }
    }
    for (var i = 0; i < state.apexVault.length; i++) {
      final item = state.apexVault[i];
      if (item.isApex && item.id.isNotEmpty) {
        located.add(_ApexLoc(item, _ApexPlace.vault, -1, null, i));
      }
    }
    for (var i = 0; i < state.gearStash.length; i++) {
      final item = state.gearStash[i];
      if (item.isApex && item.id.isNotEmpty) {
        located.add(_ApexLoc(item, _ApexPlace.stash, -1, null, i));
      }
    }
    final byId = <String, List<_ApexLoc>>{};
    for (final loc in located) {
      byId.putIfAbsent(loc.item.id, () => []).add(loc);
    }

    final drop = <_ApexLoc>{};
    final wear = <_ApexLoc, _ApexLoc>{};
    for (final group in byId.values) {
      if (group.length < 2) continue;
      final losers = <_ApexLoc>[
        for (final candidate in group)
          if (_apexShouldDrop(candidate, group)) candidate,
      ];
      if (losers.isEmpty) continue;
      drop.addAll(losers);
      final survivors = [
        for (final loc in group)
          if (!drop.contains(loc)) loc,
      ];
      final stillWorn = survivors.any((s) => s.place == _ApexPlace.equipped);
      if (stillWorn || survivors.isEmpty) continue;
      final hosts = [
        for (final loc in group)
          if (loc.place == _ApexPlace.equipped) loc,
      ]..sort((a, b) => a.hero.compareTo(b.hero));
      if (hosts.isEmpty) continue;
      var best = survivors.first;
      for (final loc in survivors.skip(1)) {
        if (_apexKeepOrder(loc, best) < 0) best = loc;
      }
      wear[best] = hosts.first;
    }
    if (drop.isEmpty && wear.isEmpty) return state;

    final moved = wear.keys.toSet();
    final heroGear = [
      for (final hero in state.heroRoster)
        Map<EquipmentSlot, EquipmentItem>.from(hero.equipped),
    ];
    for (final loc in drop) {
      if (loc.place == _ApexPlace.equipped && loc.slot != null) {
        final worn = heroGear[loc.hero][loc.slot!];
        if (identical(worn, loc.item)) heroGear[loc.hero].remove(loc.slot);
      }
    }
    for (final entry in wear.entries) {
      final keeper = entry.key;
      final host = entry.value;
      final slot = host.slot;
      if (slot == null) continue;
      heroGear[host.hero][slot] = keeper.item;
      if (keeper.place == _ApexPlace.equipped &&
          keeper.slot != null &&
          (keeper.hero != host.hero || keeper.slot != slot)) {
        final worn = heroGear[keeper.hero][keeper.slot!];
        if (identical(worn, keeper.item)) {
          heroGear[keeper.hero].remove(keeper.slot);
        }
      }
    }

    final vault = <EquipmentItem>[];
    for (var i = 0; i < state.apexVault.length; i++) {
      final item = state.apexVault[i];
      final loc = located.cast<_ApexLoc?>().firstWhere(
        (loc) => loc!.place == _ApexPlace.vault && loc.index == i,
        orElse: () => null,
      );
      if (loc != null && (drop.contains(loc) || moved.contains(loc))) continue;
      vault.add(item);
    }
    final stash = <EquipmentItem>[];
    for (var i = 0; i < state.gearStash.length; i++) {
      final item = state.gearStash[i];
      final loc = located.cast<_ApexLoc?>().firstWhere(
        (loc) => loc!.place == _ApexPlace.stash && loc.index == i,
        orElse: () => null,
      );
      if (loc != null && (drop.contains(loc) || moved.contains(loc))) continue;
      stash.add(item);
    }

    final roster = <PartyHero>[];
    var heroesChanged = false;
    for (var i = 0; i < state.heroRoster.length; i++) {
      final hero = state.heroRoster[i];
      if (_sameGear(hero.equipped, heroGear[i])) {
        roster.add(hero);
      } else {
        heroesChanged = true;
        roster.add(hero.copyWith(equipped: heroGear[i]));
      }
    }
    if (!heroesChanged &&
        vault.length == state.apexVault.length &&
        stash.length == state.gearStash.length) {
      return state;
    }
    return state.copyWith(
      heroRoster: roster,
      apexVault: vault,
      gearStash: stash,
    );
  }

  static bool _sameGear(
    Map<EquipmentSlot, EquipmentItem> a,
    Map<EquipmentSlot, EquipmentItem> b,
  ) {
    if (a.length != b.length) return false;
    for (final e in a.entries) {
      if (!identical(b[e.key], e.value)) return false;
    }
    return true;
  }

  static bool _apexShouldDrop(_ApexLoc candidate, List<_ApexLoc> group) {
    for (final other in group) {
      if (identical(other, candidate)) continue;
      if (_apexDominates(other.item, candidate.item)) return true;
      if (_apexSameInvestment(other.item, candidate.item) &&
          _apexKeepOrder(other, candidate) < 0) {
        return true;
      }
    }
    return false;
  }

  /// True when [a] is at least as invested as [b] and better on one axis.
  ///
  /// [b] is not worse when it carries a proc or affix [a] does not.
  static bool _apexDominates(EquipmentItem a, EquipmentItem b) {
    if (a.apexRank < b.apexRank || a.itemLevel < b.itemLevel) return false;
    if (!_apexLegacyCovered(a, b)) return false;
    final left = _apexAxes(a);
    final right = _apexAxes(b);
    var better = a.apexRank > b.apexRank || a.itemLevel > b.itemLevel;
    for (var i = 0; i < left.length; i++) {
      if (left[i] < right[i]) return false;
      if (left[i] > right[i]) better = true;
    }
    return better;
  }

  /// [other]'s proc and affixes are already on [keeper], or [other] has none.
  static bool _apexLegacyCovered(EquipmentItem keeper, EquipmentItem other) {
    if (other.effectId != GearEffectId.none &&
        (keeper.effectId != other.effectId ||
            keeper.effectValue != other.effectValue)) {
      return false;
    }
    final prefix = other.affixPrefixId;
    if (prefix != null && prefix.isNotEmpty && prefix != keeper.affixPrefixId) {
      return false;
    }
    final suffix = other.affixSuffixId;
    if (suffix != null && suffix.isNotEmpty && suffix != keeper.affixSuffixId) {
      return false;
    }
    return true;
  }

  static bool _apexSameInvestment(EquipmentItem a, EquipmentItem b) {
    if (a.apexRank != b.apexRank || a.itemLevel != b.itemLevel) return false;
    if (a.name != b.name || a.effectId != b.effectId) return false;
    if (a.effectValue != b.effectValue || a.setId != b.setId) return false;
    if (a.affixPrefixId != b.affixPrefixId ||
        a.affixSuffixId != b.affixSuffixId) {
      return false;
    }
    final left = _apexAxes(a);
    final right = _apexAxes(b);
    for (var i = 0; i < left.length; i++) {
      if (left[i] != right[i]) return false;
    }
    return true;
  }

  static List<int> _apexAxes(EquipmentItem item) => [
    item.strengthBonus,
    item.agilityBonus,
    item.staminaBonus,
    item.intellectBonus,
    item.spiritBonus,
    item.spellPowerBonus,
    item.armorBonus,
    item.mp5Bonus,
    item.attackBonus,
    item.defenseBonus,
    item.vitalityBonus,
    item.critChanceBonus,
    item.masteryBonus,
    item.attackSpeedBonus,
    item.moveSpeedBonus,
  ];

  /// Lower sorts first: higher rank, higher item level, then equipped.
  static int _apexKeepOrder(_ApexLoc a, _ApexLoc b) {
    final rank = b.item.apexRank.compareTo(a.item.apexRank);
    if (rank != 0) return rank;
    final ilvl = b.item.itemLevel.compareTo(a.item.itemLevel);
    if (ilvl != 0) return ilvl;
    final place = a.place.index.compareTo(b.place.index);
    if (place != 0) return place;
    final hero = a.hero.compareTo(b.hero);
    if (hero != 0) return hero;
    return a.index.compareTo(b.index);
  }

  static Map<EquipmentSlot, EquipmentItem> keepApexOnly(PartyHero h) => {
    for (final e in h.equipped.entries)
      if (e.value.isApex) e.key: e.value,
  };

  static EquipmentSlot? nextSlotForPair(
    GameState state,
    HeroClassId classId,
    SpecRoleTag role,
  ) {
    if (!hasApexWeaponRank1(state, classId, role)) {
      return EquipmentSlot.weapon;
    }
    for (final slot in ApexCraft.craftSlotsFor(classId, role)) {
      if (slot == EquipmentSlot.weapon) continue;
      final id = ApexCraft.pieceId(classId: classId, role: role, slot: slot);
      if (_findApexItem(state, id) == null) return slot;
    }
    return EquipmentSlot.weapon;
  }
}

enum _ApexPlace { equipped, vault, stash }

class _ApexLoc {
  const _ApexLoc(this.item, this.place, this.hero, this.slot, this.index);

  final EquipmentItem item;
  final _ApexPlace place;
  final int hero;
  final EquipmentSlot? slot;
  final int index;
}

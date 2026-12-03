part of 'spatial_combat.dart';

void combatUpdateChambers(
  SpatialWorld world, {
  bool reducedVfx = false,
  bool softLock = true,
}) {
  if (world.map.chambers.isEmpty) return;

  final chamberCount = world.map.chambers.length;
  // Chambers unlock in order, while empty chambers are safely skipped.
  while (world.clearedChambers.length < chamberCount) {
    var maxCleared = -1;
    for (final chamber in world.clearedChambers) {
      if (chamber > maxCleared) maxCleared = chamber;
    }
    final next = maxCleared + 1;
    if (next >= chamberCount) break;
    final hasLivingEnemy = world.enemies.any(
      (enemy) => enemy.chamberIndex == next && enemy.hp > 0,
    );
    if (hasLivingEnemy) break;
    world.clearedChambers.add(next);
    if (!reducedVfx || world.spawnPersistentVfx) {
      for (final chamber in world.map.chambers) {
        if (chamber.index != next) continue;
        SpatialCombat.spawnRing(
          world,
          x: chamber.x + chamber.w * 0.5,
          y: chamber.y + chamber.h * 0.5,
          argb: 0xFF50C070,
          radius: math.min(chamber.w, chamber.h) * 0.35,
          life: 0.55,
        );
        break;
      }
    }
  }

  for (final gate in world.map.gates) {
    if (!world.clearedChambers.contains(gate.opensAfterChamber)) continue;
    final wasOpen = world.openGateIds.contains(gate.id);
    world.openGateIds.add(gate.id);
    if (!wasOpen) {
      // One shout per door strip — multi-tile gates used to spam OPEN×3.
      var alreadyShouted = false;
      for (final f in world.floaters) {
        if (f.text.startsWith('OPEN') && f.priority >= 2) {
          alreadyShouted = true;
          break;
        }
      }
      if (!reducedVfx || world.spawnPersistentVfx) {
        SpatialCombat.spawnRing(
          world,
          x: gate.x + 0.5,
          y: gate.y + 0.5,
          argb: 0xFFFFD070,
          radius: 1.35,
          life: 0.55,
        );
      }
      if (!alreadyShouted) {
        if (!reducedVfx) {
          SpatialCombat.spawnSpark(
            world,
            x: gate.x + 0.5,
            y: gate.y + 0.5,
            argb: 0xFFFFF0A0,
            radius: 0.55,
          );
        }
        // Priority floater — still paints on Lite VFX. Plain door word.
        SpatialCombat.spawnFloater(
          world,
          x: gate.x + 0.5,
          y: gate.y - 0.45,
          text: 'OPEN',
          argb: SpatialCombat._floaterGold,
          life: 0.95,
          priority: 2,
        );
      }
    }
  }

  var maxCleared = -1;
  for (final chamber in world.clearedChambers) {
    if (chamber > maxCleared) maxCleared = chamber;
  }
  final nextChamber = math.min(chamberCount - 1, maxCleared + 1);
  world.activeChamber = nextChamber;
  for (final enemy in world.enemies) {
    if (enemy.chamberIndex <= maxCleared + 1 ||
        enemy.chamberIndex == nextChamber) {
      enemy.dormant = false;
    }
  }

  // Idle-safe: if nothing active remains but dormant packs do, open the
  // road and wake them so the party isn't soft-locked behind gates.
  final hasActive = world.enemies.any((e) => e.hp > 0 && !e.dormant);
  final hasDormant = world.enemies.any((e) => e.hp > 0 && e.dormant);
  if (!hasActive && hasDormant) {
    SpatialCombat._openAllGatesAndWake(world);
  }

  // Path soft-lock once per step (not on the early chamber pass).
  if (softLock) {
    SpatialCombat._unlockIfEnemiesUnreachable(world);
  }
}

void combatOpenAllGatesAndWake(SpatialWorld world) {
  var opened = false;
  for (final gate in world.map.gates) {
    if (world.openGateIds.add(gate.id)) opened = true;
  }
  for (final enemy in world.enemies) {
    if (enemy.hp > 0) enemy.dormant = false;
  }
  if (!opened) return;
  SpatialCombat.spawnFloater(
    world,
    x: world.map.exitPoint.$1 + 0.5,
    y: world.map.exitPoint.$2 + 0.5,
    text: 'Path opened',
    argb: SpatialCombat.floaterTell,
    life: 1.1,
    priority: 2,
  );
}

/// Opens remaining gates when any *active* living enemy is unreachable.
/// One flood-fill from the party — not heroes×enemies BFS.
void combatUnlockIfEnemiesUnreachable(SpatialWorld world) {
  if (!_CombatPathing.anyActiveEnemyUnreachable(world)) return;
  SpatialCombat._openAllGatesAndWake(world);
}

/// How long an epic or legendary stays painted after it is already in the bag.
const double combatLootPictureSec = 1.5;

/// Live epic and legendary gear keep a picture. Away fights do not.
bool combatLootWantsPicture(SpatialWorld world, GroundLoot loot) {
  if (world.afkAssist || loot.banked) return false;
  if (!loot.drop.isEquipment) return false;
  return loot.drop.rarity.index >= LootRarity.epic.index;
}

/// True while the bag already has the drop and the floor still shows it.
bool combatLootPictureVisible(GroundLoot loot) =>
    loot.banked &&
    loot.visualLinger > 0 &&
    loot.drop.isEquipment &&
    loot.drop.rarity.index >= LootRarity.epic.index;

/// Item-name color. Legendary is [GameTheme.rarityLegendary] (0xFFFF8C40).
/// Colorblind legendary uses the same torch as the bag border.
int combatLootLabelArgb(LootRarity rarity) {
  if (rarity == LootRarity.legendary) {
    return SpatialCombat.colorblindMode ? 0xFFFFE2A8 : 0xFFFF8C40;
  }
  if (rarity == LootRarity.epic) {
    // Lighter than [GameTheme.tooltipEpic] so the chip name clears 4.5:1
    // on [GameTheme.lootNamePlate]. Same purple in colorblind mode.
    // The floor pool stays [GameTheme.lootGlowEpic].
    return 0xFFCC77FF;
  }
  return SpatialCombat.gearPickupSparkArgb;
}

String combatLootPictureLabel(GroundLoot loot) {
  final item = loot.drop.equipment;
  final text = item == null
      ? loot.drop.name
      : (item.combatPopLabel.isEmpty ? item.name : item.combatPopLabel);
  return text;
}

void _adoptLootGlow(
  GroundLoot loot, {
  required double remain,
  required bool carried,
}) {
  final label = combatLootPictureLabel(loot);
  LootGlowHold.adopt(
    key: loot.drop.equipment?.id ?? label,
    rarityIndex: loot.drop.rarity.index,
    label: label,
    worldX: loot.x,
    worldY: loot.y,
    remain: remain,
    carried: carried,
  );
}

void combatBeginLootPicture(SpatialWorld world, GroundLoot loot) {
  loot.banked = true;
  loot.visualLinger = combatLootPictureSec;
  if (!world.afkAssist) {
    _adoptLootGlow(loot, remain: combatLootPictureSec, carried: false);
  }
  final label = combatLootPictureLabel(loot);
  if (label.isEmpty) return;
  final argb = combatLootLabelArgb(loot.drop.rarity);
  for (final floater in world.floaters) {
    if (floater.text != label) continue;
    floater.argb = argb;
    floater.life = math.max(floater.life, combatLootPictureSec);
    floater.initialLife = math.max(floater.initialLife, floater.life);
    return;
  }
  SpatialCombat.spawnFloater(
    world,
    x: loot.x,
    y: loot.y - 1.45,
    text: label,
    argb: argb,
    life: combatLootPictureSec,
    priority: 3,
  );
}

/// Green pickup spark only. Does not grant the drop again.
void combatFinishLootPicture(
  SpatialWorld world,
  GroundLoot loot, {
  required bool reducedVfx,
}) {
  if (!world.afkAssist && loot.visualLinger > 0.02) {
    _adoptLootGlow(loot, remain: loot.visualLinger, carried: true);
  }
  loot.visualLinger = 0;
  if (reducedVfx) return;
  SpatialCombat.spawnSpark(
    world,
    x: loot.x,
    y: loot.y,
    argb: SpatialCombat.gearPickupSparkArgb,
    radius: 0.42,
  );
}

/// Ages pictures while the party walks to the stairs. Never grants.
void combatTickLootPictures(SpatialWorld world, GameState state, double dt) {
  final lootList = world.groundLoot;
  if (lootList.isEmpty || dt <= 0) return;
  var write = 0;
  for (var i = 0; i < lootList.length; i++) {
    final loot = lootList[i];
    if (!loot.banked) {
      lootList[write++] = loot;
      continue;
    }
    loot.age += dt;
    loot.visualLinger -= dt;
    if (loot.visualLinger > 0) {
      lootList[write++] = loot;
      continue;
    }
    combatFinishLootPicture(world, loot, reducedVfx: state.reducedVfx);
  }
  if (write < lootList.length) {
    lootList.removeRange(write, lootList.length);
  }
}

/// Apply any remaining ground loot into state and clear the pile.
/// Used when exit starts early (AFK) or right before roomCleared.
///
/// Epic and legendary that land in the bag stay on the ground as a picture
/// in live play. [endPictures] drops those pictures (one green spark, no
/// second grant) because the floor is leaving.
GameState combatVacuumGroundLoot(
  SpatialWorld world,
  GameState state, {
  bool endPictures = false,
}) {
  if (world.groundLoot.isEmpty) return state;
  final keep = <GroundLoot>[];
  final batch = <GroundLoot>[];
  final names = <String>[];
  var sx = 0.0;
  var sy = 0.0;
  for (final loot in world.groundLoot) {
    if (loot.banked) {
      if (endPictures) {
        combatFinishLootPicture(world, loot, reducedVfx: state.reducedVfx);
      } else if (loot.visualLinger > 0 && !world.afkAssist) {
        keep.add(loot);
      }
      continue;
    }
    sx += loot.x;
    sy += loot.y;
    batch.add(loot);
    if (!loot.drop.isEquipment || names.length >= 4) continue;
    final item = loot.drop.equipment;
    final label = item != null ? item.combatPopLabel : loot.drop.name;
    if (label.isNotEmpty && !names.contains(label)) names.add(label);
  }
  world.groundLoot.clear();
  var next = state;
  if (batch.isNotEmpty) {
    final n = batch.length;
    final granted = GameLogic.grantLoot(next, [
      for (final loot in batch) loot.drop,
    ]);
    next = granted.state;
    // One suck, one sound — not a sting per coin.
    world.pendingFeelPickups += 1;
    SpatialCombat.spawnBurst(
      world,
      x: sx / n,
      y: sy / n,
      argb: 0xCCFFE08A,
      radius: 0.9,
      life: 0.42,
    );
    final bits = <String>[...names];
    if (granted.receipt.goldGained > 0) {
      bits.add('+${granted.receipt.goldGained}g');
    } else if (names.isEmpty && granted.receipt.essenceGained > 0) {
      bits.add('+${granted.receipt.essenceGained}e');
    }
    if (bits.isNotEmpty) {
      world.pendingVacuumLootLine = bits.join(' · ');
    }
    for (var i = 0; i < batch.length; i++) {
      final loot = batch[i];
      final resolved = i < granted.resolved.length ? granted.resolved[i] : null;
      final kept =
          resolved != null &&
          resolved.outcome == LootOutcome.stashed &&
          resolved.essenceGained == 0;
      if (kept && combatLootWantsPicture(world, loot)) {
        if (!endPictures) {
          combatBeginLootPicture(world, loot);
          keep.add(loot);
        } else {
          // The floor is leaving. The grant already happened. The glow
          // still runs its own full 1.5s on the carry layer.
          _adoptLootGlow(loot, remain: combatLootPictureSec, carried: true);
        }
      }
    }
  }
  if (keep.isNotEmpty) {
    world.groundLoot.addAll(keep);
  }
  return next;
}

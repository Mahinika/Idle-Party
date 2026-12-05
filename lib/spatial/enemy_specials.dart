import 'dart:math' as math;

import '../core/ashen_crown.dart';
import '../core/boss_tells.dart';
import '../core/enemy_flavor.dart';
import '../core/gauntlet_anomaly.dart';
import '../core/keystone.dart';
import '../models/enemy.dart';
import 'spatial_combat.dart';

bool _worldHasAffix(SpatialWorld world, String id) =>
    world.keystoneRunAffixes.contains(id);

/// Gauntlet boss tells scale past F100 (F5 = 1.0, F150 ≈ 1.5).
double _gauntletBossScale(SpatialWorld world) {
  if (!world.inGauntlet) return 1.0;
  return 1.0 + (world.combatFloor / 100.0).clamp(0.0, 1.5);
}

double _bossCadenceMul(SpatialWorld world) {
  var mul = 1.0;
  if (_worldHasAffix(world, 'tyrannical')) mul *= 0.82;
  if (world.inGauntlet) {
    mul *= (1.0 - _gauntletBossScale(world) * 0.05).clamp(0.55, 1.0);
  }
  return mul;
}

double _bossCooldownSec(SpatialWorld world, double base) =>
    base * _bossCadenceMul(world);

/// PATH cave, or KEY week cave when a key run is live.
String _flavorId(SpatialWorld world) => world.keystoneWeekDungeonId.isNotEmpty
    ? world.keystoneWeekDungeonId
    : world.dungeonId;

/// Boss tell source: Gauntlet cycle, KEY week cave, else PATH.
String _bossFlavorId(SpatialWorld world) {
  if (world.inGauntlet) {
    return EnemyFlavor.gauntletBossDungeonId(world.combatFloor);
  }
  if (world.keystoneWeekDungeonId.isNotEmpty) {
    return world.keystoneWeekDungeonId;
  }
  return world.dungeonId;
}

void showAffixBanners(SpatialWorld world, {required bool reducedVfx}) {
  if (world.keystoneRunAffixes.isEmpty && world.gauntletAnomaly == null) {
    return;
  }
  SpatialActor? anchor = world.leader;
  if (anchor == null || !anchor.isAlive) {
    for (final h in world.heroes) {
      if (h.isAlive) {
        anchor = h;
        break;
      }
    }
  }
  if (anchor == null) {
    for (final e in world.enemies) {
      if (e.hp > 0) {
        anchor = e;
        break;
      }
    }
  }
  if (anchor == null) return;
  final x = anchor.x;
  final y = anchor.y - 0.8;
  var row = 0.0;
  void banner(String text, int argb, {double life = 1.1}) {
    SpatialCombat.spawnFloater(
      world,
      x: x,
      y: y - row,
      text: text,
      argb: argb,
      life: life,
      priority: 2,
    );
    row += 0.35;
  }

  if (world.gauntletAnomaly != null) {
    banner(
      GauntletAnomalies.chip(world.gauntletAnomaly!),
      0xFFE8D090,
      life: 1.15,
    );
  }
  // Fortified = tougher trash packs (HP/damage), not armor.
  if (_worldHasAffix(world, 'fortified')) {
    banner('TOUGHER PACKS', 0xFF80C0FF);
  }
  if (_worldHasAffix(world, 'swarm')) {
    banner('SWARM', 0xFFFFA040);
  }
  if (_worldHasAffix(world, 'tyrannical') && !reducedVfx) {
    banner('TYRANNICAL', 0xFFFF6060, life: 1.0);
  }
  // Remaining KEY affixes — brief chip each (skip ones already shouted).
  const shouted = {'fortified', 'swarm', 'tyrannical'};
  for (final affix in world.keystoneRunAffixes) {
    if (shouted.contains(affix)) continue;
    if (reducedVfx && affix != 'glass' && affix != 'no_flask') continue;
    banner(Keystone.label(affix).toUpperCase(), 0xFFC0D0E8, life: 1.0);
  }
  // Week cave tell once on the boss floor — not every trash floor.
  final bossFloor = world.enemies.any((e) => e.role == EnemyRole.boss);
  if (bossFloor && world.keystoneWeekDungeonId.isNotEmpty) {
    banner(
      EnemyFlavor.bossTell(world.keystoneWeekDungeonId),
      0xFFE8D090,
      life: 1.2,
    );
  }
}

/// One cave word when a room's pack is already on screen, before anyone walks in.
void shoutAwakePacks(SpatialWorld world, {required bool reducedVfx}) {
  final byChamber = <int, List<SpatialActor>>{};
  for (final enemy in world.enemies) {
    if (enemy.hp <= 0 || enemy.dormant) continue;
    if (enemy.role == EnemyRole.boss) continue;
    byChamber
        .putIfAbsent(enemy.chamberIndex, () => <SpatialActor>[])
        .add(enemy);
  }
  final flavor = _flavorId(world);
  for (final entry in byChamber.entries) {
    if (!world.packShoutedChambers.add(entry.key)) continue;
    final bodies = entry.value;
    if (bodies.isEmpty) continue;
    final counts = <EnemyArchetype, int>{};
    for (final body in bodies) {
      counts[body.archetype] = (counts[body.archetype] ?? 0) + 1;
    }
    var best = bodies.first.archetype;
    var bestN = 0;
    for (final c in counts.entries) {
      if (c.value > bestN) {
        best = c.key;
        bestN = c.value;
      }
    }
    final text = switch (best) {
      EnemyArchetype.swarm => EnemyFlavor.swarmTell(flavor),
      EnemyArchetype.brute => EnemyFlavor.bruteTell(flavor),
      EnemyArchetype.ranged => EnemyFlavor.rangedTell(flavor),
      EnemyArchetype.support => EnemyFlavor.supportTell(flavor),
      EnemyArchetype.glass => EnemyFlavor.glassTell(flavor),
      EnemyArchetype.tank => EnemyFlavor.tankHowlTell(flavor),
    };
    var x = 0.0;
    var y = 0.0;
    for (final body in bodies) {
      x += body.x;
      y += body.y;
    }
    x /= bodies.length;
    y /= bodies.length;
    SpatialCombat.spawnFloater(
      world,
      x: x,
      y: y - 0.55,
      text: text,
      argb: 0xFFFFC060,
      life: 1.35,
      priority: 3,
    );
    if (!reducedVfx && world.spawnPersistentVfx) {
      SpatialCombat.spawnRing(
        world,
        x: x,
        y: y,
        argb: 0x88FFC060,
        radius: 1.3,
        life: 0.45,
      );
    }
  }
}

/// Trash specials (heal / hex / cleave / fortify) plus one unique boss tell
/// per zone. Same [SpatialCombat.step] — not a second sim.
void tickEnemySpecials(
  SpatialWorld world,
  SpatialActor enemy,
  SpatialActor focus, {
  required math.Random rng,
  required bool reducedVfx,
}) {
  // Tank / boss: enrage under 40% HP.
  if ((enemy.archetype == EnemyArchetype.tank ||
          enemy.role == EnemyRole.boss) &&
      enemy.hp < enemy.effectiveMaxHp * 0.4 &&
      enemy.enrageTimer <= 0) {
    combatNoteAudioCue(world, 'enrage');
    enemy.enrageTimer = 5.0;
    if (!reducedVfx || world.spawnPersistentVfx) {
      SpatialCombat.spawnFloater(
        world,
      onActor: enemy,
      creditActor: enemy,
        x: enemy.x,
        y: enemy.y - 0.45,
        text: 'ENRAGE',
        argb: 0xFFFF4040,
        life: 0.9,
        priority: 2,
      );
      if (world.spawnPersistentVfx) {
        SpatialCombat.spawnRing(
          world,
          x: enemy.x,
          y: enemy.y,
          argb: 0xAAFF4040,
          radius: 1.1,
          life: 0.55,
        );
      }
    }
  }

  if (enemy.role == EnemyRole.boss) {
    _tickBossKit(world, enemy, focus, rng: rng, reducedVfx: reducedVfx);
    return;
  }

  if (enemy.bossEcho) {
    _tickBossKit(world, enemy, focus, rng: rng, reducedVfx: reducedVfx);
    return;
  }

  if (enemy.specialCd > 0) return;
  if (enemy.telegraphTimer > 0) return;
  if (enemy.telegraphSlam) {
    enemy.telegraphSlam = false;
    if (enemy.archetype == EnemyArchetype.brute) {
      _resolveBruteCrash(
        world,
        enemy,
        flavor: _flavorId(world),
        rng: rng,
        reducedVfx: reducedVfx,
      );
    } else if (enemy.archetype == EnemyArchetype.swarm) {
      _resolveSwarmPile(world, enemy, rng: rng, reducedVfx: reducedVfx);
    }
    return;
  }

  final flavor = _flavorId(world);

  if (enemy.archetype == EnemyArchetype.support) {
    _tickSupportSpecial(
      world,
      enemy,
      focus,
      flavor: flavor,
      rng: rng,
      reducedVfx: reducedVfx,
    );
  } else if (enemy.archetype == EnemyArchetype.ranged) {
    _tickRangedSpecial(
      world,
      enemy,
      focus,
      flavor: flavor,
      rng: rng,
      reducedVfx: reducedVfx,
    );
  } else if (enemy.archetype == EnemyArchetype.brute) {
    if (_meleeTellInRange(world, enemy, eliteRadius: 2.6, trashRadius: 2.15)) {
      _armMeleeTell(
        world,
        enemy,
        text: EnemyFlavor.bruteTell(flavor),
        argb: 0xFFFF8040,
        reducedVfx: reducedVfx,
      );
    }
  } else if (enemy.role == EnemyRole.elite &&
      enemy.archetype == EnemyArchetype.tank &&
      enemy.hp >= enemy.effectiveMaxHp * 0.55) {
    var buffed = false;
    for (final ally in world.enemies) {
      if (!ally.isAlive || ally.dormant) continue;
      if (SpatialCombat.actorDist(enemy, ally) > 3.4) continue;
      ally.enrageTimer = math.max(
        ally.enrageTimer,
        world.afkAssist ? 2.2 : 3.0,
      );
      buffed = true;
    }
    if (buffed) {
      combatNoteAudioCue(world, 'enrage');
      enemy.specialCd = world.afkAssist ? 8.5 : 7.5;
      if (!reducedVfx || world.spawnPersistentVfx) {
        SpatialCombat.spawnFloater(
          world,
      onActor: enemy,
      creditActor: enemy,
          x: enemy.x,
          y: enemy.y - 0.4,
          text: EnemyFlavor.tankHowlTell(flavor),
          argb: 0xFFFF7060,
          life: 0.75,
          priority: reducedVfx ? 2 : 0,
        );
        if (world.spawnPersistentVfx) {
          SpatialCombat.spawnRing(
            world,
            x: enemy.x,
            y: enemy.y,
            argb: 0x88FF7060,
            radius: 1.35,
            life: 0.45,
          );
        }
      }
    }
  } else if (enemy.archetype == EnemyArchetype.tank &&
      enemy.hp <
          enemy.effectiveMaxHp *
              (_worldHasAffix(world, 'fortified') ? 0.70 : 0.55) &&
      enemy.bonusMaxHp <= 0) {
    final fortified = _worldHasAffix(world, 'fortified');
    enemy.bonusMaxHp = math.max(
      20,
      (enemy.maxHp * (fortified ? 0.22 : 0.15)).round(),
    );
    enemy.hp = math.min(enemy.effectiveMaxHp, enemy.hp + enemy.bonusMaxHp);
    enemy.specialCd = 8.0;
    if (!reducedVfx || world.spawnPersistentVfx) {
      SpatialCombat.spawnFloater(
        world,
      onActor: enemy,
      creditActor: enemy,
        x: enemy.x,
        y: enemy.y - 0.4,
        text: EnemyFlavor.tankFortifyTell(flavor),
        argb: 0xFF80C0FF,
        life: 0.7,
        priority: reducedVfx ? 2 : 0,
      );
      if (world.spawnPersistentVfx) {
        SpatialCombat.spawnRing(
          world,
          x: enemy.x,
          y: enemy.y,
          argb: 0xAA80C0FF,
          radius: 1.0,
          life: 0.5,
        );
      }
    }
  } else if (enemy.archetype == EnemyArchetype.swarm) {
    if (_meleeTellInRange(world, enemy, eliteRadius: 1.85, trashRadius: 1.85)) {
      _armMeleeTell(
        world,
        enemy,
        text: EnemyFlavor.swarmTell(flavor),
        argb: 0xFFFFA060,
        reducedVfx: reducedVfx,
      );
    }
  } else if (enemy.archetype == EnemyArchetype.glass &&
      focus.hp < focus.effectiveMaxHp * 0.35 &&
      SpatialCombat.actorDist(enemy, focus) <= 4.2 &&
      SpatialCombat.canShoot(world, enemy.x, enemy.y, focus.x, focus.y)) {
    var chip = math.max(2, (enemy.effectiveAttack * 0.55).round());
    if (world.afkAssist) chip = math.max(1, (chip * 0.4).round());
    SpatialCombat.applyHeroIncomingDamage(
      world,
      focus,
      chip,
      reducedVfx: reducedVfx,
      rng: rng,
      isMelee: SpatialCombat.actorDist(enemy, focus) <= 2.2,
    );
    enemy.specialCd = world.afkAssist ? 6.5 : 5.8;
    if (!reducedVfx || world.spawnPersistentVfx) {
      SpatialCombat.spawnFloater(
        world,
        x: focus.x,
        y: focus.y - 0.5,
        text: EnemyFlavor.glassTell(flavor),
        argb: 0xFFE8F0FF,
        life: 0.75,
        priority: reducedVfx ? 2 : 0,
      );
      if (world.spawnPersistentVfx) {
        SpatialCombat.spawnBurst(
          world,
          x: focus.x,
          y: focus.y,
          argb: 0xFFD0E8FF,
          radius: 0.7,
          kind: SpatialBurstKind.slash,
          life: 0.32,
        );
      }
    }
  }
}

bool _meleeTellInRange(
  SpatialWorld world,
  SpatialActor enemy, {
  required double eliteRadius,
  required double trashRadius,
}) {
  final elite = enemy.role == EnemyRole.elite || enemy.role == EnemyRole.boss;
  final radius = elite ? eliteRadius : trashRadius;
  for (final h in world.heroes) {
    if (!h.isAlive) continue;
    if (SpatialCombat.actorDist(enemy, h) <= radius) return true;
  }
  return false;
}

/// Cave word first, chip when the timer ends. Same damage as the old instant hit.
void _armMeleeTell(
  SpatialWorld world,
  SpatialActor enemy, {
  required String text,
  required int argb,
  required bool reducedVfx,
}) {
  combatNoteAudioCue(world, 'boss_tell');
  enemy.telegraphTimer = world.afkAssist ? 0.32 : 0.72;
  enemy.telegraphSlam = true;
  if (!reducedVfx || world.spawnPersistentVfx) {
    SpatialCombat.spawnFloater(
      world,
      onActor: enemy,
      creditActor: enemy,
      x: enemy.x,
      y: enemy.y - 0.4,
      text: text,
      argb: argb,
      life: 0.95,
      priority: 3,
    );
    if (world.spawnPersistentVfx) {
      SpatialCombat.spawnRing(
        world,
        x: enemy.x,
        y: enemy.y,
        argb: argb & 0x00FFFFFF | 0x88000000,
        radius: 1.15,
        life: 0.4,
      );
    }
  }
}

void _resolveBruteCrash(
  SpatialWorld world,
  SpatialActor enemy, {
  required String flavor,
  required math.Random rng,
  required bool reducedVfx,
}) {
  final elite = enemy.role == EnemyRole.elite || enemy.role == EnemyRole.boss;
  final radius = elite ? 2.6 : 2.15;
  var hit = false;
  for (final h in world.heroes) {
    if (!h.isAlive) continue;
    if (SpatialCombat.actorDist(enemy, h) > radius) continue;
    if (!SpatialCombat.canShoot(world, enemy.x, enemy.y, h.x, h.y)) continue;
    var chip = math.max(
      elite ? 2 : 1,
      (enemy.effectiveAttack * (elite ? 0.35 : 0.22)).round(),
    );
    if (world.afkAssist) chip = math.max(1, (chip * 0.4).round());
    SpatialCombat.applyHeroIncomingDamage(
      world,
      h,
      chip,
      reducedVfx: reducedVfx,
      rng: rng,
      isMelee: true,
    );
    hit = true;
  }
  enemy.specialCd = hit
      ? (world.afkAssist ? (elite ? 7.0 : 6.2) : (elite ? 6.5 : 5.6))
      : 1.2;
  if (hit && world.spawnPersistentVfx) {
    final sandy = flavor == 'sandy';
    SpatialCombat.spawnBurst(
      world,
      x: enemy.x,
      y: enemy.y,
      argb: sandy ? 0xFFC8A070 : 0xFFFF8040,
      radius: 1.2,
      kind: sandy ? SpatialBurstKind.shards : SpatialBurstKind.slash,
      angle: 0,
      life: 0.38,
    );
  }
}

void _resolveSwarmPile(
  SpatialWorld world,
  SpatialActor enemy, {
  required math.Random rng,
  required bool reducedVfx,
}) {
  var hit = false;
  for (final h in world.heroes) {
    if (!h.isAlive) continue;
    if (SpatialCombat.actorDist(enemy, h) > 1.85) continue;
    var chip = math.max(1, (enemy.effectiveAttack * 0.22).round());
    if (world.afkAssist) chip = math.max(1, (chip * 0.4).round());
    SpatialCombat.applyHeroIncomingDamage(
      world,
      h,
      chip,
      reducedVfx: reducedVfx,
      rng: rng,
      isMelee: true,
    );
    hit = true;
  }
  enemy.specialCd = hit ? (world.afkAssist ? 5.5 : 4.8) : 1.2;
  if (hit && world.spawnPersistentVfx) {
    SpatialCombat.spawnRing(
      world,
      x: enemy.x,
      y: enemy.y,
      argb: 0x88FFA060,
      radius: 1.15,
      life: 0.4,
    );
  }
}

void _tickSupportSpecial(
  SpatialWorld world,
  SpatialActor enemy,
  SpatialActor focus, {
  required String flavor,
  required math.Random rng,
  required bool reducedVfx,
}) {
  final job = EnemyFlavor.supportJob(flavor);
  SpatialActor? lowest;
  for (final ally in world.enemies) {
    if (!ally.isAlive || ally.dormant) continue;
    if (SpatialCombat.actorDist(enemy, ally) > 5.0) continue;
    if (lowest == null ||
        ally.hp / ally.effectiveMaxHp < lowest.hp / lowest.effectiveMaxHp) {
      lowest = ally;
    }
  }

  if (job == SupportJob.totem) {
    var buffed = false;
    for (final ally in world.enemies) {
      if (!ally.isAlive || ally.dormant) continue;
      if (SpatialCombat.actorDist(enemy, ally) > 5.0) continue;
      ally.enrageTimer = math.max(
        ally.enrageTimer,
        world.afkAssist ? 2.0 : 2.6,
      );
      buffed = true;
    }
    if (!buffed) return;
    combatNoteAudioCue(world, 'enrage');
    enemy.specialCd = world.afkAssist ? 6.0 : 5.0;
    _supportTellAt(world, enemy, flavor: flavor, reducedVfx: reducedVfx);
    return;
  }

  if (job == SupportJob.drain) {
    if (SpatialCombat.actorDist(enemy, focus) > 5.5) return;
    if (!SpatialCombat.canShoot(world, enemy.x, enemy.y, focus.x, focus.y)) {
      return;
    }
    var chip = math.max(1, (enemy.effectiveAttack * 0.18).round());
    if (world.afkAssist) chip = math.max(1, (chip * 0.4).round());
    SpatialCombat.applyHeroIncomingDamage(
      world,
      focus,
      chip,
      reducedVfx: reducedVfx,
      rng: rng,
      isMelee: false,
    );
    final healMul = world.afkAssist ? 0.4 : 1.0;
    final heal = math.max(6, (enemy.attack * 1.0 * healMul).round());
    final target = lowest ?? enemy;
    target.hp = math.min(target.effectiveMaxHp, target.hp + heal);
    enemy.specialCd = world.afkAssist ? 6.0 : 5.0;
    _supportTellAt(world, target, flavor: flavor, reducedVfx: reducedVfx);
    return;
  }

  if (lowest == null || lowest.hp >= lowest.effectiveMaxHp) return;
  final healMul = world.afkAssist ? 0.4 : 1.0;
  final heal = math.max(8, (enemy.attack * 1.4 * healMul).round());
  lowest.hp = math.min(lowest.effectiveMaxHp, lowest.hp + heal);
  enemy.specialCd = world.afkAssist ? 6.0 : 5.0;
  _supportTellAt(world, lowest, flavor: flavor, reducedVfx: reducedVfx);
}

void _supportTellAt(
  SpatialWorld world,
  SpatialActor at, {
  required String flavor,
  required bool reducedVfx,
}) {
  if (!reducedVfx || world.spawnPersistentVfx) {
    SpatialCombat.spawnFloater(
      world,
      x: at.x,
      y: at.y - 0.35,
      text: EnemyFlavor.supportTell(flavor),
      argb: SpatialCombat.floaterTell,
      life: 0.7,
      priority: reducedVfx ? 2 : 0,
    );
    if (world.spawnPersistentVfx) {
      SpatialCombat.spawnBurst(
        world,
        x: at.x,
        y: at.y,
        argb: 0xFF60E080,
        radius: 0.65,
        kind: SpatialBurstKind.cross,
        life: 0.35,
      );
    }
  }
}

void _tickRangedSpecial(
  SpatialWorld world,
  SpatialActor enemy,
  SpatialActor focus, {
  required String flavor,
  required math.Random rng,
  required bool reducedVfx,
}) {
  if (SpatialCombat.actorDist(enemy, focus) > 5.5) return;
  if (!SpatialCombat.canShoot(world, enemy.x, enemy.y, focus.x, focus.y)) {
    return;
  }
  switch (EnemyFlavor.rangedJob(flavor)) {
    case RangedJob.root:
      focus.rootTimer = math.max(focus.rootTimer, 1.55);
    case RangedJob.chill:
      focus.attackSlowTimer = math.max(focus.attackSlowTimer, 3.0);
    case RangedJob.jolt:
      var chip = math.max(1, (enemy.effectiveAttack * 0.18).round());
      if (world.afkAssist) chip = math.max(1, (chip * 0.4).round());
      SpatialCombat.applyHeroIncomingDamage(
        world,
        focus,
        chip,
        reducedVfx: reducedVfx,
        rng: rng,
        isMelee: false,
      );
      focus.attackSlowTimer = math.max(focus.attackSlowTimer, 1.4);
    case RangedJob.hex:
      focus.attackSlowTimer = math.max(focus.attackSlowTimer, 1.4);
      focus.demoShoutTimer = math.max(focus.demoShoutTimer, 2.0);
    case RangedJob.slow:
      focus.attackSlowTimer = math.max(focus.attackSlowTimer, 2.2);
  }
  enemy.specialCd = 6.0;
  if (!reducedVfx || world.spawnPersistentVfx) {
    SpatialCombat.spawnFloater(
      world,
      x: focus.x,
      y: focus.y - 0.5,
      text: EnemyFlavor.rangedTell(flavor),
      argb: 0xFFB060FF,
      life: 0.75,
      priority: reducedVfx ? 2 : 0,
    );
    if (world.spawnPersistentVfx) {
      SpatialCombat.spawnRing(
        world,
        x: focus.x,
        y: focus.y,
        argb: 0x88B060FF,
        radius: 0.85,
        life: 0.45,
      );
      SpatialCombat.spawnBurst(
        world,
        x: focus.x,
        y: focus.y,
        argb: 0xFFB060E0,
        radius: 0.5,
        kind: SpatialBurstKind.skull,
        life: 0.32,
      );
    }
  }
}

void _tickBossKit(
  SpatialWorld world,
  SpatialActor enemy,
  SpatialActor focus, {
  required math.Random rng,
  required bool reducedVfx,
}) {
  if (world.inWorldBoss) {
    _tickAshenBossKit(world, enemy, focus, rng: rng, reducedVfx: reducedVfx);
    return;
  }

  if (enemy.telegraphTimer > 0) return;

  if (enemy.telegraphSlam) {
    enemy.telegraphSlam = false;
    _resolveBossTelegraph(
      world,
      enemy,
      focus,
      rng: rng,
      reducedVfx: reducedVfx,
    );
    return;
  }

  if (enemy.specialCd > 0) return;

  final id = _bossFlavorId(world);
  switch (id) {
    case 'brass':
    case 'sandy':
    case 'grove':
    case 'storm':
    case 'veil':
    case 'hell':
    case 'crystal':
    case 'tide':
    case 'ember':
    case 'fen':
    case 'underworld':
    case 'goblin':
    case 'king':
    case 'dead':
    case 'rime':
      _armBossTelegraph(world, enemy, reducedVfx: reducedVfx);
      return;
    default:
      _bossPulseLike(
        world,
        enemy,
        radius: 3.4,
        atkMul: 0.55,
        text: 'PULSE',
        argb: 0xFFFF5050,
        rng: rng,
        reducedVfx: reducedVfx,
      );
  }
}

void _armBossTelegraph(
  SpatialWorld world,
  SpatialActor enemy, {
  required bool reducedVfx,
}) {
  combatNoteAudioCue(world, 'boss_tell');
  enemy.telegraphTimer = 1.55;
  enemy.telegraphSlam = true;
  _bossTell(
    world,
    enemy,
    text: EnemyFlavor.bossTell(_bossFlavorId(world)),
    argb: 0xFFFFC060,
    radius: 1.2,
    reducedVfx: reducedVfx,
  );
}

void _applyRecordedBossTell(
  SpatialWorld world,
  SpatialActor enemy,
  SpatialActor focus,
  BossTellDef def, {
  required String id,
  required math.Random rng,
  required bool reducedVfx,
}) {
  final targets = <SpatialActor>[];
  switch (def.shape) {
    case BossTellShape.focus:
      if (def.maxRange > 0 &&
          SpatialCombat.actorDist(enemy, focus) > def.maxRange) {
        enemy.specialCd = 1.2;
        return;
      }
      targets.add(focus);
    case BossTellShape.radius:
      for (final h in world.heroes) {
        if (!h.isAlive) continue;
        if (SpatialCombat.actorDist(enemy, h) > def.radius) continue;
        targets.add(h);
      }
    case BossTellShape.party:
      for (final h in world.heroes) {
        if (!h.isAlive) continue;
        targets.add(h);
      }
  }
  if (targets.isEmpty) {
    enemy.specialCd = 1.2;
    return;
  }
  for (final h in targets) {
    if (def.atkMul > 0) {
      _bossChipHero(
        world,
        enemy,
        h,
        atkMul: def.atkMul,
        rng: rng,
        reducedVfx: reducedVfx,
        isMelee: def.meleeChip,
      );
    }
    if (def.slowSeconds > 0) {
      // King, live only: a hero within 1.6 answers the decree and skips
      // the slow. Away keeps the old party slow so every cave's catch-up
      // stays on the previous numbers. The tell stays DECREE.
      final answered =
          world.roleCover &&
          id == 'king' &&
          SpatialCombat.actorDist(enemy, h) <= 1.6;
      if (!answered) {
        h.attackSlowTimer = math.max(h.attackSlowTimer, def.slowSeconds);
      }
    }
    if (def.rootSeconds > 0) {
      h.rootTimer = math.max(h.rootTimer, def.rootSeconds);
    }
    if (def.shoutSeconds > 0) {
      h.demoShoutTimer = math.max(h.demoShoutTimer, def.shoutSeconds);
    }
  }
  final base = world.afkAssist ? def.cdAfk : def.cdLive;
  enemy.specialCd = def.scaleCooldown ? _bossCooldownSec(world, base) : base;
  _bossTell(
    world,
    enemy,
    text: EnemyFlavor.bossTell(id),
    argb: def.argb,
    radius: def.ringRadius,
    reducedVfx: reducedVfx,
    at: def.tellOnFocus ? focus : null,
  );
}

void _resolveBossTelegraph(
  SpatialWorld world,
  SpatialActor enemy,
  SpatialActor focus, {
  required math.Random rng,
  required bool reducedVfx,
}) {
  final id = _bossFlavorId(world);
  final recorded = BossTells.forId(id);
  if (recorded != null) {
    _applyRecordedBossTell(
      world,
      enemy,
      focus,
      recorded,
      id: id,
      rng: rng,
      reducedVfx: reducedVfx,
    );
    return;
  }
  switch (id) {
    case 'sandy':
      _sandyBossSlam(world, enemy, rng: rng, reducedVfx: reducedVfx);
      return;
    case 'storm':
      _bossChipHero(
        world,
        enemy,
        focus,
        atkMul: 0.5,
        rng: rng,
        reducedVfx: reducedVfx,
        isMelee: false,
      );
      SpatialActor? second;
      var best = 99.0;
      for (final h in world.heroes) {
        if (!h.isAlive || h.id == focus.id) continue;
        final d = SpatialCombat.actorDist(focus, h);
        if (d < best && d < 3.2) {
          best = d;
          second = h;
        }
      }
      if (second != null) {
        _bossChipHero(
          world,
          enemy,
          second,
          atkMul: 0.35,
          rng: rng,
          reducedVfx: reducedVfx,
          isMelee: false,
        );
      }
      enemy.specialCd = world.afkAssist ? 8.0 : 7.0;
      _bossTell(
        world,
        enemy,
        text: EnemyFlavor.bossTell(id),
        argb: 0xFF90D0FF,
        radius: 1.1,
        reducedVfx: reducedVfx,
        at: focus,
      );
      return;
    case 'crystal':
      final gScale = world.inGauntlet ? _gauntletBossScale(world) : 1.0;
      _bossPulseLike(
        world,
        enemy,
        radius: 5.5 * gScale,
        atkMul: 0.4 * math.min(gScale, 1.35),
        text: EnemyFlavor.bossTell(id),
        argb: 0xFF80D8FF,
        rng: rng,
        reducedVfx: reducedVfx,
        isMelee: false,
      );
      return;
    case 'goblin':
      _bossRally(world, enemy, focus: focus, reducedVfx: reducedVfx);
      return;
    case 'dead':
      final healMul = world.afkAssist ? 0.4 : 1.0;
      final heal = math.max(
        12,
        (enemy.effectiveMaxHp * 0.08 * healMul).round(),
      );
      enemy.hp = math.min(enemy.effectiveMaxHp, enemy.hp + heal);
      enemy.specialCd = world.afkAssist ? 10.0 : 9.0;
      _bossTell(
        world,
        enemy,
        text: EnemyFlavor.bossTell(id),
        argb: 0xFFC0C0D8,
        radius: 1.2,
        reducedVfx: reducedVfx,
      );
      return;
    default:
      final slammed = _bossChipInRadius(
        world,
        enemy,
        radius: 2.8,
        atkMul: 0.8,
        rng: rng,
        reducedVfx: reducedVfx,
      );
      enemy.specialCd = _bossCooldownSec(world, world.afkAssist ? 9.0 : 8.0);
      if (slammed) {
        _bossTell(
          world,
          enemy,
          text: EnemyFlavor.bossTell(_bossFlavorId(world)),
          argb: 0xFFFFB040,
          radius: 1.5,
          reducedVfx: reducedVfx,
        );
      }
  }
}

/// Sandy SLAM. A tank standing in the ring takes a lighter chip (cover).
/// Everyone else in the ring takes the full chip. A party with no tank
/// still clears; they just do not get the cover.
void debugSandySlamForTest(SpatialWorld world, SpatialActor enemy) {
  _sandyBossSlam(world, enemy, rng: math.Random(1), reducedVfx: true);
}

void debugGoblinRallyForTest(
  SpatialWorld world,
  SpatialActor enemy, {
  SpatialActor? focus,
}) {
  SpatialActor? marked = focus;
  if (marked == null) {
    for (final h in world.heroes) {
      if (h.isAlive) {
        marked = h;
        break;
      }
    }
  }
  if (marked == null) return;
  _bossRally(world, enemy, focus: marked, reducedVfx: true);
}

void debugBossTelegraphForTest(SpatialWorld world, SpatialActor enemy) {
  SpatialActor? focus;
  for (final h in world.heroes) {
    if (h.isAlive) {
      focus = h;
      break;
    }
  }
  if (focus == null) return;
  _resolveBossTelegraph(
    world,
    enemy,
    focus,
    rng: math.Random(1),
    reducedVfx: true,
  );
}

bool _sandyCoverChip(
  SpatialWorld world,
  SpatialActor enemy, {
  required double radius,
  required math.Random rng,
  required bool reducedVfx,
}) {
  // Nearest tank inside the ring, by distance. Not the aggro anchor:
  // that one is the nearest tank with a clear shot.
  SpatialActor? cover;
  var coverD = double.infinity;
  for (final h in world.heroes) {
    if (!h.isAlive || !actorIsTank(h)) continue;
    final d = SpatialCombat.actorDist(enemy, h);
    if (d <= radius && d < coverD) {
      coverD = d;
      cover = h;
    }
  }
  var hit = false;
  for (final h in world.heroes) {
    if (!h.isAlive) continue;
    if (SpatialCombat.actorDist(enemy, h) > radius) continue;
    if (!SpatialCombat.canShoot(world, enemy.x, enemy.y, h.x, h.y)) continue;
    _bossChipHero(
      world,
      enemy,
      h,
      atkMul: cover != null && h.id == cover.id ? 0.32 : 0.65,
      rng: rng,
      reducedVfx: reducedVfx,
    );
    hit = true;
  }
  return hit;
}

void _sandyBossSlam(
  SpatialWorld world,
  SpatialActor enemy, {
  required math.Random rng,
  required bool reducedVfx,
}) {
  const radius = 2.8;
  final hit = world.afkAssist
      ? _bossChipInRadius(
          world,
          enemy,
          radius: radius,
          atkMul: 0.65,
          rng: rng,
          reducedVfx: reducedVfx,
        )
      : _sandyCoverChip(
          world,
          enemy,
          radius: radius,
          rng: rng,
          reducedVfx: reducedVfx,
        );
  if (!hit) {
    enemy.specialCd = 1.2;
    return;
  }
  _knockHeroesFrom(world, enemy, radius: radius, dist: 1.55);
  enemy.specialCd = _bossCooldownSec(world, world.afkAssist ? 9.0 : 8.0);
  if (!reducedVfx || world.spawnPersistentVfx) {
    SpatialCombat.spawnBurst(
      world,
      x: enemy.x,
      y: enemy.y,
      argb: 0xFFC8A070,
      radius: 1.7,
      kind: SpatialBurstKind.shards,
      life: 0.42,
    );
  }
  _bossTell(
    world,
    enemy,
    text: EnemyFlavor.bossTell('sandy'),
    argb: 0xFFC8A070,
    radius: 1.35,
    reducedVfx: reducedVfx,
  );
}

void _knockHeroesFrom(
  SpatialWorld world,
  SpatialActor from, {
  required double radius,
  required double dist,
}) {
  for (final h in world.heroes) {
    if (!h.isAlive) continue;
    if (SpatialCombat.actorDist(from, h) > radius) continue;
    var dx = h.x - from.x;
    var dy = h.y - from.y;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len < 0.08) {
      dx = 0.25;
      dy = -1.0;
    } else {
      dx /= len;
      dy /= len;
    }
    final snapped = SpatialCombat.snapToWalkable(
      world.map,
      world.openGateIds,
      h.x + dx * dist,
      h.y + dy * dist,
    );
    h.x = snapped.$1;
    h.y = snapped.$2;
    h.attackSlowTimer = math.max(h.attackSlowTimer, 1.05);
  }
}

void _bossPulseLike(
  SpatialWorld world,
  SpatialActor enemy, {
  required double radius,
  required double atkMul,
  required String text,
  required int argb,
  required math.Random rng,
  required bool reducedVfx,
  bool isMelee = true,
}) {
  final hit = _bossChipInRadius(
    world,
    enemy,
    radius: radius,
    atkMul: atkMul,
    rng: rng,
    reducedVfx: reducedVfx,
    isMelee: isMelee,
  );
  if (hit) {
    enemy.specialCd = _bossCooldownSec(world, world.afkAssist ? 9.0 : 8.0);
    _bossTell(
      world,
      enemy,
      text: text,
      argb: argb,
      radius: math.max(1.2, radius * 0.45),
      reducedVfx: reducedVfx,
    );
  } else {
    enemy.specialCd = 1.2;
  }
}

/// Ashen Crown — week telegraph, then smash (same word) or focus slow.
void _tickAshenBossKit(
  SpatialWorld world,
  SpatialActor enemy,
  SpatialActor focus, {
  required math.Random rng,
  required bool reducedVfx,
}) {
  if (enemy.telegraphTimer > 0) return;

  final kit = AshenCrown.kitByDungeonId(world.dungeonId);

  if (enemy.telegraphSlam) {
    enemy.telegraphSlam = false;
    _bossChipInRadius(
      world,
      enemy,
      radius: 3.2,
      atkMul: 0.78,
      rng: rng,
      reducedVfx: reducedVfx,
    );
    enemy.specialCd = _bossCooldownSec(world, world.afkAssist ? 6.5 : 5.5);
    // Re-shout the week telegraph (PATH bosses re-show their tell) — not SLAM.
    _bossTell(
      world,
      enemy,
      text: kit.telegraph,
      argb: 0xFFFFB040,
      radius: 1.6,
      reducedVfx: reducedVfx,
    );
    return;
  }

  if (enemy.specialCd > 0) return;

  final far = SpatialCombat.actorDist(enemy, focus) > 5.0;
  if (far || rng.nextDouble() < 0.42) {
    combatNoteAudioCue(world, 'boss_tell');
    enemy.telegraphTimer = 1.5;
    enemy.telegraphSlam = true;
    _bossTell(
      world,
      enemy,
      text: kit.telegraph,
      argb: 0xFFFF9040,
      radius: 1.35,
      reducedVfx: reducedVfx,
    );
    return;
  }

  _bossChipHero(
    world,
    enemy,
    focus,
    atkMul: 0.52,
    rng: rng,
    reducedVfx: reducedVfx,
    isMelee: false,
  );
  focus.attackSlowTimer = math.max(focus.attackSlowTimer, 3.5);
  enemy.specialCd = _bossCooldownSec(world, world.afkAssist ? 7.5 : 6.5);
  // Focus chip always slows — shout the honest CC word.
  _bossTell(
    world,
    enemy,
    text: 'SLOW',
    argb: 0xFFFF7030,
    radius: 1.0,
    reducedVfx: reducedVfx,
    at: focus,
  );
}

bool _bossChipInRadius(
  SpatialWorld world,
  SpatialActor enemy, {
  required double radius,
  required double atkMul,
  required math.Random rng,
  required bool reducedVfx,
  bool isMelee = true,
}) {
  var hit = false;
  for (final h in world.heroes) {
    if (!h.isAlive) continue;
    if (SpatialCombat.actorDist(enemy, h) > radius) continue;
    if (!SpatialCombat.canShoot(world, enemy.x, enemy.y, h.x, h.y)) continue;
    _bossChipHero(
      world,
      enemy,
      h,
      atkMul: atkMul,
      rng: rng,
      reducedVfx: reducedVfx,
      isMelee: isMelee,
    );
    hit = true;
  }
  return hit;
}

void _bossChipHero(
  SpatialWorld world,
  SpatialActor enemy,
  SpatialActor hero, {
  required double atkMul,
  required math.Random rng,
  required bool reducedVfx,
  bool isMelee = true,
}) {
  var chip = math.max(2, (enemy.effectiveAttack * atkMul).round());
  if (world.afkAssist) chip = math.max(1, (chip * 0.35).round());
  SpatialCombat.applyHeroIncomingDamage(
    world,
    hero,
    chip,
    reducedVfx: reducedVfx,
    rng: rng,
    isMelee: isMelee,
  );
}

void _bossRally(
  SpatialWorld world,
  SpatialActor enemy, {
  required SpatialActor focus,
  required bool reducedVfx,
}) {
  final healMul = world.afkAssist ? 0.4 : 1.0;
  var heal = math.max(8, (enemy.attack * 0.9 * healMul).round());
  // Live only. Away keeps the old heal on every cave, not just Sandy.
  // The marked hero can step past 3.4 and the chant misses the adds.
  // Standing in keeps HEAL. Any hero can be the mark.
  final slipped =
      world.roleCover && SpatialCombat.actorDist(enemy, focus) > 3.4;
  if (slipped) heal = 0;
  var any = false;
  for (final ally in world.enemies) {
    if (!ally.isAlive || ally.dormant) continue;
    if (ally.id == enemy.id) continue;
    if (SpatialCombat.actorDist(enemy, ally) > 5.0) continue;
    ally.hp = math.min(ally.effectiveMaxHp, ally.hp + heal);
    any = true;
  }
  if (!any && !slipped) {
    enemy.hp = math.min(enemy.effectiveMaxHp, enemy.hp + heal);
  }
  enemy.specialCd = world.afkAssist ? 8.0 : 7.0;
  _bossTell(
    world,
    enemy,
    text: slipped ? 'SLIP' : EnemyFlavor.bossTell('goblin'),
    argb: 0xFFE0B040,
    radius: 1.3,
    reducedVfx: reducedVfx,
    at: slipped ? focus : null,
  );
}

void _bossTell(
  SpatialWorld world,
  SpatialActor enemy, {
  required String text,
  required int argb,
  required double radius,
  required bool reducedVfx,
  SpatialActor? at,
}) {
  final keepRing = world.spawnPersistentVfx || world.afkAssist;
  if (reducedVfx && !keepRing) {
    SpatialCombat.spawnFloater(
      world,
      x: (at ?? enemy).x,
      y: (at ?? enemy).y - 0.55,
      text: text,
      argb: argb,
      life: 0.85,
      priority: 2,
    );
    return;
  }
  if (!reducedVfx || keepRing) {
    if (!reducedVfx) {
      SpatialCombat.spawnBurst(
        world,
        x: enemy.x,
        y: enemy.y,
        argb: argb,
        radius: radius,
        kind: SpatialBurstKind.ring,
        life: 0.45,
      );
    }
    if (keepRing) {
      SpatialCombat.spawnRing(
        world,
        x: enemy.x,
        y: enemy.y,
        argb: argb,
        radius: radius + 0.15,
        life: world.afkAssist ? 0.4 : 0.55,
      );
    }
    SpatialCombat.spawnFloater(
      world,
      x: (at ?? enemy).x,
      y: (at ?? enemy).y - 0.55,
      text: text,
      argb: argb,
      life: 0.85,
      priority: 2,
    );
  }
}

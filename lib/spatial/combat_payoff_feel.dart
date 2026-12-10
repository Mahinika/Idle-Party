part of 'spatial_combat.dart';

/// Crit hit-stop, overkill, and fast-kill shouts. Presentation only.
abstract final class CombatPayoffFeel {
  static void tickChain(SpatialWorld world, double dt) {
    if (world.fastKillChainSec <= 0) return;
    world.fastKillChainSec = math.max(0, world.fastKillChainSec - dt);
    if (world.fastKillChainSec <= 0) {
      world.fastKillCount = 0;
    }
  }

  static void onEnemyDamaged(
    SpatialWorld world,
    SpatialActor enemy, {
    required int hpBefore,
    required int dealt,
    required bool isCrit,
    int typicalDealt = 0,
  }) {
    if (dealt <= 0 || enemy.team != SpatialTeam.enemy) return;
    final killed = hpBefore > 0 && enemy.hp <= 0;

    if (killed &&
        hpBefore > 0 &&
        dealt >= (hpBefore * CombatPayoffLines.overkillDamageMul).ceil()) {
      _spawnShout(world, x: enemy.x, y: enemy.y, text: CombatPayoffLines.overkill);
    }

    if (!isCrit) return;

    final baseline = typicalDealt > 0
        ? typicalDealt
        : math.max(1, (dealt / 1.75).round());
    final oversized =
        dealt >= (baseline * CombatPayoffLines.oversizedCritMul).ceil();
    if (!killed && !oversized) return;
    if (world.calmFx) return;
    if (world.vfxQuality == VfxQuality.minimal) return;
    if (world.combatPace >= 2) return;

    world.pendingCritHitStopSec = math.max(
      world.pendingCritHitStopSec,
      CombatHitStop.critSeconds,
    );
  }

  static void onEnemyKilled(SpatialWorld world, SpatialActor enemy) {
    if (world.fastKillChainSec > 0) {
      world.fastKillCount += 1;
    } else {
      world.fastKillCount = 1;
    }
    world.fastKillChainSec = CombatPayoffLines.fastKillWindowSec;

    final label = switch (world.fastKillCount) {
      >= 4 => CombatPayoffLines.rampage,
      3 => CombatPayoffLines.triple,
      _ => null,
    };
    if (label == null) return;
    _spawnShout(world, x: enemy.x, y: enemy.y, text: label);
  }

  static void _spawnShout(
    SpatialWorld world, {
    required double x,
    required double y,
    required String text,
  }) {
    if (world.vfxQuality == VfxQuality.minimal) return;
    SpatialCombat.spawnFloater(
      world,
      x: x,
      y: y - 0.8,
      text: text,
      argb: SpatialCombat.payoffShoutArgb,
      life: 1.05,
      priority: 3,
    );
  }
}
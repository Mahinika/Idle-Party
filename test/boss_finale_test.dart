import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/boss_finale.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/models/vfx_quality.dart';
import 'package:idle_party/spatial/spatial_combat.dart';

void main() {
  test('slice slows only the slow-motion part of a frame', () {
    final full = BossFinale.slice(0.05, 0);
    expect(full.simDt, 0.05);
    expect(full.slowLeft, 0);

    final inside = BossFinale.slice(0.05, 0.9);
    expect(inside.simDt, closeTo(0.05 * BossFinale.slowScale, 1e-9));
    expect(inside.slowLeft, closeTo(0.85, 1e-9));

    final edge = BossFinale.slice(0.05, 0.02);
    expect(edge.simDt, closeTo(0.02 * BossFinale.slowScale + 0.03, 1e-9));
    expect(edge.slowLeft, 0);
  });

  test('same gate as the boss hit-stop', () {
    bool allow({
      int pace = 1,
      double scale = 1,
      VfxQuality vfx = VfxQuality.full,
      int steps = 1,
    }) => BossFinale.allow(
      pace: pace,
      debugScale: scale,
      vfx: vfx,
      steps: steps,
    );
    expect(allow(), isTrue);
    expect(allow(pace: 2), isFalse);
    expect(allow(scale: 4), isFalse);
    expect(allow(vfx: VfxQuality.minimal), isFalse);
    expect(allow(steps: 2), isFalse);
  });

  test('slow motion slows the fight clock and then ends', () {
    final state = GameLogic.createInitialState(now: DateTime(2026, 11, 28));
    final world = SpatialCombat.build(state);
    final t0 = world.combatElapsed;
    world.slowMoSec = BossFinale.slowSeconds;
    var real = 0.0;
    while (real < BossFinale.slowSeconds - 1e-9) {
      SpatialCombat.step(world, state, dt: 0.05);
      real += 0.05;
    }
    expect(world.slowMoSec, 0);
    expect(
      world.combatElapsed - t0,
      closeTo(BossFinale.slowSeconds * BossFinale.slowScale, 0.02),
    );
    final t1 = world.combatElapsed;
    SpatialCombat.step(world, state, dt: 0.05);
    expect(world.combatElapsed - t1, closeTo(0.05, 0.005));
  });

  test('gold rain is sparks over the boss, never loot', () {
    final state = GameLogic.createInitialState(now: DateTime(2026, 11, 28));
    final world = SpatialCombat.build(state);
    final loot = world.groundLoot.length;
    final before = world.bursts.length;
    SpatialCombat.spawnBossGoldRain(world, 5, 5);
    expect(world.bursts.length - before, BossFinale.coinCount);
    expect(world.groundLoot.length, loot);
    for (final b in world.bursts.skip(before)) {
      expect(b.y, lessThan(5));
      expect(b.vy, greaterThan(0));
    }
  });

  test('battery saver: no gold rain', () {
    final state = GameLogic.createInitialState(now: DateTime(2026, 11, 28));
    final world = SpatialCombat.build(state)..calmFx = true;
    final before = world.bursts.length;
    SpatialCombat.spawnBossGoldRain(world, 5, 5);
    expect(world.bursts.length, before);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/boss_hit_stop.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/models/vfx_quality.dart';
import 'package:idle_party/spatial/spatial_combat.dart';
import 'package:idle_party/ui/shell/combat_payoff_lines.dart';

void main() {
  test('crit hit-stop duration is about a tenth of a second', () {
    expect(CombatHitStop.critSeconds, closeTo(0.10, 0.02));
  });

  test('allowCrit skips battery saver and minimal VFX', () {
    expect(
      CombatHitStop.allowCrit(
        pace: 1,
        debugScale: 1,
        vfx: VfxQuality.full,
        steps: 1,
        batterySaver: true,
      ),
      isFalse,
    );
    expect(
      CombatHitStop.allowCrit(
        pace: 1,
        debugScale: 1,
        vfx: VfxQuality.minimal,
        steps: 1,
        batterySaver: false,
      ),
      isFalse,
    );
  });

  test('ordinary crit does not arm hit-stop; killing crit does', () {
    final state = GameLogic.createInitialState();
    final world = SpatialCombat.build(state);
    final enemy = world.enemies.first;
    enemy.hp = 80;
    enemy.maxHp = 80;

    SpatialCombat.hurtEnemy(world, enemy, 12, isCrit: true, typicalDealt: 10);
    expect(world.pendingCritHitStopSec, 0);

    enemy.hp = 40;
    SpatialCombat.hurtEnemy(world, enemy, 40, isCrit: true, typicalDealt: 22);
    expect(world.pendingCritHitStopSec, greaterThan(0));
  });

  test('overkill and triple-kill shouts spawn floaters', () {
    final state = GameLogic.createInitialState();
    final world = SpatialCombat.build(state);
  final enemy = world.enemies.first;

    enemy.hp = 10;
    enemy.maxHp = 50;
    SpatialCombat.hurtEnemy(world, enemy, 25);
    expect(
      world.floaters.any((f) => f.text == CombatPayoffLines.overkill),
      isTrue,
    );

    world.floaters.clear();
    world.fastKillChainSec = 2;
    world.fastKillCount = 2;
    CombatPayoffFeel.onEnemyKilled(world, enemy);
    expect(
      world.floaters.any((f) => f.text == CombatPayoffLines.triple),
      isTrue,
    );
  });
}
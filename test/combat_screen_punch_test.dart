import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/combat_screen_punch.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_storage.dart';
import 'package:idle_party/models/vfx_quality.dart';
import 'package:idle_party/spatial/combat_floater_layout.dart';
import 'package:idle_party/spatial/spatial_combat.dart';

void main() {
  test('big-hit threshold matches fewer-mode loud numbers', () {
    final cap = CombatFloaterLayout.bigHitDamageThreshold(targetMaxHp: 500);
    expect(
      CombatFloaterLayout.qualifiesForScreenPunch(cap, targetMaxHp: 500),
      isFalse,
    );
    expect(
      CombatFloaterLayout.qualifiesForScreenPunch(cap + 1, targetMaxHp: 500),
      isTrue,
    );
    expect(
      CombatFloaterLayout.bigHitDamageThreshold(targetMaxHp: 500),
      greaterThan(CombatFloaterLayout.fewerAbsoluteCap),
    );
  });

  test('soft cleave does not queue a second big-hit punch', () {
    final state = GameLogic.createInitialState(now: DateTime(2026, 12, 10));
    final world = SpatialCombat.build(state);
    SpatialCombat.hurtEnemy(world, world.enemies.first, 50);
    expect(world.pendingFeelBigHits, 1);
    SpatialCombat.hurtEnemy(world, world.enemies.first, 50, soft: true);
    expect(world.pendingFeelBigHits, 1);
  });

  test('battery saver skips screen punch', () async {
    final seed = GameLogic.createInitialState();
    final md = seed.metaDepth;
    final withSaver = seed.copyWith(
      metaDepth: md.copyWith(
        roi2: md.roi2.copyWith(batterySaver: true),
      ),
    );
    final director = GameDirector(
      InMemoryGameStorage(withSaver),
      initialState: withSaver,
      enableSpatialLoop: false,
    );
    addTearDown(director.dispose);
    await director.boot(deferCombatLoop: true);
    director.pulseCombatShake(CombatScreenPunch.strength);
    expect(director.combatShake, 0);
  });

  test('big hit on step surfaces as result.bigHits', () {
    final state = GameLogic.createInitialState(now: DateTime(2026, 12, 10));
    final world = SpatialCombat.build(state);
    final enemy = world.enemies.firstWhere((e) => e.hp > 0);
    final dealt =
        CombatFloaterLayout.bigHitDamageThreshold(targetMaxHp: enemy.maxHp) + 1;
    SpatialCombat.hurtEnemy(world, enemy, dealt);
    final step = SpatialCombat.step(world, state, dt: 0.05);
    expect(step.bigHits, 1);
  });

  test('screen punch stays small and brief by constant', () {
    expect(CombatScreenPunch.strength, inInclusiveRange(0.15, 0.4));
    expect(CombatScreenPunch.cooldownSec, greaterThan(0));
  });

  test('minimal VFX skips screen punch', () async {
    final withMinimal = GameLogic.createInitialState().copyWith(
      vfxQuality: VfxQuality.minimal,
    );
    final director = GameDirector(
      InMemoryGameStorage(withMinimal),
      initialState: withMinimal,
      enableSpatialLoop: false,
    );
    addTearDown(director.dispose);
    await director.boot(deferCombatLoop: true);
    director.pulseCombatShake(CombatScreenPunch.strength);
    expect(director.combatShake, 0);
  });
}
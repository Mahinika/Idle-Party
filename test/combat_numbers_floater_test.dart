@Tags(['combat-numbers-static'])
library;

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/models/combat_numbers_density.dart';
import 'package:idle_party/spatial/combat_floater_layout.dart';
import 'package:idle_party/spatial/spatial_combat.dart';
import 'package:idle_party/spatial/tile_map.dart';
import 'package:idle_party/ui/floater_paint.dart';

void main() {
  tearDown(() {
    SpatialCombat.combatNumbersDensity = CombatNumbersDensity.all;
  });

  test('Fewer hides credited single-digit hits that All still shows', () {
    final hero = _hero(hp: 400);
    final enemy = _actorEnemy(id: 'gnoll', hp: 400);
    SpatialCombat.combatNumbersDensity = CombatNumbersDensity.fewer;
    final worldFewer = _world(hero, enemy: enemy);
    SpatialCombat.spawnFloater(
      worldFewer,
      x: enemy.x,
      y: enemy.y,
      text: '4',
      argb: SpatialCombat.floaterDamage,
      priority: 0,
      onActor: enemy,
      creditActor: hero,
    );
    expect(
      _paintVisibleFloaters(worldFewer, targetMaxHp: enemy.maxHp),
      isEmpty,
    );

    SpatialCombat.combatNumbersDensity = CombatNumbersDensity.all;
    final worldAll = _world(hero, enemy: enemy);
    SpatialCombat.spawnFloater(
      worldAll,
      x: enemy.x,
      y: enemy.y,
      text: '4',
      argb: SpatialCombat.floaterDamage,
      priority: 0,
      onActor: enemy,
      creditActor: hero,
    );
    expect(
      _paintVisibleFloaters(worldAll, targetMaxHp: enemy.maxHp),
      hasLength(1),
    );
    expect(worldAll.floaters.single.placement, CombatFloaterPlacement.unitPill);
    expect(worldAll.floaters.single.text, contains('4'));
    expect(worldAll.floaters.single.text, isNot(contains('A ')));
  });

  test(
    'FloaterHold.sync hides merge-seed floaters under HP-scaled Fewer cap',
    () {
      final hero = _hero(hp: 400);
      final enemy = _actorEnemy(id: 'brute', hp: 1000);
      SpatialCombat.combatNumbersDensity = CombatNumbersDensity.fewer;
      final world = _world(hero, enemy: enemy);
      SpatialCombat.spawnFloater(
        world,
        x: enemy.x,
        y: enemy.y,
        text: '15',
        argb: SpatialCombat.floaterDamage,
        priority: 0,
        onActor: enemy,
        creditActor: hero,
      );
      expect(world.floaters, isNotEmpty);
      expect(world.floaters.single.gutterTargetMaxHp, 1000);
      FloaterHold.reset();
      FloaterHold.sync(floaters: world.floaters, frame: 1, show: true);
      expect(FloaterHold.live, isEmpty);
    },
  );

  test('All vs Fewer gutter counts diverge on many small credited hits', () {
    final hero = _hero(hp: 400);
    final allCount = _spawnSmallHitGutterSlots(
      density: CombatNumbersDensity.all,
      hero: hero,
      hits: 16,
    );
    final fewerCount = _spawnSmallHitGutterSlots(
      density: CombatNumbersDensity.fewer,
      hero: hero,
      hits: 16,
    );
    expect(allCount, 16);
    expect(fewerCount, 0);
    expect(allCount, greaterThan(fewerCount));
  });

  test('bleed DoT ticks merge in one gutter slot via step', () {
    final hero = _hero(hp: 400);
    hero.attack = 0;
    hero.physicalAttack = 0;
    hero.spellPower = 0;
    hero.fireCooldown = 100;
    hero.moveSpeed = 0;
    final foe = _actorEnemy(id: 'slime', hp: 500);
    foe.bleedTimer = 5;
    foe.bleedDps = 8000;
    foe.bleedAcc = 0;
    foe.specialCd = 100;
    foe.fireCooldown = 100;
    final world = _world(hero, enemy: foe);
    final state = GameLogic.createInitialState(now: DateTime.utc(2026, 12, 3));
    SpatialCombat.combatNumbersDensity = CombatNumbersDensity.all;

    SpatialCombat.step(world, state, dt: 0.22);
    SpatialCombat.step(world, state.copyWith(inDungeon: true), dt: 0.22);

    final merged = world.floaters.where((f) => f.mergeKey != null).toList();
    expect(merged, hasLength(1));
    expect(merged.single.placement, CombatFloaterPlacement.unitPill);
    expect(merged.single.gutterAmount, isNotNull);
    expect(merged.single.gutterAmount!, greaterThanOrEqualTo(2));
  });

  test('dodge never leaves a zero party gutter number', () {
    final hero = _hero(hp: 400);
    hero.dodgePercent = 100;
    final world = _world(hero, enemy: _actorEnemy(id: 'gnoll', hp: 200));
    SpatialCombat.combatNumbersDensity = CombatNumbersDensity.all;

    final dealt = combatApplyHeroIncomingDamage(
      world,
      hero,
      40,
      reducedVfx: false,
      rng: Random(1),
    );
    expect(dealt, 0);
    expect(world.floaters.any((f) => f.text == 'DODGE'), isTrue);
    expect(
      world.floaters.any(
        (f) =>
            f.placement.isGutter &&
            (f.text.trim() == '0' ||
                f.text.endsWith(' 0') ||
                f.gutterAmount == 0),
      ),
      isFalse,
    );
    // Regression guard mirroring the enemy-melee branch in spatial_combat.
    final before = world.floaters.length;
    if (dealt > 0) {
      SpatialCombat.spawnFloater(
        world,
        x: hero.x,
        y: hero.y,
        text: '$dealt',
        argb: SpatialCombat.floaterDamage,
        onActor: hero,
      );
    }
    expect(world.floaters.length, before);
  });

  test('combat numbers Off still shows DODGE', () {
    SpatialCombat.combatNumbersDensity = CombatNumbersDensity.off;
    final hero = _hero(hp: 400);
    hero.dodgePercent = 100;
    final world = _world(
      hero,
      enemy: _actorEnemy(id: 'none', hp: 1, x: 20, y: 20),
    );
    combatApplyHeroIncomingDamage(
      world,
      hero,
      55,
      reducedVfx: false,
      rng: Random(1),
    );
    expect(world.floaters.any((f) => f.text == 'DODGE'), isTrue);
    expect(
      world.floaters.where(
        (f) => f.gutterAmount != null && f.placement.isGutter,
      ),
      isEmpty,
    );
  });
}

int _spawnSmallHitGutterSlots({
  required CombatNumbersDensity density,
  required SpatialActor hero,
  required int hits,
}) {
  SpatialCombat.combatNumbersDensity = density;
  var visible = 0;
  for (var i = 0; i < hits; i++) {
    final enemy = _actorEnemy(id: 'mob$i', hp: 200, x: 8 + i * 0.01);
    final world = _world(hero, enemy: enemy);
    SpatialCombat.spawnFloater(
      world,
      x: enemy.x,
      y: enemy.y,
      text: '1',
      argb: SpatialCombat.floaterDamage,
      onActor: enemy,
      creditActor: hero,
    );
    visible += _paintVisibleFloaters(world, targetMaxHp: enemy.maxHp).length;
  }
  return visible;
}

List<SpatialFloater> _paintVisibleFloaters(
  SpatialWorld world, {
  int? targetMaxHp,
}) {
  return world.floaters.where((f) {
    final densityGoverned =
        f.placement.isGutter || f.placement == CombatFloaterPlacement.unitPill;
    if (!densityGoverned) return true;
    return CombatFloaterLayout.visibleAtNumbersDensity(
      density: SpatialCombat.combatNumbersDensity,
      text: f.text,
      argb: f.argb,
      priority: f.priority,
      healArgb: SpatialCombat.floaterHeal,
      mitigationPill:
          CombatFloaterLayout.isMitigationWord(f.text) ||
          CombatFloaterLayout.isAbsorbWord(f.text),
      isCrit: f.isCrit,
      targetMaxHp: f.gutterTargetMaxHp ?? targetMaxHp,
      combatAmount: f.gutterAmount,
    );
  }).toList();
}

SpatialActor _hero({required int hp}) {
  return SpatialActor(
    id: 'aegis',
    name: 'Aegis',
    team: SpatialTeam.hero,
    x: 4,
    y: 8,
    hp: hp,
    maxHp: hp,
    attack: 10,
    defense: 5,
    moveSpeed: 2,
    attackRange: 1.2,
    attackCooldown: 1,
  );
}

SpatialActor _actorEnemy({
  required String id,
  required int hp,
  double x = 8,
  double y = 8,
}) {
  return SpatialActor(
    id: id,
    name: 'Gnoll',
    team: SpatialTeam.enemy,
    x: x,
    y: y,
    hp: hp,
    maxHp: hp,
    attack: 10,
    defense: 0,
    moveSpeed: 2,
    attackRange: 1.2,
    attackCooldown: 1,
  );
}

SpatialWorld _world(SpatialActor hero, {SpatialActor? enemy}) {
  return SpatialWorld(
    map: TileMap(
      cols: 16,
      rows: 16,
      tiles: List.filled(16 * 16, TileKind.floor),
      spawnPoints: const [(2, 2)],
      exitPoint: (14, 14),
      enemySpawns: const [(8, 8)],
    ),
    heroes: [hero],
    enemies: enemy == null ? [] : [enemy],
    projectiles: <SpatialProjectile>[],
    groundLoot: const [],
    isTreasure: false,
    combatElapsed: 0,
  );
}

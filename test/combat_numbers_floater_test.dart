import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/models/combat_numbers_density.dart';
import 'package:idle_party/spatial/spatial_combat.dart';
import 'package:idle_party/spatial/tile_map.dart';

void main() {
  test('bleed DoT ticks merge on the same enemy when credited', () {
  final hero = _hero(hp: 400);
    final enemy = SpatialActor(
      id: 'gnoll',
      name: 'Gnoll',
      team: SpatialTeam.enemy,
      x: 8,
      y: 8,
      hp: 500,
      maxHp: 500,
      attack: 0,
      defense: 0,
      moveSpeed: 0,
      attackRange: 1,
      attackCooldown: 1,
    );
    final world = _world(hero, enemy: enemy);
    world.combatPace = 1;
    SpatialCombat.combatNumbersDensity = CombatNumbersDensity.all;

    SpatialCombat.spawnFloater(
      world,
      x: enemy.x,
      y: enemy.y,
      text: '1',
      argb: SpatialCombat.floaterDamage,
      onActor: enemy,
      creditActor: hero,
    );
    expect(world.floaters, hasLength(1));
    world.combatElapsed = 0.15;
    SpatialCombat.spawnFloater(
      world,
      x: enemy.x,
      y: enemy.y,
      text: '1',
      argb: SpatialCombat.floaterDamage,
      onActor: enemy,
      creditActor: hero,
    );
    expect(world.floaters, hasLength(1));
    expect(world.floaters.single.text, contains('2'));
  });

  test('2x pace keeps the same wall-clock merge window', () {
    final hero = _hero(hp: 400);
    final enemy = SpatialActor(
      id: 'gnoll',
      name: 'Gnoll',
      team: SpatialTeam.enemy,
      x: 8,
      y: 8,
      hp: 200,
      maxHp: 200,
      attack: 0,
      defense: 0,
      moveSpeed: 0,
      attackRange: 1,
      attackCooldown: 1,
    );
    final world = _world(hero, enemy: enemy);
    world.combatPace = 2;
    SpatialCombat.combatNumbersDensity = CombatNumbersDensity.all;

    SpatialCombat.spawnFloater(
      world,
      x: enemy.x,
      y: enemy.y,
      text: '3',
      argb: SpatialCombat.floaterDamage,
      onActor: enemy,
      creditActor: hero,
    );
    world.combatElapsed = 0.35;
    SpatialCombat.spawnFloater(
      world,
      x: enemy.x,
      y: enemy.y,
      text: '4',
      argb: SpatialCombat.floaterDamage,
      onActor: enemy,
      creditActor: hero,
    );
    expect(world.floaters, hasLength(1));
    expect(world.floaters.single.text, anyOf(contains('7'), contains(' 7')));
  });

  test('dodge does not leave a zero damage gutter number', () {
    final hero = _hero(hp: 400);
    hero.dodgePercent = 100;
    final world = _world(hero);
    SpatialCombat.combatNumbersDensity = CombatNumbersDensity.all;

    final dmg = combatApplyHeroIncomingDamage(
      world,
      hero,
      40,
      reducedVfx: false,
      rng: Random(1),
    );
    expect(dmg, 0);
    expect(world.floaters.any((f) => f.text == 'DODGE'), isTrue);
    expect(world.floaters.any((f) => f.text == '0'), isFalse);
  });

  test('combat numbers Off still shows DODGE', () {
    SpatialCombat.combatNumbersDensity = CombatNumbersDensity.off;
    final hero = _hero(hp: 400);
    hero.dodgePercent = 100;
    final world = _world(hero);
    combatApplyHeroIncomingDamage(
      world,
      hero,
      55,
      reducedVfx: false,
      rng: Random(1),
    );
    expect(world.floaters.any((f) => f.text == 'DODGE'), isTrue);
    expect(
      world.floaters.where((f) => RegExp(r'^\d+$').hasMatch(f.text.trim())),
      isEmpty,
    );
  });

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
    projectiles: const [],
    groundLoot: const [],
    isTreasure: false,
    combatElapsed: 0,
  );
}
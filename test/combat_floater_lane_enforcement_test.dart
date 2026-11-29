import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/spatial/combat_floater_layout.dart';
import 'package:idle_party/spatial/spatial_combat.dart';
import 'package:idle_party/spatial/tile_map.dart';

import 'shell_golden_harness.dart';

void main() {
  test('spawnFloater routes heals and hits to gutters with lane X', () {
    final world = SpatialWorld(
      map: TileMap(
        cols: 16,
        rows: 16,
        tiles: List.filled(16 * 16, TileKind.floor),
        spawnPoints: const [(2, 2)],
        exitPoint: (14, 14),
        enemySpawns: const [(8, 8)],
      ),
      heroes: const [],
      enemies: const [],
      projectiles: const [],
      groundLoot: const [],
      isTreasure: false,
    );
    SpatialCombat.spawnFloater(
      world,
      x: 8,
      y: 8,
      text: '+12',
      argb: SpatialCombat.floaterHeal,
      priority: 2,
    );
    SpatialCombat.spawnFloater(
      world,
      x: 9,
      y: 8,
      text: '31',
      argb: SpatialCombat.floaterDamage,
    );
    expect(
      world.floaters.every(
        (f) =>
            (f.placement == CombatFloaterPlacement.gutterParty &&
                f.x == CombatFloaterLayout.laneLeftX) ||
            (f.placement == CombatFloaterPlacement.gutterEnemy &&
                f.x == CombatFloaterLayout.laneRightX),
      ),
      isTrue,
      reason: 'numeric heal/hit must not keep world anchor X',
    );
    expect(
      world.floaters.every(
        (f) => f.life >= CombatFloaterLayout.gutterLaneLifeSec,
      ),
      isTrue,
      reason: 'gutter numbers must linger at least 0.8s',
    );
  });

  test('stageFightHitProof places hit in right gutter not on scrum', () async {
    final director = await fightHitGoldenDirector();
    addTearDown(director.dispose);
    stageFightHitProof(director);
    final world = director.spatial!;
    final party = world.floaters.where(
      (f) => f.placement == CombatFloaterPlacement.gutterParty,
    );
    expect(party.length, greaterThanOrEqualTo(4));
    expect(party.every((f) => f.x == CombatFloaterLayout.laneLeftX), isTrue);
    expect(
      party.any((f) => f.text.contains('+14') || f.text.contains('+9')),
      isTrue,
    );
    expect(party.any((f) => f.text.contains('-11')), isTrue);
    final hits = world.floaters.where(
      (f) => f.placement == CombatFloaterPlacement.gutterEnemy,
    );
    expect(hits.length, greaterThanOrEqualTo(3));
    expect(hits.every((f) => f.x == CombatFloaterLayout.laneRightX), isTrue);
    final hit18 = world.floaters.where(
      (f) => f.text.contains('18') && !f.text.contains('CRIT'),
    );
    expect(hit18, isNotEmpty);
    expect(hit18.first.text, contains('A'));
    final dodge = world.floaters.where((f) => f.text == 'DODGE');
    expect(dodge.single.placement, CombatFloaterPlacement.gutterParty);
    expect(dodge.single.x, CombatFloaterLayout.laneLeftX);
    final gold = world.floaters.where((f) => f.text.contains('3g'));
    expect(gold, isNotEmpty);
    expect(gold.first.placement, CombatFloaterPlacement.gutterParty);
    expect(gold.first.x, CombatFloaterLayout.laneLeftX);
    expect(
      world.floaters.every((f) => f.placement.isGutter),
      isTrue,
      reason: 'staged fight-hit combat text must leave the scrum',
    );
  });

  test('reconcileWorldFloaters repairs legacy world-space damage numbers', () {
    final world = SpatialWorld(
      map: TileMap(
        cols: 16,
        rows: 16,
        tiles: List.filled(16 * 16, TileKind.floor),
        spawnPoints: const [(2, 2)],
        exitPoint: (14, 14),
        enemySpawns: const [(8, 8)],
      ),
      heroes: const [],
      enemies: const [],
      projectiles: const [],
      groundLoot: const [],
      isTreasure: false,
    );
    world.floaters.add(
      SpatialFloater(
        x: 8.2,
        y: 7.5,
        text: '42',
        argb: SpatialCombat.floaterDamage,
      ),
    );
    SpatialCombat.reconcileWorldFloaters(world);
    expect(world.floaters.single.x, CombatFloaterLayout.laneRightX);
    expect(world.floaters.single.placement, CombatFloaterPlacement.gutterEnemy);
  });
}

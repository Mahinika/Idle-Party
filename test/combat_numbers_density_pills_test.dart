import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/models/combat_numbers_density.dart';
import 'package:idle_party/spatial/combat_floater_layout.dart';
import 'package:idle_party/spatial/spatial_combat.dart';
import 'package:idle_party/spatial/tile_map.dart';
import 'package:idle_party/ui/floater_paint.dart';

/// Integration: #161 density (set through [GameDirector]) filters gutter combat numbers.
///
/// Spawn 8, advance past the 0.4s merge window, spawn 28 on the same foe.
/// All paints both. Fewer paints only the hit that clears the HP cap.
void main() {
  tearDown(() {
    SpatialCombat.combatNumbersDensity = CombatNumbersDensity.all;
    FloaterHold.reset();
  });

  test('gutter labels keep the source initial; unit pills do not', () {
    expect(
      CombatFloaterLayout.formatLaneLabel(
        placement: CombatFloaterPlacement.gutterEnemy,
        text: '4',
        sourceInitial: 'A',
        isCrit: false,
      ),
      'A 4',
    );
    expect(
      CombatFloaterLayout.formatLaneLabel(
        placement: CombatFloaterPlacement.unitPill,
        text: '4',
        sourceInitial: 'A',
        isCrit: false,
      ),
      '4',
    );
  });

  testWidgets('Fewer gutter hits differ from All after the merge window', (
    tester,
  ) async {
    final all = _paintedAfterSplitSpawns(CombatNumbersDensity.all);
    final fewer = _paintedAfterSplitSpawns(CombatNumbersDensity.fewer);

    expect(all.slots, 2, reason: '8 and 28 stay separate past 0.4s');
    expect(fewer.slots, 2, reason: 'Fewer still keeps the quiet hit as a seed');
    expect(all.placements, {CombatFloaterPlacement.gutterEnemy});
    expect(fewer.placements, {CombatFloaterPlacement.gutterEnemy});
    expect(
      all.painted.every((t) => t.contains('8') || t.contains('28')),
      isTrue,
    );
    expect(fewer.painted.single, contains('28'));
    expect(
      fewer.painted.any((t) => RegExp(r'(^|\s)8($|\s)').hasMatch(t)),
      isFalse,
    );
    expect(all.painted.length, greaterThan(fewer.painted.length));

    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [for (final label in fewer.painted) Text(label, key: ValueKey(label))],
        ),
      ),
    );
    expect(find.byKey(ValueKey(fewer.painted.single)), findsOneWidget);
  });
}

({int slots, Set<CombatFloaterPlacement> placements, List<String> painted})
_paintedAfterSplitSpawns(CombatNumbersDensity density) {
  final state = GameLogic.createInitialState(
    now: DateTime.utc(2026, 12, 3),
  ).copyWith(combatNumbersDensity: density);
  final director = GameDirector.preview(initialState: state);
  try {
    expect(director.state.combatNumbersDensity, density);
    expect(SpatialCombat.combatNumbersDensity, density);

    final hero = _hero();
    final enemy = _enemy();
    final world = _world(hero, enemy);
    SpatialCombat.spawnFloater(
      world,
      x: enemy.x,
      y: enemy.y,
      text: '8',
      argb: SpatialCombat.floaterDamage,
      priority: 0,
      onActor: enemy,
      creditActor: hero,
    );
    world.combatElapsed = CombatFloaterLayout.mergeWindowSec + 0.01;
    SpatialCombat.spawnFloater(
      world,
      x: enemy.x,
      y: enemy.y,
      text: '28',
      argb: SpatialCombat.floaterDamage,
      priority: 0,
      onActor: enemy,
      creditActor: hero,
    );

    FloaterHold.reset();
    FloaterHold.sync(floaters: world.floaters, frame: 1, show: true);
    final painted = FloaterHold.live.values.map((held) => held.text).toList()
      ..sort();
    return (
      slots: world.floaters.length,
      placements: world.floaters.map((floater) => floater.placement).toSet(),
      painted: painted,
    );
  } finally {
    director.dispose();
  }
}

SpatialActor _hero() {
  return SpatialActor(
    id: 'aegis',
    name: 'Aegis',
    team: SpatialTeam.hero,
    x: 4,
    y: 8,
    hp: 400,
    maxHp: 400,
    attack: 10,
    defense: 5,
    moveSpeed: 2,
    attackRange: 1.2,
    attackCooldown: 1,
  );
}

SpatialActor _enemy() {
  return SpatialActor(
    id: 'brute',
    name: 'Brute',
    team: SpatialTeam.enemy,
    x: 8,
    y: 8,
    hp: 400,
    maxHp: 400,
    attack: 10,
    defense: 0,
    moveSpeed: 2,
    attackRange: 1.2,
    attackCooldown: 1,
  );
}

SpatialWorld _world(SpatialActor hero, SpatialActor enemy) {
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
    enemies: [enemy],
    projectiles: const [],
    groundLoot: const [],
    isTreasure: false,
  );
}

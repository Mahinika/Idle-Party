import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/models/combat_numbers_density.dart';
import 'package:idle_party/models/vfx_quality.dart';
import 'package:idle_party/spatial/combat_floater_layout.dart';
import 'package:idle_party/spatial/spatial_combat.dart';
import 'package:idle_party/spatial/tile_map.dart';
import 'package:idle_party/ui/floater_paint.dart';
import 'package:idle_party/ui/game_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('classifies mitigation, heals, and hostile numbers onto the actor', () {
    expect(
      CombatFloaterLayout.classify(
        text: 'DODGE',
        argb: 0,
        priority: 2,
        healArgb: SpatialCombat.floaterHeal,
        speech: false,
        target: CombatFloaterTarget.party,
      ),
      CombatFloaterPlacement.unitPill,
    );
    expect(
      CombatFloaterLayout.classify(
        text: '+14',
        argb: SpatialCombat.floaterHeal,
        priority: 1,
        healArgb: SpatialCombat.floaterHeal,
        speech: false,
        target: CombatFloaterTarget.party,
      ),
      CombatFloaterPlacement.unitPill,
    );
    expect(
      CombatFloaterLayout.classify(
        text: '42',
        argb: SpatialCombat.floaterDamage,
        priority: 0,
        healArgb: SpatialCombat.floaterHeal,
        speech: false,
        target: CombatFloaterTarget.enemy,
      ),
      CombatFloaterPlacement.unitPill,
    );
  });

  test('hero damage on an enemy sits on the enemy', () {
    final hero = _actor('Aegis', SpatialTeam.hero);
    final enemy = _actor('Gnoll', SpatialTeam.enemy);
    expect(
      CombatFloaterLayout.classify(
        text: '18',
        argb: SpatialCombat.floaterDamage,
        priority: 1,
        healArgb: SpatialCombat.floaterHeal,
        speech: false,
        target: CombatFloaterTarget.enemy,
      ),
      CombatFloaterPlacement.unitPill,
    );
    final world = _world(hero: hero, enemy: enemy);
    SpatialCombat.spawnFloater(
      world,
      x: enemy.x,
      y: enemy.y,
      text: '18',
      argb: SpatialCombat.floaterDamage,
      onActor: enemy,
      creditActor: hero,
    );
    final floater = world.floaters.single;
    expect(floater.placement, CombatFloaterPlacement.unitPill);
    expect(floater.x, closeTo(enemy.x, 0.01));
    expect(floater.text, contains('18'));
    expect(floater.text, isNot(contains('-')));
    expect(floater.text, isNot(contains('A ')));
  });

  test('enemy damage on a hero sits on the hero', () {
    final hero = _actor('Aegis', SpatialTeam.hero);
    final enemy = _actor('Gnoll', SpatialTeam.enemy);
    expect(
      CombatFloaterLayout.classify(
        text: '11',
        argb: SpatialCombat.floaterDamage,
        priority: 1,
        healArgb: SpatialCombat.floaterHeal,
        speech: false,
        target: CombatFloaterTarget.party,
      ),
      CombatFloaterPlacement.unitPill,
    );
    final world = _world(hero: hero, enemy: enemy);
    SpatialCombat.spawnFloater(
      world,
      x: hero.x,
      y: hero.y,
      text: '11',
      argb: SpatialCombat.floaterDamage,
      onActor: hero,
      creditActor: enemy,
    );
    final floater = world.floaters.single;
    expect(floater.placement, CombatFloaterPlacement.unitPill);
    expect(floater.x, closeTo(hero.x, 0.01));
    expect(floater.text, contains('-11'));
    expect(floater.argb, SpatialCombat.floaterPartyDamage);
    expect(floater.argb, isNot(SpatialCombat.floaterHeal));
  });

  test('hero heal on a hero sits on the healed hero', () {
    final healer = _actor('Vale', SpatialTeam.hero);
    final tank = _actor('Aegis', SpatialTeam.hero);
    expect(
      CombatFloaterLayout.classify(
        text: '+14',
        argb: SpatialCombat.floaterHeal,
        priority: 1,
        healArgb: SpatialCombat.floaterHeal,
        speech: false,
        target: CombatFloaterTarget.party,
      ),
      CombatFloaterPlacement.unitPill,
    );
    final world = _world(
      hero: healer,
      enemy: _actor('Gnoll', SpatialTeam.enemy),
    );
    world.heroes.add(tank);
    SpatialCombat.spawnFloater(
      world,
      x: tank.x,
      y: tank.y,
      text: '+14',
      argb: SpatialCombat.floaterHeal,
      priority: 1,
      onActor: tank,
      creditActor: healer,
    );
    final floater = world.floaters.single;
    expect(floater.placement, CombatFloaterPlacement.unitPill);
    expect(floater.x, closeTo(tank.x, 0.01));
    expect(floater.text, contains('+14'));
    expect(floater.argb, SpatialCombat.floaterHeal);
  });

  test('enemy heal on an enemy sits on the healed enemy', () {
    final healer = _actor('Shaman', SpatialTeam.enemy);
    final ally = _actor('Gnoll', SpatialTeam.enemy);
    expect(
      CombatFloaterLayout.classify(
        text: '+9',
        argb: SpatialCombat.floaterHeal,
        priority: 1,
        healArgb: SpatialCombat.floaterHeal,
        speech: false,
        target: CombatFloaterTarget.enemy,
      ),
      CombatFloaterPlacement.unitPill,
    );
    final world = _world(hero: _actor('Aegis', SpatialTeam.hero), enemy: ally);
    world.enemies.add(healer);
    SpatialCombat.spawnFloater(
      world,
      x: ally.x,
      y: ally.y,
      text: '+9',
      argb: SpatialCombat.floaterHeal,
      priority: 1,
      onActor: ally,
      creditActor: healer,
    );
    final floater = world.floaters.single;
    expect(floater.placement, CombatFloaterPlacement.unitPill);
    expect(floater.x, closeTo(ally.x, 0.01));
    expect(floater.text, contains('+9'));
    expect(floater.argb, SpatialCombat.floaterHeal);
  });

  test('Fewer uses combatAmount not initial-prefixed gutter text', () {
    expect(
      CombatFloaterLayout.visibleAtNumbersDensity(
        density: CombatNumbersDensity.fewer,
        text: 'A 4',
        argb: SpatialCombat.floaterDamage,
        priority: 0,
        healArgb: SpatialCombat.floaterHeal,
        mitigationPill: false,
        isCrit: false,
        targetMaxHp: 400,
        combatAmount: 4,
      ),
      isFalse,
    );
    expect(
      CombatFloaterLayout.visibleAtNumbersDensity(
        density: CombatNumbersDensity.fewer,
        text: 'A 4',
        argb: SpatialCombat.floaterDamage,
        priority: 0,
        healArgb: SpatialCombat.floaterHeal,
        mitigationPill: false,
        isCrit: false,
        targetMaxHp: 400,
        combatAmount: null,
      ),
      isTrue,
    );
  });

  test('merge window stays 0.4s wall-clock at 2x pace', () {
    expect(
      CombatFloaterLayout.mergeWindowForPace(1),
      CombatFloaterLayout.mergeWindowSec,
    );
    expect(
      CombatFloaterLayout.mergeWindowForPace(2),
      CombatFloaterLayout.mergeWindowSec * 2,
    );
  });

  test('mergeLaneText rolls hostile damage', () {
    final merged = CombatFloaterLayout.mergeLaneText('10', '12', hostile: true);
    expect(merged, '22');
    final crit = CombatFloaterLayout.mergeLaneText(
      'CRIT 30',
      '15',
      hostile: true,
    );
    expect(crit, 'CRIT 45');
    final incoming = CombatFloaterLayout.mergeLaneText(
      '-8',
      '-7',
      hostile: true,
      signed: true,
    );
    expect(incoming, '-15');
  });

  test('minimal VFX still allows mitigation pills', () {
    expect(
      CombatFloaterLayout.visibleAtQuality(
        quality: VfxQuality.minimal,
        placement: CombatFloaterPlacement.unitPill,
        priority: 2,
        mitigationPill: true,
      ),
      isTrue,
    );
    expect(
      CombatFloaterLayout.visibleAtQuality(
        quality: VfxQuality.minimal,
        placement: CombatFloaterPlacement.gutterEnemy,
        priority: 0,
        mitigationPill: false,
      ),
      isFalse,
    );
    expect(
      CombatFloaterLayout.visibleAtQuality(
        quality: VfxQuality.minimal,
        placement: CombatFloaterPlacement.gutterParty,
        priority: 1,
        mitigationPill: true,
      ),
      isTrue,
    );
  });

  test('spawnFloater merges rapid hits on same target', () {
    final world = _emptyWorld();
    SpatialCombat.spawnFloater(
      world,
      x: 5,
      y: 5,
      text: '12',
      argb: SpatialCombat.floaterDamage,
      mergeKey: 'hit:a:t',
      sourceInitial: 'B',
    );
    expect(world.floaters.length, 1);
    world.combatElapsed = 0.2;
    SpatialCombat.spawnFloater(
      world,
      x: 5,
      y: 5,
      text: '8',
      argb: SpatialCombat.floaterDamage,
      mergeKey: 'hit:a:t',
      sourceInitial: 'B',
    );
    expect(world.floaters.length, 1);
    expect(world.floaters.single.text, contains('20'));
  });

  test('gutter lane Y offset stacks upward', () {
    final a = gutterLaneYOffset(stackIndex: 0, lineHeight: 10, rise: 2);
    final b = gutterLaneYOffset(stackIndex: 1, lineHeight: 10, rise: 2);
    expect(a, greaterThan(b));
  });

  test('gutter rise is positive mid-life and capped at 0.45 tiles', () {
    const tile = 30.0;
    const span = 48;
    expect(gutterLaneRise(age: 0, span: span, tile: tile), 0);
    final mid = gutterLaneRise(age: 0.5, span: span, tile: tile);
    expect(mid, greaterThan(0));
    expect(
      mid,
      closeTo(0.5 * tile * CombatFloaterLayout.gutterLaneRiseTiles, 0.001),
    );
    final end = gutterLaneRise(age: 1, span: span, tile: tile);
    expect(end, closeTo(tile * CombatFloaterLayout.gutterLaneRiseTiles, 0.001));
    expect(
      end,
      lessThanOrEqualTo(tile * CombatFloaterLayout.gutterLaneRiseTiles),
    );
    expect(gutterLaneRise(age: 1.4, span: span, tile: tile), end);
    expect(gutterLaneRise(age: 0.5, span: 0, tile: tile), 0);
  });

  test('gutter width can fit a sourced crit on one line', () {
    const tile = 18.0;
    const viewWidthPx = 360.0;
    final maxW = gutterLaneMaxWidthPx(tile: tile, viewWidthPx: viewWidthPx);
    expect(maxW, greaterThanOrEqualTo(tile * 5.5));
    expect(maxW, lessThanOrEqualTo(viewWidthPx * 0.32 + 0.5));
  });

  test('gutter bottom inset sits above the fight action row reserve', () {
    const tile = 30.0;
    expect(CombatFloaterLayout.gutterLaneBottomInsetPx(tile: tile), tile * 2.0);
    const reserve = 56.0; // FightFieldControls.cameraReserve
    final inset = CombatFloaterLayout.gutterLaneBottomInsetPx(
      tile: tile,
      cameraBottomInset: reserve,
    );
    expect(inset, reserve + CombatFloaterLayout.gutterHudGapPx);
    expect(inset, greaterThan(reserve));
  });

  test('unit pill labels never ellipsize at 1.0 and 1.45 text scale', () {
    const baseTile = 18.0;
    const labels = [
      'CRIT 9999',
      'CRIT -12345',
      'DODGE',
      'BLOCK',
      'PARRY',
    ];
    for (final scale in [1.0, GameTheme.typeScaleMax]) {
      final tile = baseTile * scale;
      for (final label in labels) {
        final formatted = CombatFloaterLayout.formatLaneLabel(
          placement: CombatFloaterPlacement.unitPill,
          text: label,
          sourceInitial: 'A',
          isCrit: label.contains('CRIT'),
        );
        final painter = layoutUnitPillLabelPainter(
          text: formatted,
          tile: tile,
          isCrit: label.contains('CRIT'),
        );
        expect(painter.text!.toPlainText(), isNot(contains('…')));
        expect(painter.didExceedMaxLines, isFalse);
      }
    }
  });

  test('stacked unit pills on one hero stay separated after many ticks', () {
    final hero = _actor('Aegis', SpatialTeam.hero);
    final enemy = _actor('Gnoll', SpatialTeam.enemy);
    enemy.x = hero.x + 0.85;
    enemy.y = hero.y;
    final world = _world(hero: hero, enemy: enemy);
    SpatialCombat.spawnFloater(
      world,
      x: hero.x,
      y: hero.y,
      text: 'DODGE',
      argb: 0xFFE8E0FF,
      priority: 2,
      onActor: hero,
    );
    SpatialCombat.spawnFloater(
      world,
      x: hero.x,
      y: hero.y,
      text: '12',
      argb: SpatialCombat.floaterDamage,
      priority: 1,
      onActor: hero,
      creditActor: enemy,
    );
    SpatialCombat.spawnFloater(
      world,
      x: enemy.x,
      y: enemy.y,
      text: '42',
      argb: SpatialCombat.floaterDamage,
      priority: 2,
      onActor: enemy,
      creditActor: hero,
    );
    expect(world.floaters.length, 3);
    for (var tick = 0; tick < 8; tick++) {
      SpatialCombat.testTickFloaters(world, 0.05);
      final pills = world.floaters
          .where((f) => f.placement == CombatFloaterPlacement.unitPill)
          .toList();
      expect(pills.length, 3);
      for (final scale in [1.0, GameTheme.typeScaleMax]) {
        final rects = [
          for (final pill in pills)
            CombatFloaterLayout.unitPillDrawnRect(
              x: pill.x,
              y: pill.y,
              text: pill.text,
              isCrit: pill.isCrit,
              styleScale: pill.styleScale,
              textScale: scale,
            ),
        ];
        expect(
          rects.map((r) => r.height).reduce((a, b) => a > b ? a : b),
          greaterThan(0.5),
          reason: 'drawn pill is taller than the old 0.42 centre gap',
        );
        for (var i = 0; i < rects.length; i++) {
          for (var j = i + 1; j < rects.length; j++) {
            expect(
              rects[i].overlaps(rects[j]),
              isFalse,
              reason: '${pills[i].text} x ${pills[j].text} at $scale',
            );
          }
        }
      }
    }
  });
}

SpatialActor _actor(String id, SpatialTeam team) {
  return SpatialActor(
    id: id,
    name: id,
    team: team,
    x: team == SpatialTeam.hero ? 4 : 10,
    y: 8,
    hp: 100,
    maxHp: 100,
    attack: 10,
    defense: 5,
    moveSpeed: 2,
    attackRange: 1.2,
    attackCooldown: 1,
  );
}

SpatialWorld _emptyWorld() {
  return SpatialWorld(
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
    combatElapsed: 0,
  );
}

SpatialWorld _world({required SpatialActor hero, required SpatialActor enemy}) {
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
    combatElapsed: 0,
  );
}

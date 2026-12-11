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

  test('classifies mitigation, heals, and hostile numbers', () {
    expect(
      CombatFloaterLayout.classify(
        text: 'DODGE',
        argb: 0,
        priority: 2,
        healArgb: SpatialCombat.floaterHeal,
        speech: false,
        target: CombatFloaterTarget.party,
      ),
      CombatFloaterPlacement.gutterParty,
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
      CombatFloaterPlacement.gutterParty,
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
      CombatFloaterPlacement.gutterEnemy,
    );
  });

  test('hero damage on an enemy goes to the right lane', () {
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
      CombatFloaterPlacement.gutterEnemy,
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
    expect(floater.placement, CombatFloaterPlacement.gutterEnemy);
    expect(floater.x, CombatFloaterLayout.laneRightX);
    expect(floater.text, contains('18'));
    expect(floater.text, isNot(contains('-')));
  });

  test('enemy damage on a hero goes to the left lane', () {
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
      CombatFloaterPlacement.gutterParty,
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
    expect(floater.placement, CombatFloaterPlacement.gutterParty);
    expect(floater.x, CombatFloaterLayout.laneLeftX);
    expect(floater.text, contains('-11'));
    expect(floater.argb, SpatialCombat.floaterPartyDamage);
    expect(floater.argb, isNot(SpatialCombat.floaterHeal));
  });

  test('hero heal on a hero goes to the left lane', () {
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
      CombatFloaterPlacement.gutterParty,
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
    expect(floater.placement, CombatFloaterPlacement.gutterParty);
    expect(floater.x, CombatFloaterLayout.laneLeftX);
    expect(floater.text, contains('+14'));
    expect(floater.argb, SpatialCombat.floaterHeal);
  });

  test('enemy heal on an enemy goes to the right lane', () {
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
      CombatFloaterPlacement.gutterEnemy,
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
    expect(floater.placement, CombatFloaterPlacement.gutterEnemy);
    expect(floater.x, CombatFloaterLayout.laneRightX);
    expect(floater.text, contains('+9'));
    expect(floater.argb, SpatialCombat.floaterHeal);
  });

  test('merge window stays 3s wall-clock at 2x pace', () {
    expect(
      CombatFloaterLayout.mergeWindowForPace(1),
      CombatFloaterLayout.mergeWindowSec,
    );
    expect(
      CombatFloaterLayout.mergeWindowForPace(2),
      CombatFloaterLayout.mergeWindowSec * 2,
    );
  });

  test('ability gutters need priority at Fewer and hide at Off', () {
    expect(
      CombatFloaterLayout.visibleAtNumbersDensity(
        density: CombatNumbersDensity.fewer,
        text: 'HEW',
        argb: SpatialCombat.floaterDamage,
        priority: 1,
        healArgb: SpatialCombat.floaterHeal,
        mitigationPill: false,
        isCrit: false,
        targetMaxHp: 400,
        combatAmount: null,
      ),
      isFalse,
    );
    expect(
      CombatFloaterLayout.visibleAtNumbersDensity(
        density: CombatNumbersDensity.fewer,
        text: 'SLAM',
        argb: SpatialCombat.floaterDamage,
        priority: 2,
        healArgb: SpatialCombat.floaterHeal,
        mitigationPill: false,
        isCrit: false,
        targetMaxHp: 400,
        combatAmount: null,
      ),
      isTrue,
    );
    expect(
      CombatFloaterLayout.visibleAtNumbersDensity(
        density: CombatNumbersDensity.off,
        text: 'SLAM',
        argb: SpatialCombat.floaterDamage,
        priority: 2,
        healArgb: SpatialCombat.floaterHeal,
        mitigationPill: false,
        isCrit: false,
        targetMaxHp: 400,
        combatAmount: null,
      ),
      isFalse,
    );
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

  test('mergeLaneText rolls hostile damage', () {
    final merged = CombatFloaterLayout.mergeLaneText(
      'B 10',
      'B 12',
      hostile: true,
    );
    expect(merged, 'B 22');
    final crit = CombatFloaterLayout.mergeLaneText(
      'B CRIT 30',
      'B 15',
      hostile: true,
    );
    expect(crit, 'B CRIT 45');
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

  test('gutter coalesces identical mitigation into a count within the window', () {
    final hero = _actor('Aegis', SpatialTeam.hero);
    final world = _world(hero: hero, enemy: _actor('Gnoll', SpatialTeam.enemy));
    SpatialCombat.spawnFloater(
      world,
      x: hero.x,
      y: hero.y,
      text: 'BLOCK',
      argb: SpatialCombat.floaterDamage,
      priority: 2,
      onActor: hero,
    );
    world.combatElapsed = 1.0;
    SpatialCombat.spawnFloater(
      world,
      x: hero.x,
      y: hero.y,
      text: 'BLOCK',
      argb: SpatialCombat.floaterDamage,
      priority: 2,
      onActor: hero,
    );
    expect(world.floaters.length, 1);
    expect(world.floaters.single.text, 'BLOCK x2');
    expect(world.floaters.single.spawnAt, world.combatElapsed);
  });

  test('gutter coalesces identical heal initials within the window', () {
    final hero = _actor('Vex', SpatialTeam.hero);
    final world = _world(hero: hero, enemy: _actor('Gnoll', SpatialTeam.enemy));
    SpatialCombat.spawnFloater(
      world,
      x: hero.x,
      y: hero.y,
      text: '+83',
      argb: SpatialCombat.floaterHeal,
      priority: 1,
      onActor: hero,
      creditActor: hero,
    );
    world.combatElapsed = 0.5;
    SpatialCombat.spawnFloater(
      world,
      x: hero.x,
      y: hero.y,
      text: '+83',
      argb: SpatialCombat.floaterHeal,
      priority: 1,
      onActor: hero,
      creditActor: hero,
    );
    expect(world.floaters.length, 1);
    expect(world.floaters.single.text, '+166');
  });

  test('gutter coalesces duplicate ability names within the window', () {
    final enemy = _actor('Brute', SpatialTeam.enemy);
    final world = _world(hero: _actor('A', SpatialTeam.hero), enemy: enemy);
    SpatialCombat.spawnFloater(
      world,
      x: enemy.x,
      y: enemy.y,
      text: 'SLAM',
      argb: SpatialCombat.floaterDamage,
      priority: 2,
      onActor: enemy,
    );
    world.combatElapsed = 0.4;
    SpatialCombat.spawnFloater(
      world,
      x: enemy.x,
      y: enemy.y,
      text: 'SLAM',
      argb: SpatialCombat.floaterDamage,
      priority: 2,
      onActor: enemy,
    );
    expect(world.floaters.length, 1);
    expect(world.floaters.single.text, 'SLAM x2');
  });

  test('pack shouts stay separate lines (awake + melee tell)', () {
    final world = _emptyWorld();
    SpatialCombat.spawnFloater(
      world,
      x: 5,
      y: 5,
      text: 'PILE',
      argb: 0xFFFFC060,
      life: 1.35,
      priority: 3,
    );
    world.combatElapsed = 0.2;
    SpatialCombat.spawnFloater(
      world,
      x: 5.2,
      y: 5,
      text: 'PILE',
      argb: 0xFFFFA060,
      life: 1.1,
      priority: 3,
    );
    expect(world.floaters.where((f) => f.text == 'PILE').length, 2);
  });

  test('gutter opens a new line after the merge window', () {
    final world = _emptyWorld();
    SpatialCombat.spawnFloater(
      world,
      x: 5,
      y: 5,
      text: 'ELITE DOWN',
      argb: 0xFFFFE08A,
      priority: 2,
    );
    world.combatElapsed =
        CombatFloaterLayout.mergeWindowForPace(1) + 0.05;
    SpatialCombat.spawnFloater(
      world,
      x: 5,
      y: 5,
      text: 'ELITE DOWN',
      argb: 0xFFFFE08A,
      priority: 2,
    );
    expect(world.floaters.length, 2);
  });

  test('sourced gutter hits past merge window stay separate', () {
    final hero = _actor('Aegis', SpatialTeam.hero);
    final enemy = _actor('Brute', SpatialTeam.enemy);
    final world = _world(hero: hero, enemy: enemy);
    SpatialCombat.spawnFloater(
      world,
      x: enemy.x,
      y: enemy.y,
      text: '8',
      argb: SpatialCombat.floaterDamage,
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
      onActor: enemy,
      creditActor: hero,
    );
    expect(world.floaters.length, 2);
  });

  test('gutter sums matching gold and XP lines', () {
    final world = _emptyWorld();
    SpatialCombat.spawnFloater(
      world,
      x: 5,
      y: 5,
      text: '+4g · +11 XP',
      argb: 0xFFFFE08A,
      priority: 3,
    );
    world.combatElapsed = 0.5;
    SpatialCombat.spawnFloater(
      world,
      x: 5,
      y: 5,
      text: '+4g · +11 XP',
      argb: 0xFFFFE08A,
      priority: 3,
    );
    expect(world.floaters.length, 1);
    expect(world.floaters.single.text, '+8g +22xp');
  });

  test('different gutter labels on one side stay separate', () {
    final world = _emptyWorld();
    SpatialCombat.spawnFloater(
      world,
      x: 5,
      y: 5,
      text: 'BLOCK',
      argb: SpatialCombat.floaterDamage,
      priority: 2,
      onActor: _actor('A', SpatialTeam.hero),
    );
    world.combatElapsed = 0.2;
    SpatialCombat.spawnFloater(
      world,
      x: 5,
      y: 5,
      text: 'DODGE',
      argb: SpatialCombat.floaterDamage,
      priority: 2,
      onActor: _actor('A', SpatialTeam.hero),
    );
    expect(world.floaters.length, 2);
  });

  test('gutter lane keeps only the newest eight floaters', () {
    final world = _emptyWorld();
    for (var i = 0; i < 14; i++) {
      world.combatElapsed = i * 4.0;
      SpatialCombat.spawnFloater(
        world,
        x: 5,
        y: 5,
        text: 'Mace $i',
        argb: 0xFFFFE08A,
        priority: 3,
      );
    }
    final lane = world.floaters
        .where((f) => f.placement.isLeftGutter)
        .toList();
    expect(lane.length, 8);
    expect(lane.first.text, 'Mace 6');
    expect(lane.last.text, 'Mace 13');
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
    final maxW = gutterLaneMaxWidthPx(
      tile: tile,
      viewWidthPx: viewWidthPx,
      leftLane: false,
    );
    final scrumL =
        viewWidthPx * CombatFloaterLayout.scrumBandLeftFraction;
    final scrumR =
        viewWidthPx * CombatFloaterLayout.scrumBandRightFraction;
    expect(maxW, greaterThan(tile));
    expect(maxW, lessThanOrEqualTo(scrumR - scrumL - 12));
  });

  test('gutter lane labels omit hero initials', () {
    expect(
      CombatFloaterLayout.formatLaneLabel(
        placement: CombatFloaterPlacement.gutterEnemy,
        text: '42',
        sourceInitial: 'A',
        isCrit: true,
      ),
      'CRIT 42', // right gutter crit omits hero initial
    );
    expect(
      CombatFloaterLayout.formatLaneLabel(
        placement: CombatFloaterPlacement.gutterParty,
        text: 'DODGE',
        sourceInitial: 'A',
        isCrit: false,
      ),
      'DODGE',
    );
  });

  test('gutter feed life stays readable at least 1.5 seconds', () {
    expect(
      CombatFloaterLayout.gutterLaneLifeSec,
      greaterThanOrEqualTo(1.5),
    );
    final span =
        (CombatFloaterLayout.gutterLaneLifeSec * 60).round().clamp(90, 999);
    expect(span, greaterThanOrEqualTo(90));
  });

  test('gutter label rects stay outside the scrum band', () {
    const tile = 18.0;
    const viewWidthTiles = 20.0;
    const viewHeightPx = 360.0;
    const viewWidthPx = viewWidthTiles * tile;
    final scrumL = viewWidthPx * CombatFloaterLayout.scrumBandLeftFraction;
    final floaters = <SpatialFloater>[
      SpatialFloater(
        x: CombatFloaterLayout.laneLeftX,
        y: 5,
        text: 'CRIT 42',
        argb: SpatialCombat.floaterDamage,
        placement: CombatFloaterPlacement.gutterParty,
        initialLife: CombatFloaterLayout.gutterLaneLifeSec,
        life: CombatFloaterLayout.gutterLaneLifeSec,
      ),
      SpatialFloater(
        x: CombatFloaterLayout.laneRightX,
        y: 5,
        text: '24',
        argb: SpatialCombat.floaterDamage,
        placement: CombatFloaterPlacement.gutterEnemy,
        initialLife: CombatFloaterLayout.gutterLaneLifeSec,
        life: CombatFloaterLayout.gutterLaneLifeSec,
      ),
    ];
    final placed = layoutGutterLabelRects(
      floaters: floaters,
      tile: tile,
      viewWidthTiles: viewWidthTiles,
      viewHeightPx: viewHeightPx,
    );
    expect(placed, hasLength(2));
    for (final p in placed) {
      final r = p.rect;
      if (p.floater.placement == CombatFloaterPlacement.gutterParty) {
        expect(r.right, lessThanOrEqualTo(scrumL - 4));
      } else {
        final inset = gutterLaneEdgeInset(tile);
        final rightEdge = viewWidthPx - inset;
        expect(r.right, closeTo(rightEdge, 4));
      }
    }
  });

  test('right gutter labels hug the screen edge on a 473 dp fight', () {
    const viewWidthPx = 473.0;
    const viewHeightPx = 915.0;
    const tile = viewWidthPx / 16;
    final floaters = <SpatialFloater>[
      for (var i = 0; i < 4; i++)
        SpatialFloater(
          x: CombatFloaterLayout.laneRightX,
          y: 5,
          text: switch (i) {
            0 => 'ENRAGE x3',
            1 => 'CRIT 157',
            2 => 'HEAL',
            _ => 'Trinket',
          },
          argb: SpatialCombat.floaterDamage,
          placement: CombatFloaterPlacement.gutterEnemy,
          initialLife: CombatFloaterLayout.gutterLaneLifeSec,
          life: CombatFloaterLayout.gutterLaneLifeSec,
        ),
    ];
    final placed = layoutGutterLabelRects(
      floaters: floaters,
      tile: tile,
      viewWidthTiles: 16,
      viewHeightPx: viewHeightPx,
    );
    final inset = gutterLaneEdgeInset(tile);
    final rightEdge = viewWidthPx - inset;
    for (final p in placed) {
      expect(p.floater.placement.isRightGutter, isTrue);
      expect(p.rect.right, closeTo(rightEdge, 4));
    }
  });

  test('gutter stack reserves measured height for wrapped lines', () {
    const tile = 18.0;
    const viewWidthPx = 360.0;
    const viewHeightPx = 640.0;
    final texts = <String>[
      'DODGE',
      'ABSORB 119',
      '+1g • +3xp',
      'CRIT 22',
      'BLOCK',
      'HEW',
      'Fort',
      'POWER WORD: SHIELD',
    ];
    final floaters = <SpatialFloater>[
      for (var i = 0; i < texts.length; i++)
        SpatialFloater(
          x: CombatFloaterLayout.laneLeftX,
          y: 5,
          text: texts[i],
          argb: SpatialCombat.floaterDamage,
          placement: CombatFloaterPlacement.gutterParty,
          initialLife: CombatFloaterLayout.gutterLaneLifeSec,
          life: CombatFloaterLayout.gutterLaneLifeSec,
        ),
    ];
    final placed = layoutGutterLabelRects(
      floaters: floaters,
      tile: tile,
      viewWidthTiles: viewWidthPx / tile,
      viewHeightPx: viewHeightPx,
    );
    expect(placed.length, lessThanOrEqualTo(CombatFloaterLayout.maxGutterLaneFloaters));
    for (var i = 0; i < placed.length; i++) {
      for (var j = i + 1; j < placed.length; j++) {
        expect(
          placed[i].rect.overlaps(placed[j].rect),
          isFalse,
          reason: '${placed[i].floater.text} vs ${placed[j].floater.text}',
        );
      }
    }
    final shields =
        placed.where((p) => p.floater.text.contains('POWER WORD')).toList();
    expect(shields, isNotEmpty);
    expect(shields.first.rect.height, greaterThan(tile * 0.5));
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

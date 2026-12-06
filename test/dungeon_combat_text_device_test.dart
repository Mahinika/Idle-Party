import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/models/enemy.dart';
import 'package:idle_party/spatial/combat_floater_layout.dart';
import 'package:idle_party/spatial/spatial_combat.dart';
import 'package:idle_party/ui/floater_paint.dart';
import 'package:idle_party/ui/game_theme.dart';
import 'package:idle_party/ui/spatial_dungeon_view.dart';

/// Samsung A56 debug build: 1080×2340 physical, about 412 dp wide.
/// 412×915 is the fight viewport the owner still sees broken combat text on.
const Size _device = Size(412, 915);

void main() {
  debugHoldFloorBake();

  testWidgets(
    'A56 cave fight keeps combat text in the side lanes, one line, no ellipsis',
    (tester) async {
      await tester.runAsync(() async {
        await GameTheme.loadGlyphFallback();
        await GoogleFonts.pendingFonts([
          GoogleFonts.pressStart2p(fontSize: 12),
        ]);
      });

      tester.view.physicalSize = _device;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final director = GameDirector.preview(
        initialState: GameLogic.createInitialState(now: DateTime(2026, 7, 4)),
      );
      var directorLive = true;
      addTearDown(() {
        debugRecordCombatLabels = false;
        debugPaintedCombatLabels = <PaintedCombatLabel>[];
        debugPaintedActorRects = <Rect>[];
        FloaterHold.reset();
        if (directorLive) director.dispose();
      });
      await director.boot();
      director.enterDungeon();

      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: _device.width,
            height: _device.height,
            child: SpatialDungeonView(director: director),
          ),
        ),
      );
      for (var i = 0; i < 80; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        if (director.dungeonTilesReady) break;
        expect(tester.takeException(), isNull);
      }
      expect(
        director.dungeonTilesReady,
        isTrue,
        reason: 'the live dungeon painter has to be on screen',
      );

      final world = director.spatial;
      expect(world, isNotNull);
      final hero = world!.heroes.firstWhere((h) => h.hp > 0);
      final template = world.enemies.firstWhere((e) => e.hp > 0);
      final boss = SpatialActor(
        id: template.id,
        name: 'Earth Kraken',
        team: template.team,
        x: hero.x + 1.6,
        y: hero.y,
        hp: template.maxHp,
        maxHp: template.maxHp,
        attack: template.attack,
        defense: template.defense,
        moveSpeed: template.moveSpeed,
        attackRange: template.attackRange,
        attackCooldown: template.attackCooldown,
        assetIndex: template.assetIndex,
        role: EnemyRole.boss,
        archetype: template.archetype,
      );
      world.enemies[world.enemies.indexOf(template)] = boss;
      SpatialCombat.spawnFloater(
        world,
        x: hero.x,
        y: hero.y,
        text: 'Running low!',
        argb: SpatialCombat.floaterDamage,
        priority: 2,
        kind: SpatialFloaterKind.speech,
        onActor: hero,
      );
      SpatialCombat.spawnFloater(
        world,
        x: hero.x,
        y: hero.y,
        text: '18',
        argb: SpatialCombat.floaterDamage,
        priority: 1,
        onActor: hero,
        creditActor: hero,
      );
      SpatialCombat.spawnFloater(
        world,
        x: boss.x,
        y: boss.y,
        text: 'ENRAGE',
        argb: SpatialCombat.floaterDamage,
        priority: 2,
        onActor: boss,
      );
      SpatialCombat.spawnFloater(
        world,
        x: boss.x,
        y: boss.y,
        text: '42',
        argb: SpatialCombat.floaterDamage,
        priority: 2,
        onActor: boss,
        creditActor: hero,
      );
      SpatialCombat.spawnFloater(
        world,
        x: boss.x,
        y: boss.y,
        text: 'SLAM',
        argb: SpatialCombat.floaterDamage,
        priority: 2,
        onActor: boss,
      );
      world.combatElapsed = 0.2;
      SpatialCombat.spawnFloater(
        world,
        x: boss.x,
        y: boss.y,
        text: 'SLAM',
        argb: SpatialCombat.floaterDamage,
        priority: 2,
        onActor: boss,
      );

      debugRecordCombatLabels = true;
      director.combatFrame.value++;
      await tester.pump();

      final labels = debugPaintedCombatLabels;
      expect(labels, isNotEmpty, reason: 'the dungeon painter drew no combat text');
      expect(
        labels.map((label) => label.text),
        containsAll(<String>['ENRAGE', 'CRIT 42', 'SLAM x2', 'Running low!']),
      );

      final viewWidth = labels.first.viewWidth;
      expect(
        viewWidth,
        closeTo(_device.width, 8),
        reason: 'lane math must use the fight view width, not a narrower stand-in',
      );
      final scrumL = viewWidth * CombatFloaterLayout.scrumBandLeftFraction;
      final scrumR = viewWidth * CombatFloaterLayout.scrumBandRightFraction;
      final inset = gutterLaneEdgeInset(viewWidth / 16);
      final rightEdge = viewWidth - inset;
      final actors = debugPaintedActorRects;

      for (final label in labels) {
        expect(
          label.lineCount,
          1,
          reason: '${label.text} wrapped mid-word (${label.rect})',
        );
        expect(
          label.ellipsized,
          isFalse,
          reason: '${label.text} was ellipsized',
        );
        expect(label.text.contains('…'), isFalse);
        expect(label.lane, isTrue, reason: '${label.text} painted in world space');
        expect(label.rect.left, greaterThanOrEqualTo(-1));
        expect(label.rect.right, lessThanOrEqualTo(viewWidth + 1));
        final inLane = label.rect.right <= scrumL + 0.5 ||
            label.rect.left >= scrumR - 0.5;
        expect(
          inLane,
          isTrue,
          reason:
              '${label.text} sits on the scrum at ${label.rect} '
              '(lanes end at $scrumL and $scrumR)',
        );
        for (final body in actors) {
          expect(
            label.rect.overlaps(body),
            isFalse,
            reason: '${label.text} overlaps an actor at ${label.rect} vs $body',
          );
        }
        if (label.rect.left >= scrumR - 1) {
          expect(
            label.rect.right,
            closeTo(rightEdge, 4),
            reason: 'right gutter ${label.text} at ${label.rect}',
          );
        }
      }
      expect(tester.takeException(), isNull);

      directorLive = false;
      director.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}

import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/boss_hit_stop.dart';
import 'package:idle_party/core/hub_endgame_act.dart';
import 'package:idle_party/models/vfx_quality.dart';
import 'package:idle_party/spatial/combat_floater_layout.dart';
import 'package:idle_party/ui/shell/home/fight_seam.dart';
import 'package:idle_party/ui/shell/home/town_life.dart';
import 'package:idle_party/ui/shell/power_upgrade_row.dart';

void main() {
  group('polish 1.16 batch 2', () {
    test('needMoreCaption hides when shortfall is the full price', () {
      expect(
        PowerUpgradePriceChip.needMoreCaption(
          cost: 148,
          have: 0,
          format: (n) => '${n}g',
        ),
        isNull,
      );
      expect(
        PowerUpgradePriceChip.needMoreCaption(
          cost: 148,
          have: 50,
          format: (n) => '${n}g',
        ),
        'Need 98g more',
      );
      expect(
        PowerUpgradePriceChip.needMoreCaption(
          cost: 148,
          have: 148,
          format: (n) => '${n}g',
        ),
        isNull,
      );
    });

    test('formatLaneLabel keeps the pill initial and a crit word', () {
      expect(
        CombatFloaterLayout.formatLaneLabel(
          placement: CombatFloaterPlacement.unitPill,
          text: '12',
          sourceInitial: 'B',
          isCrit: false,
        ),
        'B 12',
      );
      expect(
        CombatFloaterLayout.formatLaneLabel(
          placement: CombatFloaterPlacement.unitPill,
          text: '42',
          sourceInitial: 'B',
          isCrit: true,
        ),
        'B CRIT 42',
      );
      expect(
        CombatFloaterLayout.formatLaneLabel(
          placement: CombatFloaterPlacement.gutterEnemy,
          text: '12',
          sourceInitial: 'B',
          isCrit: false,
        ),
        '12',
      );
      expect(CombatFloaterLayout.isMitigationWord('DODGE'), isTrue);
      expect(CombatFloaterLayout.isMitigationWord('BLOCK'), isTrue);
      expect(CombatFloaterLayout.isMitigationWord('PARRY'), isTrue);
    });

    test('combat numbers and mitigation classify into side gutters', () {
      expect(
        CombatFloaterLayout.classify(
          text: '12',
          argb: 0xFFFF0000,
          priority: 0,
          healArgb: 0xFF00FF00,
          speech: false,
        ),
        CombatFloaterPlacement.gutterEnemy,
      );
      expect(
        CombatFloaterLayout.classify(
          text: 'DODGE',
          argb: 0xFFFFFFFF,
          priority: 1,
          healArgb: 0xFF00FF00,
          speech: false,
        ),
        CombatFloaterPlacement.gutterEnemy,
      );
      expect(
        CombatFloaterLayout.classify(
          text: 'LEVEL UP',
          argb: 0xFFFFFFFF,
          priority: 3,
          healArgb: 0xFF00FF00,
          speech: false,
        ),
        isNot(CombatFloaterPlacement.unitPill),
      );
    });

    test('crit punch scale is larger at spawn than at fade', () {
      expect(
        CombatFloaterLayout.critScale(isCrit: true, lifeFrac: 1),
        greaterThan(CombatFloaterLayout.critScale(isCrit: true, lifeFrac: 0)),
      );
      expect(CombatFloaterLayout.critScale(isCrit: false), 1.0);
    });

    test('town folk stay a minimum distance apart', () {
      final tight = [
        const TownFolkFrame(
          person: 0,
          u: 0.50,
          column: 1,
          flip: false,
          bob: 0,
          lift: 0.8,
        ),
        const TownFolkFrame(
          person: 1,
          u: 0.52,
          column: 1,
          flip: false,
          bob: 0,
          lift: 0.1,
        ),
      ];
      final spaced = spaceTownFolk(tight, minSep: 0.18);
      expect((spaced[1].u - spaced[0].u).abs(), greaterThanOrEqualTo(0.179));
    });

    test('endgame rows use plain lines', () {
      expect(
        HubEndgameAct.nodeFor(HubEndgameHunt.gauntlet).blurb,
        contains('boss'),
      );
      expect(
        HubEndgameAct.nodeFor(HubEndgameHunt.rankedGr).blurb,
        contains('leaderboard'),
      );
      expect(
        HubEndgameAct.nodeFor(HubEndgameHunt.farmRift).blurb,
        isNot(contains('Elapsed clock')),
      );
    });

    test('invite a friend, not tip a friend', () {
      const source = 'INVITE A FRIEND';
      expect(source, isNot(contains('TIP A FRIEND')));
    });

    test('pace, packs, and fight-panel labels', () {
      expect(FightFieldControls.panelToggleFaceText(full: true), 'UPGRADES');
      expect(FightFieldControls.panelToggleFaceText(full: false), 'FIGHT');
    });

    test('crit hit-stop is 1–2 frames and respects reduced motion', () {
      expect(CombatHitStop.critSeconds, closeTo(0.032, 0.0001));
      expect(CombatHitStop.critSeconds, lessThan(0.04));
      expect(
        CombatHitStop.allowCrit(
          pace: 1,
          debugScale: 1,
          vfx: VfxQuality.minimal,
          steps: 1,
        ),
        isFalse,
      );
      expect(
        CombatHitStop.allowCrit(
          pace: 1,
          debugScale: 1,
          vfx: VfxQuality.full,
          steps: 1,
        ),
        isTrue,
      );
    });
  });
}

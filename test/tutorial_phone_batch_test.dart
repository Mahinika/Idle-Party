import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/tutorial_machine.dart';
import 'package:idle_party/core/tutorial_progress.dart';
import 'package:idle_party/spatial/combat_floater_layout.dart';
import 'package:idle_party/spatial/spatial_combat.dart';
import 'package:idle_party/spatial/tile_map.dart';

void main() {
  test('legacy skipped status reopens without settings flag', () {
    var state = GameLogic.createInitialState().copyWith(
      tutorialProgress: TutorialProgress.newGame.copyWith(
        status: TutorialStatus.skipped,
        fastForwarded: true,
        settled: [...TutorialSteps.all],
        skippedViaSettings: false,
      ),
    );
  state = TutorialMachine.sync(state).state;
    expect(state.tutorialProgress.status, TutorialStatus.active);
    expect(state.tutorialProgress.skippedViaSettings, isFalse);
  });

  test('at most two contextual lessons before a floor gap', () {
    var state = GameLogic.createInitialState().copyWith(
      ascensionLevel: 1,
      highestFloorCleared: 3,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        status: TutorialStatus.completed,
        settled: [...TutorialSteps.chain, ...TutorialSteps.lessons],
        started: true,
        fastForwarded: true,
        shopTipSeen: true,
        craftTipSeen: true,
        lessonBurstCount: 2,
        lessonGapAnchorMs: DateTime.now().millisecondsSinceEpoch,
        lessonGapAnchorFloor: 3,
      ),
    );
    state = state.copyWith(
      tutorialProgress: state.tutorialProgress.copyWith(
        settled: state.tutorialProgress.settled
            .where((id) => id != TutorialSteps.scrollsDaily)
            .toList(),
      ),
    );
    expect(TutorialPresenter.card(state), isNull);
    state = TutorialMachine.noteFloorClear(state).state;
    expect(state.tutorialProgress.lessonBurstCount, 0);
  });

  test('combat numbers classify to gutters not actor pills', () {
    final party = CombatFloaterLayout.classify(
      text: 'DODGE',
      argb: SpatialCombat.floaterDamage,
      priority: 2,
      healArgb: SpatialCombat.floaterHeal,
      speech: false,
      target: CombatFloaterTarget.party,
    );
    expect(party, CombatFloaterPlacement.gutterParty);
    final world = SpatialWorld(
      map: TileMap(
        cols: 8,
        rows: 8,
        tiles: List.filled(64, TileKind.floor),
        spawnPoints: const [(1, 1)],
        exitPoint: (6, 6),
        enemySpawns: const [(4, 4)],
      ),
      heroes: const [],
      enemies: const [],
      projectiles: const [],
      groundLoot: const [],
      isTreasure: false,
    );
    SpatialCombat.spawnFloater(
      world,
      x: 4,
      y: 4,
      text: '12',
      argb: SpatialCombat.floaterDamage,
    );
    expect(world.floaters.single.placement.isGutter, isTrue);
    expect(world.floaters.single.x, CombatFloaterLayout.laneRightX);
  });
}
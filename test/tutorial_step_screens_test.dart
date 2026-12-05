import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/home_layout.dart';
import 'package:idle_party/core/menu_router.dart';
import 'package:idle_party/core/tutorial_machine.dart';
import 'package:idle_party/core/tutorial_progress.dart';
import 'package:idle_party/core/tutorial_screen.dart';

/// Synthetic screens for every chain step and representative lessons.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final targets = <String>[
    ...TutorialSteps.chain,
    TutorialSteps.farmOrPush,
    TutorialSteps.townReturn,
    TutorialSteps.townVault,
    TutorialSteps.godHand,
    TutorialSteps.scrollsDaily,
  ];

  for (final stepId in targets) {
    for (final screen in _ScreenFixtures.all) {
      test('${screen.label} · $stepId modal and OK dismiss', () {
        final router = MenuRouter();
        addTearDown(router.dispose);
        var state = screen.state(stepId);
        final expectModal = screen.expectsModal(stepId);
        final hasAnchor = screen.hasAnchor;

        final before = TutorialPresenter.card(
          state,
          router: router,
          hasAnchor: hasAnchor,
        );
        if (!expectModal) {
          expect(before?.id, isNot(stepId));
        } else {
          expect(before?.id, stepId);
        }

        if (before?.id != stepId) {
          return;
        }

        final scene = TutorialScreen.sceneKey(state, router: router);
        final ack = TutorialSteps.isLesson(stepId)
            ? TutorialMachine.dismissTip(state, stepId, router: router)
            : TutorialMachine.acknowledgeCard(state, stepId, router: router);
        state = ack.state;
        expect(
          TutorialScreen.modalHiddenOnScene(
            state.tutorialProgress,
            stepId,
            scene,
          ),
          isTrue,
        );
        final reshow = TutorialPresenter.card(
          state,
          router: router,
          hasAnchor: hasAnchor,
        );
        expect(reshow?.id, isNot(stepId));

        final moved = screen.advanceScene(state);
        final again = TutorialPresenter.card(
          moved,
          router: router,
          hasAnchor: hasAnchor,
        );
        if (screen.expectsModalAfterSceneChange(stepId)) {
          expect(again?.id, stepId);
        } else {
          expect(again?.id, isNot(stepId));
        }
      });
    }
  }

  test('godHand in town shows enter nudge not 5/5 modal', () {
    final router = MenuRouter();
    addTearDown(router.dispose);
    final state = GameLogic.createInitialState().copyWith(
      homeLayout: HomeLayout.home,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        stepId: TutorialSteps.godHand,
        started: true,
        fastForwarded: true,
        settled: [
          TutorialSteps.enterCave,
          TutorialSteps.watchFight,
          TutorialSteps.reachBoss,
          TutorialSteps.beatBoss,
          TutorialSteps.trainPower,
          TutorialSteps.wearGear,
        ],
      ),
    );
    expect(
      TutorialPresenter.card(state, router: router, hasAnchor: (_) => true),
      isNull,
    );
    expect(
      TutorialPresenter.enterNudge(state, router: router, hasAnchor: (_) => true),
      isNotNull,
    );
  });

  test('townReturn waits until TRAIN dismissed in first session', () {
    var state = GameLogic.createInitialState().copyWith(
      bossVictories: 1,
      homeLayout: HomeLayout.home,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        started: true,
        fastForwarded: true,
        settled: const [
          TutorialSteps.enterCave,
          TutorialSteps.watchFight,
          TutorialSteps.reachBoss,
          TutorialSteps.beatBoss,
        ],
      ),
    );
    expect(
      TutorialPresenter.card(state)?.id,
      isNot(TutorialSteps.townReturn),
    );
  });
}

typedef _AnchorProbe = bool Function(String stepId);

class _ScreenFixture {
  const _ScreenFixture({
    required this.label,
    required this.state,
    required this.expectsModal,
    required this.hasAnchor,
    this.advanceScene = _sameScene,
    this.expectsModalAfterSceneChange = _never,
  });

  final String label;
  final GameState Function(String stepId) state;
  final bool Function(String stepId) expectsModal;
  final _AnchorProbe hasAnchor;
  final GameState Function(GameState state) advanceScene;
  final bool Function(String stepId) expectsModalAfterSceneChange;
}

GameState _sameScene(GameState s) => s;

bool _never(String _) => false;

bool _hubAnchor(String id) =>
    id == TutorialSteps.trainPower ||
    id == TutorialSteps.enterCave ||
    id == TutorialSteps.wearGear;

bool _caveAnchor(String id) =>
    id == TutorialSteps.godHand ||
    id == TutorialSteps.watchFight ||
    id == TutorialSteps.reachBoss ||
    id == TutorialSteps.beatBoss;

GameState _hubForStep(String stepId) {
  if (stepId == TutorialSteps.enterCave) {
    return GameLogic.createInitialState().copyWith(
      homeLayout: HomeLayout.home,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        stepId: stepId,
        started: true,
        fastForwarded: true,
      ),
    );
  }
  return GameLogic.createInitialState().copyWith(
    homeLayout: HomeLayout.home,
    bossVictories: 1,
    tutorialProgress: TutorialProgress.newGame.copyWith(
      stepId: stepId,
      started: true,
      fastForwarded: true,
      settled: const [
        TutorialSteps.enterCave,
        TutorialSteps.watchFight,
        TutorialSteps.reachBoss,
        TutorialSteps.beatBoss,
      ],
    ),
  );
}

GameState _caveStep(String stepId) {
  return GameLogic.enterDungeon(GameLogic.createInitialState()).copyWith(
    tutorialProgress: TutorialProgress.newGame.copyWith(
      stepId: stepId,
      started: true,
      fastForwarded: true,
      watchFightMs: TutorialMachine.watchFightMs,
      settled: switch (stepId) {
        TutorialSteps.godHand => [
            TutorialSteps.enterCave,
            TutorialSteps.watchFight,
            TutorialSteps.reachBoss,
            TutorialSteps.beatBoss,
            TutorialSteps.trainPower,
            TutorialSteps.wearGear,
          ],
        TutorialSteps.wearGear => const [
            TutorialSteps.enterCave,
            TutorialSteps.watchFight,
            TutorialSteps.reachBoss,
            TutorialSteps.beatBoss,
            TutorialSteps.trainPower,
          ],
        _ => const [TutorialSteps.enterCave],
      },
    ),
  );
}

bool _expectsHubModal(String stepId) =>
    stepId == TutorialSteps.trainPower ||
    stepId == TutorialSteps.enterCave ||
    stepId == TutorialSteps.wearGear;

bool _expectsCaveModal(String stepId) =>
    stepId == TutorialSteps.watchFight ||
    stepId == TutorialSteps.reachBoss ||
    stepId == TutorialSteps.beatBoss ||
    stepId == TutorialSteps.godHand;

GameState _hubToCave(GameState state) =>
    GameLogic.enterDungeon(state.copyWith(inDungeon: false));

abstract final class _ScreenFixtures {
  static final all = <_ScreenFixture>[
    _ScreenFixture(
      label: 'hub',
      state: _hubForStep,
      expectsModal: _expectsHubModal,
      hasAnchor: _hubAnchor,
      advanceScene: _hubToCave,
      expectsModalAfterSceneChange: (id) =>
          id == TutorialSteps.godHand || id == TutorialSteps.watchFight,
    ),
    _ScreenFixture(
      label: 'cave',
      state: _caveStep,
      expectsModal: _expectsCaveModal,
      hasAnchor: _caveAnchor,
      advanceScene: (s) => s.copyWith(
        tutorialProgress: s.tutorialProgress.copyWith(
          cardHiddenOnScene: const {},
          cardDismissedScene: const {},
          cardDismissed: const [],
        ),
      ),
    ),
  ];
}
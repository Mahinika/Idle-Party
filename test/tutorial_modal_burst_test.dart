import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/menu_router.dart';
import 'package:idle_party/core/tutorial_machine.dart';
import 'package:idle_party/core/tutorial_prompt_queue.dart';
import 'package:idle_party/core/tutorial_progress.dart';

/// Town unlock can queue many lessons at once; only two modals may run back
/// to back before a calm moment (next town visit / floor clear / 20s gap).
void main() {
  test('modal gap closes after two consecutive dismissals', () {
    final state = GameLogic.createInitialState().copyWith(
      highestFloorCleared: 4,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        started: true,
        lessonBurstCount: 2,
        lessonGapAnchorMs: DateTime.now().millisecondsSinceEpoch,
        lessonGapAnchorFloor: 4,
      ),
    );
    expect(
      TutorialPromptQueue.modalGapOpen(state.tutorialProgress, state),
      isFalse,
    );
  });

  test('at most two lesson cards dismiss in one calm window', () {
    final router = MenuRouter();
  addTearDown(router.dispose);
    var state = GameLogic.createInitialState().copyWith(
      inDungeon: false,
      homePanelFull: false,
      highestFloorCleared: 4,
      bossVictories: 2,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        started: true,
        settled: [...TutorialSteps.chain],
      ),
    );
    var shown = 0;
    for (var i = 0; i < 12; i++) {
      final card = TutorialPresenter.card(state, router: router);
      if (card == null) break;
      if (!TutorialSteps.isLesson(card.id) &&
          card.id != TutorialSteps.shopTip &&
          card.id != TutorialSteps.craftTip) {
        break;
      }
      state = TutorialMachine.dismissTip(
        state,
        card.id,
        router: router,
      ).state;
      shown++;
    }
    expect(shown, lessThanOrEqualTo(2));
    expect(
      TutorialPromptQueue.modalGapOpen(state.tutorialProgress, state),
      isFalse,
    );
  });

  test('cave walk-home: train card, achievement toast, town TIP respect cap', () {
    final router = MenuRouter();
    addTearDown(router.dispose);
    var state = GameLogic.createInitialState().copyWith(
      inDungeon: false,
      bossVictories: 1,
      highestFloorCleared: 2,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        started: true,
        stepId: TutorialSteps.trainPower,
        settled: const [
          TutorialSteps.enterCave,
          TutorialSteps.watchFight,
          TutorialSteps.reachBoss,
          TutorialSteps.beatBoss,
        ],
      ),
    );
    final trainCard = TutorialPresenter.card(state, router: router);
    expect(trainCard?.id, TutorialSteps.trainPower);
    state = TutorialMachine.acknowledgeCard(
      state,
      TutorialSteps.trainPower,
      router: router,
    ).state;
    expect(state.tutorialProgress.lessonBurstCount, 1);

    state = state.copyWith(
      tutorialProgress: TutorialPromptQueue.recordModalDismiss(
        state.tutorialProgress,
        TutorialPromptQueue.achievementToastBurstId,
        state,
      ),
    );
    expect(state.tutorialProgress.lessonBurstCount, 2);
    expect(TutorialPromptQueue.modalGapOpen(state.tutorialProgress, state), isFalse);
    expect(
      TutorialPresenter.card(state, router: router)?.id,
      isNot(TutorialSteps.townReturn),
    );

    state = TutorialMachine.notePromptCalm(state).state;
    expect(TutorialPromptQueue.modalGapOpen(state.tutorialProgress, state), isTrue);
  });

  test('first session floor clear does not reset the two-modal burst counter', () {
    var state = GameLogic.createInitialState().copyWith(
      inDungeon: true,
      highestFloorCleared: 1,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        started: true,
        lessonBurstCount: 2,
        lessonGapAnchorMs: DateTime.now().millisecondsSinceEpoch,
        lessonGapAnchorFloor: 0,
      ),
    );
    state = TutorialMachine.noteFloorClear(state).state;
    expect(state.tutorialProgress.lessonBurstCount, 2);
    state = TutorialMachine.notePromptCalm(state).state;
    expect(state.tutorialProgress.lessonBurstCount, 0);
  });

  test('achievement toast defers while train chain modal is on screen', () {
    final state = GameLogic.createInitialState().copyWith(
      tutorialProgress: TutorialProgress.newGame.copyWith(
        started: true,
        stepId: TutorialSteps.trainPower,
        settled: const [
          TutorialSteps.enterCave,
          TutorialSteps.watchFight,
          TutorialSteps.reachBoss,
          TutorialSteps.beatBoss,
        ],
      ),
    );
    expect(TutorialPresenter.card(state), isNotNull);
    expect(TutorialMachine.shouldDeferAchievementToast(state), isTrue);
  });
}
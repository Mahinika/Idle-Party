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
}
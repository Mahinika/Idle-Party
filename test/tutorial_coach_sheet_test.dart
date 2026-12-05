import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/home_layout.dart';
import 'package:idle_party/core/menu_router.dart';
import 'package:idle_party/core/tutorial_lessons.dart';
import 'package:idle_party/core/tutorial_machine.dart';
import 'package:idle_party/core/tutorial_progress.dart';
import 'package:idle_party/ui/first_session_tips.dart';

void main() {
  test('ENTER nudge waits while home gold sheet is open', () {
    final state = GameLogic.createInitialState().copyWith(
      homeLayout: HomeLayout.home,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        stepId: TutorialSteps.godHand,
        settled: [
          for (final s in TutorialSteps.chain)
            if (s != TutorialSteps.godHand) s,
        ],
      ),
      highestFloorCleared: 2,
      bossVictories: 1,
    );
    final router = MenuRouter()..noteHomeGoldSheetOpened(tab: 0);
    addTearDown(router.dispose);
    expect(TutorialPresenter.enterNudge(state, router: router), isNull);
    expect(FirstSessionTips.active(state, inDungeon: false, router: router),
        isNull);
    router.noteHomeGoldSheetClosed();
    expect(
      TutorialPresenter.enterNudge(state, router: router)?.text,
      contains('ENTER'),
    );
  });

  test('town MARKET lesson is inline while gold sheet is open', () {
    final state = GameLogic.createInitialState().copyWith(
      homeLayout: HomeLayout.home,
      highestFloorCleared: 2,
      bossVictories: 1,
      attackBonus: 1,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        status: TutorialStatus.active,
        settled: [
          ...TutorialSteps.chain,
          TutorialSteps.townReturn,
        ],
      ),
    );
    final router = MenuRouter()
      ..open(MenuRoute.gold, gold: GoldPanel.market);
    addTearDown(router.dispose);
    expect(
      TutorialPresenter.card(state, router: router),
      isNull,
      reason: 'no modal over an open sheet',
    );
    final inline = TutorialLessons.inlineSheetLesson(state, router);
    expect(inline?.id, TutorialSteps.townMarket);
    expect(inline!.text, contains('MARKET'));
  });
}
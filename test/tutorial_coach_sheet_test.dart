import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/home_layout.dart';
import 'package:idle_party/core/menu_router.dart';
import 'package:idle_party/core/tutorial_lessons.dart';
import 'package:idle_party/core/tutorial_machine.dart';
import 'package:idle_party/core/tutorial_screen.dart';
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

  test('train recovery in cave ignores vaultLesson latch without a sheet', () {
    final state = GameLogic.createInitialState().copyWith(
      inDungeon: true,
      homeLayout: HomeLayout.home,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        started: true,
        stepId: TutorialSteps.trainPower,
        settled: [
          for (final s in TutorialSteps.chain)
            if (s != TutorialSteps.trainPower) s,
        ],
      ),
    );
    final router = MenuRouter()..noteVaultOpened();
    addTearDown(router.dispose);
    final card = TutorialPresenter.card(state, router: router);
    final line = TutorialPresenter.recovery(state, router: router);
    expect(line?.text, isNot(contains('Close this sheet')));
    if (card == null) {
      expect(line?.text, contains('Leave the cave'));
    }
  });

  test('train step in the cave points at TRAIN, not out of the cave', () {
    final state = GameLogic.createInitialState().copyWith(
      inDungeon: true,
      homeLayout: HomeLayout.home,
      bossVictories: 1,
      highestFloorCleared: 2,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        started: true,
        stepId: TutorialSteps.trainPower,
        settled: [
          for (final s in TutorialSteps.chain)
            if (s != TutorialSteps.trainPower) s,
          TutorialSteps.trainAbout,
        ],
      ),
    );
    final router = MenuRouter();
    addTearDown(router.dispose);
    final card = TutorialPresenter.card(state, router: router);
    final line = TutorialPresenter.recovery(
      state,
      router: router,
      hasAnchor: (_) => false,
    );
    // The recovery line is the fallback, and it must not call the drawer a
    // sheet or send the party out of the cave.
    expect(line?.text, isNot(contains('Close this sheet')));
    expect(line?.text, isNot(contains('Leave the cave')));
    expect(line?.text, TutorialPresenter.trainInCave);
    expect(line?.anchor, 'train');
    // TRAIN is on screen under the fight: the step card shows right here.
    expect(card?.id, TutorialSteps.trainPower);
    expect(card?.text, TutorialPresenter.trainInCave);
    expect(card?.text, isNot(contains('MARKET')));
    // No TRAIN button laid out yet: no card, the line still names TRAIN.
    final hidden = TutorialPresenter.card(
      state,
      router: router,
      hasAnchor: (_) => false,
    );
    expect(hidden?.id, isNot(TutorialSteps.trainPower));
  });

  test('shop tip card schedules after the upgrade drawer closes', () {
    final state = GameLogic.createInitialState().copyWith(
      inDungeon: true,
      homePanelFull: true,
      bossVictories: 1,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        status: TutorialStatus.completed,
        shopTipSeen: false,
        craftTipSeen: true,
      ),
    );
    final router = MenuRouter();
    addTearDown(router.dispose);
    expect(TutorialPresenter.card(state, router: router), isNull);
    expect(
      TutorialPresenter.card(
        state.copyWith(homePanelFull: false),
        router: router,
      ),
      isNotNull,
    );
  });

  test('CAMP MAP ESSENCE lesson tips wait while the upgrade drawer is open', () {
    final state = GameLogic.createInitialState().copyWith(
      inDungeon: false,
      homePanelFull: true,
    );
    final router = MenuRouter();
    addTearDown(router.dispose);
    for (final id in [
      TutorialSteps.campAbout,
      TutorialSteps.mapAbout,
      TutorialSteps.essenceAbout,
    ]) {
      expect(
        TutorialScreen.modalChromeClear(
          state,
          router: router,
          stepId: id,
        ),
        isFalse,
        reason: id,
      );
      expect(
        TutorialScreen.modalChromeClear(
          state.copyWith(homePanelFull: false),
          router: router,
          stepId: id,
        ),
        isTrue,
        reason: id,
      );
    }
  });

  test('modal tips wait while the upgrade drawer is open', () {
    final state = GameLogic.createInitialState().copyWith(
      inDungeon: true,
      homePanelFull: true,
    );
    final router = MenuRouter();
    addTearDown(router.dispose);
    expect(router.tutorialModalBlocked(state), isTrue);
    expect(
      TutorialScreen.modalChromeClear(
        state,
        router: router,
        stepId: TutorialSteps.shopTip,
      ),
      isFalse,
    );
    expect(
      TutorialScreen.modalChromeClear(
        state.copyWith(homePanelFull: false),
        router: router,
        stepId: TutorialSteps.shopTip,
      ),
      isTrue,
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
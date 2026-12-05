import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/ad_consent_tutorial_gate.dart';
import 'package:idle_party/core/ad_rewarded.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/tutorial_progress.dart';

void main() {
  tearDown(AdRewarded.debugReset);

  GameState townState({
    required TutorialProgress tutorialProgress,
    int lessonBurstCount = 0,
  }) {
    return GameLogic.createInitialState().copyWith(
      tutorialProgress: tutorialProgress.copyWith(
        lessonBurstCount: lessonBurstCount,
      ),
    );
  }

  test('fresh save blocks consent until tutorial completed and God Hand settled',
      () {
    final mid = townState(
      tutorialProgress: TutorialProgress.newGame.copyWith(
        status: TutorialStatus.active,
        stepId: TutorialSteps.beatBoss,
        started: true,
      ),
    );
    expect(AdConsentTutorialGate.guidedTutorialFinished(mid), isFalse);
    expect(AdConsentTutorialGate.mayPresentConsent(mid), isFalse);

    final done = townState(
      tutorialProgress: TutorialProgress.newGame.copyWith(
        status: TutorialStatus.completed,
        started: true,
        settled: [...TutorialSteps.chain],
      ),
    );
    expect(AdConsentTutorialGate.guidedTutorialFinished(done), isTrue);
    expect(AdConsentTutorialGate.mayPresentConsent(done), isTrue);
  });

  test('new-game consent waits for burst 0 on calm hub', () {
    final done = townState(
      tutorialProgress: TutorialProgress.newGame.copyWith(
        status: TutorialStatus.completed,
        settled: [...TutorialSteps.chain],
      ),
      lessonBurstCount: 2,
    );
    expect(AdConsentTutorialGate.guidedTutorialFinished(done), isTrue);
    expect(AdConsentTutorialGate.mayPresentConsent(done), isFalse);
  });

  test('existing cohort is not held for first-session completion', () {
    final veteran = townState(
      tutorialProgress: TutorialProgress.existingGame.copyWith(
        status: TutorialStatus.active,
        stepId: TutorialSteps.enterCave,
      ),
    );
    expect(AdConsentTutorialGate.guidedTutorialFinished(veteran), isTrue);
    expect(AdConsentTutorialGate.mayPresentConsent(veteran), isTrue);
  });

  test('deferred consent does not run during active new-game tutorial', () {
  final director = GameDirector.preview(
    initialState: GameLogic.createInitialState().copyWith(
      tutorialProgress: TutorialProgress.newGame.copyWith(
        status: TutorialStatus.active,
        stepId: TutorialSteps.watchFight,
        started: true,
      ),
    ),
  );
  director.deferAdConsentUntilCalm();
  director.maybePresentDeferredAdConsent();
  expect(AdRewarded.presentConsentCalls, 0);
  expect(director.pendingAdConsent, isTrue);
  director.dispose();
});

  test('deferred consent runs after tutorial completion on calm hub', () {
    final director = GameDirector.preview(
      initialState: GameLogic.createInitialState().copyWith(
        tutorialProgress: TutorialProgress.newGame.copyWith(
          status: TutorialStatus.completed,
          started: true,
          settled: [...TutorialSteps.chain],
        ),
      ),
    );
    director.deferAdConsentUntilCalm();
    director.maybePresentDeferredAdConsent();
    expect(AdRewarded.presentConsentCalls, 1);
    expect(director.pendingAdConsent, isFalse);
    director.dispose();
  });

  test('skipped tutorial allows consent like a finished save', () {
    final skipped = townState(
      tutorialProgress: TutorialProgress.newGame.copyWith(
        status: TutorialStatus.skipped,
        skippedViaSettings: true,
      ),
    );
    expect(AdConsentTutorialGate.mayPresentConsent(skipped), isTrue);
  });
}
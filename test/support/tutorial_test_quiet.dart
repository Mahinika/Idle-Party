import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/tutorial_progress.dart';

TutorialProgress tutorialQuietForHarness() {
  return TutorialProgress.existingGame.copyWith(
    status: TutorialStatus.skipped,
    started: true,
    skippedViaSettings: true,
    shopTipSeen: true,
    craftTipSeen: true,
  );
}

extension TutorialQuietHarness on GameState {
  GameState withoutTutorialCards() {
    return copyWith(tutorialProgress: tutorialQuietForHarness());
  }
}
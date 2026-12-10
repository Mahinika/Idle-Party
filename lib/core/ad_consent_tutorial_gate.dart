import 'game_state.dart';
import 'remote_tune.dart';
import 'tutorial_progress.dart';
import 'tutorial_prompt_queue.dart';

/// When the UMP consent form may run relative to the guided tutorial.
abstract final class AdConsentTutorialGate {
  /// True when guided first-session players have finished the chain (God Hand).
  static bool guidedTutorialFinished(GameState state) {
    if (!RemoteTune.tutorialEnabled) return true;
    final progress = state.tutorialProgress;
    if (progress.cohort == TutorialProgress.cohortExisting) return true;
    if (progress.status == TutorialStatus.skipped) return true;
    return progress.status == TutorialStatus.completed &&
        progress.settledStep(TutorialSteps.godHand);
  }

  /// Hub is calm enough for consent: no modal burst chain, gap open.
  static bool hubCalmForConsent(GameState state) {
    final progress = state.tutorialProgress;
    if (progress.lessonBurstCount != 0) return false;
    return TutorialPromptQueue.modalGapOpen(progress, state);
  }

  /// All gates for [AdRewarded.presentConsentIfNeeded] on a calm hub/fight.
  static bool mayPresentConsent(GameState state) {
    if (!guidedTutorialFinished(state)) return false;
    if (!hubCalmForConsent(state)) return false;
    return true;
  }
}

import 'remote_tune.dart';
import 'game_state.dart';
import 'tutorial_progress.dart';

/// First-session modal pacing for tutorial cards, tips, and lessons.
abstract final class TutorialPromptQueue {
  static const int maxConsecutiveFirstSession = 2;
  static const int firstSessionChainTotal = 4;

  /// Counts toward the two-in-a-row cap like a dismissed tutorial modal.
  static const String achievementToastBurstId = '_achievement_toast';

  /// Brand-new cohort still walking the guided chain.
  static bool firstSession(GameState state) {
    final progress = state.tutorialProgress;
    return progress.cohort == TutorialProgress.cohortNew &&
        progress.status == TutorialStatus.active &&
        progress.started;
  }

  /// Up to two modals in a row, then wait for a calm moment (floor clear,
  /// town visit, or the existing 20s gap). Applies to every guided modal
  /// (chain, lessons, shop/craft tips) while the tutorial is enabled.
  static bool modalGapOpen(TutorialProgress progress, GameState state) {
    if (!RemoteTune.tutorialEnabled) return true;
    if (progress.lessonBurstCount < maxConsecutiveFirstSession) return true;
    final elapsed =
        DateTime.now().millisecondsSinceEpoch - progress.lessonGapAnchorMs;
    if (elapsed >= 20000) return true;
    if (state.highestFloorCleared > progress.lessonGapAnchorFloor) {
      return true;
    }
    return false;
  }

  /// Hub startup cards (notify, discord, review) must not chain after tips.
  static bool hubStartupModalAllowed(
    TutorialProgress progress,
    GameState state,
  ) {
    if (!modalGapOpen(progress, state)) return false;
    return progress.lessonBurstCount == 0;
  }

  static bool repeatsBackToBack(String id, TutorialProgress progress) {
    final last = progress.lastModalCardId;
    if (last.isEmpty) return false;
    return last == id;
  }

  /// Hub tips like SCROLLS/FARM/CAMP wait until God Hand is done. Building
  /// cards keep their open-building rules on the live chain.
  /// Town square TIP waits until TRAIN step 4 has been dismissed once.
  static bool deferTownSquareLesson(
    GameState state,
    TutorialProgress progress,
  ) {
    if (!firstSession(state)) return false;
    if (progress.settledStep(TutorialSteps.townReturn)) return false;
    if (progress.settledStep(TutorialSteps.trainPower)) return false;
    if (progress.cardHiddenOnScene.containsKey(TutorialSteps.trainPower)) {
      return false;
    }
    return true;
  }

  /// Boss TIPs wait until the first TRAIN detour is done. That keeps the
  /// cave→town walk to two modals (step 4 TRAIN, then town square TIP).
  static bool deferBossLessonsUntilTrainDetour(GameState state, String id) {
    if (!TutorialSteps.bossLessons.contains(id)) return false;
    if (!firstSession(state)) return false;
    return !state.tutorialProgress.settledStep(TutorialSteps.trainPower);
  }

  static bool deferLessonUntilChainSettled(String id, GameState state) {
    if (!firstSession(state)) return false;
    if (TutorialSteps.bossLessons.contains(id)) return false;
    if (id == TutorialSteps.townReturn ||
        id == TutorialSteps.trainAbout ||
        id == TutorialSteps.heroesAbout) {
      return false;
    }
    if (TutorialSteps.isTownBuilding(id)) return false;
    final progress = state.tutorialProgress;
    if (progress.settledStep(TutorialSteps.godHand)) return false;
    return true;
  }

  static bool suppressCraftMenuTip(GameState state) {
    final progress = state.tutorialProgress;
    if (!firstSession(state)) return false;
    if (progress.craftTipSeen) return true;
    if (progress.settledStep(TutorialSteps.townCraft)) return true;
    if (progress.shown.contains(TutorialSteps.townCraft)) return true;
    return false;
  }

  /// One stable "Step n of 4" label for the new-game chain (wear shares 4).
  static String? newGameChainCounter(String id) {
    final slot = switch (id) {
      TutorialSteps.enterCave => 1,
      TutorialSteps.watchFight => 2,
      TutorialSteps.reachBoss || TutorialSteps.beatBoss => 3,
      TutorialSteps.trainPower || TutorialSteps.wearGear => 4,
      // God Hand and FARM/PUSH are ordinary tips, not numbered steps. The
      // numbered tour ends at the first TRAIN buy (4 steps).
      _ => null,
    };
    if (slot == null) return null;
    return 'Step $slot of $firstSessionChainTotal';
  }

  static bool countsTowardBurst(String id) {
    if (id == achievementToastBurstId) return true;
    // Every modal OK (tips, lessons, chain cards, shop/craft) counts toward
    // the two-in-a-row cap. Ring-only hints are not modals. Boss pair stays
    // with the climb card without eating the town-lesson budget.
    if (TutorialSteps.bossLessons.contains(id)) return false;
    if (TutorialSteps.chain.contains(id) ||
        TutorialSteps.isLesson(id) ||
        id == TutorialSteps.shopTip ||
        id == TutorialSteps.craftTip ||
        id == TutorialSteps.farmOrPush) {
      return true;
    }
    return false;
  }

  static TutorialProgress recordModalDismiss(
    TutorialProgress progress,
    String id,
    GameState state,
  ) {
    final tagged = progress.copyWith(lastModalCardId: id);
    if (!RemoteTune.tutorialEnabled) return tagged;
    if (!countsTowardBurst(id)) return tagged;
    final burst = progress.lessonBurstCount + 1;
    final now = DateTime.now().millisecondsSinceEpoch;
    var next = tagged.copyWith(
      lessonBurstCount: burst,
      lessonGapAnchorMs: burst == 1 ? now : progress.lessonGapAnchorMs,
      lessonGapAnchorFloor: burst == 1
          ? state.highestFloorCleared
          : progress.lessonGapAnchorFloor,
    );
    if (id == TutorialSteps.townCraft) {
      next = next.copyWith(craftTipSeen: true);
    }
    return next;
  }

  static TutorialProgress resetModalBurst(
    TutorialProgress progress,
    GameState state,
  ) {
    if (progress.lessonBurstCount == 0 &&
        progress.lessonGapAnchorFloor == state.highestFloorCleared) {
      return progress;
    }
    return progress.copyWith(
      lessonBurstCount: 0,
      lessonGapAnchorMs: 0,
      lessonGapAnchorFloor: state.highestFloorCleared,
    );
  }
}

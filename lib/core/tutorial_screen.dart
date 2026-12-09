import 'game_logic.dart';
import 'game_state.dart';
import 'menu_router.dart';
import 'tutorial_progress.dart';

/// Where the player is for tutorial pacing. OK hides a modal until this changes.
abstract final class TutorialScreen {
  static String sceneKey(GameState state, {MenuRouter? router}) {
    final parts = <String>[
      state.inDungeon ? 'cave:${state.dungeonId}' : 'hub',
    ];
    if (router == null) return parts.join('|');
    if (router.homeGoldSheetOpen) {
      parts.add('goldSheet:${router.goldPanel.name}');
    }
    if (router.isOpen) {
      parts.add('sheet:${router.route.name}');
      if (router.route == MenuRoute.gold) {
        parts.add('gold:${router.goldPanel.name}');
      }
      if (router.route == MenuRoute.more) {
        parts.add('more:${router.moreSection.name}');
      }
      if (router.route == MenuRoute.gear) {
        parts.add('gear:${router.gearPanel.name}');
      }
    }
    if (router.vaultLesson) parts.add('vaultLesson');
    return parts.join('|');
  }

  /// SHOP and CRAFT-in-MENU are optional tips. Guided steps and lessons are not.
  static bool optionalHubTip(String? stepId) =>
      stepId == TutorialSteps.shopTip || stepId == TutorialSteps.craftTip;

  /// Modal tips and numbered lessons (counter TIP), including CAMP / MAP /
  /// ESSENCE about cards. None of these paint over an open sheet or the
  /// expanded hub action drawer.
  static bool tipCardDefersOpenChrome(String? stepId, {GameState? state}) {
    if (stepId == null) return false;
    if (state != null && state.inDungeon) {
      if (TutorialSteps.bossLessons.contains(stepId) ||
          stepId == TutorialSteps.trainAbout) {
        return false;
      }
    }
    if (optionalHubTip(stepId)) return true;
    return TutorialSteps.isLesson(stepId);
  }

  /// Guided chain steps only wait for a real menu, gold sheet, or hub
  /// SCROLLS. Tips and lessons also wait while [MenuRouter.tutorialModalBlocked].
  static bool modalChromeClear(
    GameState state, {
    MenuRouter? router,
    String? stepId,
  }) {
    if (router == null) return true;
    if (stepId == TutorialSteps.townVault &&
        router.vaultLesson &&
        !router.isOpen &&
        !router.homeGoldSheetOpen &&
        !router.hubPowerupsSheetOpen) {
      return true;
    }
    if (tipCardDefersOpenChrome(stepId, state: state)) {
      return !router.tutorialModalBlocked(state);
    }
    if (router.homeGoldSheetOpen || router.hubPowerupsSheetOpen) {
      return false;
    }
    if (router.isOpen) return false;
    return true;
  }

  /// Chain step belongs on cave vs hub.
  static bool stepWantsDungeon(String stepId) {
    return switch (stepId) {
      TutorialSteps.enterCave => false,
      TutorialSteps.watchFight ||
      TutorialSteps.reachBoss ||
      TutorialSteps.beatBoss ||
      TutorialSteps.trainAbout =>
        true,
      TutorialSteps.trainPower ||
      TutorialSteps.wearGear ||
      TutorialSteps.townReturn =>
        false,
      TutorialSteps.farmOrPush => true,
      TutorialSteps.godHand => true,
      TutorialSteps.shopTip || TutorialSteps.craftTip => false,
      TutorialSteps.offlineAway => false,
      _ => TutorialSteps.bossLessons.contains(stepId)
          ? true
          : TutorialSteps.isTownBuilding(stepId)
          ? false
          : false,
    };
  }

  /// True when the step may use a modal on this screen (target region exists).
  static bool targetPresent(
    String stepId,
    GameState state, {
    MenuRouter? router,
    required bool anchorRegistered,
  }) {
    // TRAIN sits under the fight. Almost no new player leaves the cave
    // (Dec 2026 data), so the first buy is offered right there when the
    // TRAIN button is on screen. Town still works for those who walk home.
    if (stepId == TutorialSteps.trainPower) {
      if (!state.inDungeon) return true;
      // TRAIN unlocks with the first boss (MenuTabs.showGold).
      return GameLogic.showDailyChase(state) && anchorRegistered;
    }
    if (stepWantsDungeon(stepId) != state.inDungeon) return false;
    if (TutorialSteps.isTownBuilding(stepId)) {
      return _buildingIsForeground(stepId, router);
    }
    if (stepId == TutorialSteps.enterCave || stepId == TutorialSteps.townReturn) {
      return !state.inDungeon;
    }
    if (stepId == TutorialSteps.wearGear) {
      return !state.inDungeon;
    }
    if (stepId == TutorialSteps.offlineAway) {
      return !state.inDungeon;
    }
    if (stepId == TutorialSteps.legendaryDrop) {
      return !state.inDungeon;
    }
    if (stepId == TutorialSteps.godHand) {
      return state.inDungeon &&
          anchorRegistered &&
          !state.isPartyDefeated;
    }
    if (TutorialSteps.bossLessons.contains(stepId)) {
      return state.inDungeon;
    }
    if (stepId == TutorialSteps.trainAbout) {
      return state.inDungeon;
    }
    if (stepId == TutorialSteps.watchFight ||
        stepId == TutorialSteps.reachBoss ||
        stepId == TutorialSteps.beatBoss) {
      return state.inDungeon;
    }
    return anchorRegistered;
  }

  static bool _buildingIsForeground(String id, MenuRouter? router) {
    if (router == null) return false;
    return switch (id) {
      TutorialSteps.townQuests =>
        router.route == MenuRoute.more &&
            router.moreSection == MoreSection.quests,
      TutorialSteps.townCraft =>
        router.route == MenuRoute.more &&
            router.moreSection == MoreSection.craft,
      TutorialSteps.townMarket =>
        router.route == MenuRoute.gold &&
            router.goldPanel == GoldPanel.market,
      TutorialSteps.townInn =>
        router.route == MenuRoute.gear &&
            router.gearPanel == GearPanel.roster,
      TutorialSteps.townVault =>
        router.vaultLesson &&
            !router.homeGoldSheetOpen &&
            !router.isOpen,
      _ => false,
    };
  }

  /// Non-modal pointer when the step waits for another screen.
  static String? enterCaveNudge(String stepId, GameState state) {
    if (state.inDungeon) return null;
    return switch (stepId) {
      TutorialSteps.godHand ||
      TutorialSteps.watchFight ||
      TutorialSteps.reachBoss ||
      TutorialSteps.beatBoss =>
        'ENTER opens the cave — your party fights there for loot and floors.',
      _ => null,
    };
  }

  static bool modalHiddenOnScene(
    TutorialProgress progress,
    String stepId,
    String scene,
  ) {
    if (progress.cardHiddenOnScene[stepId] == scene) return true;
    final dismissedAt = progress.cardDismissedScene[stepId];
    if (dismissedAt != null && dismissedAt.isNotEmpty) {
      return dismissedAt == scene;
    }
    if (progress.cardDismissedId(stepId)) {
      return true;
    }
    return false;
  }

  static TutorialProgress markModalHidden(
    TutorialProgress progress,
    String stepId,
    String scene,
  ) {
    return progress.copyWith(
      cardDismissed: progress.cardDismissed.contains(stepId)
          ? progress.cardDismissed
          : [...progress.cardDismissed, stepId],
      cardDismissedScene: {
        ...progress.cardDismissedScene,
        stepId: scene,
      },
      cardHiddenOnScene: {
        ...progress.cardHiddenOnScene,
        stepId: scene,
      },
    );
  }
}
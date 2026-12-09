import 'game_logic.dart';
import 'game_state.dart';
import 'menu_alerts.dart';
import 'menu_router.dart';
import 'remote_tune.dart';
import 'tutorial_lessons.dart';
import 'tutorial_progress.dart';
import 'tutorial_prompt_queue.dart';
import 'tutorial_screen.dart';

/// Per-step gold added straight to the wallet.
///
/// Robert approved option A on 2026-12-03: 5 gold a step, 10 for TRAIN,
/// 5 for the SHOP tip and 5 for the CRAFT tip. Ten occasions, 55 gold.
abstract final class TutorialRewards {
  static const int step = 5;
  static const int enterCave = step;
  static const int watchFight = step;
  static const int reachBoss = step;
  static const int beatBoss = step;
  static const int trainPower = 10;
  static const int wearGear = step;
  static const int farmOrPush = step;
  static const int godHand = step;
  static const int shopTip = step;
  static const int craftTip = step;

  /// 7 steps at 5, TRAIN at 10, and two tips at 5.
  static const int total = step * 7 + trainPower + shopTip + craftTip;

  static int table(String stepId) {
    return switch (stepId) {
      TutorialSteps.enterCave => enterCave,
      TutorialSteps.watchFight => watchFight,
      TutorialSteps.reachBoss => reachBoss,
      TutorialSteps.beatBoss => beatBoss,
      TutorialSteps.trainPower => trainPower,
      TutorialSteps.wearGear => wearGear,
      TutorialSteps.farmOrPush => farmOrPush,
      TutorialSteps.godHand => godHand,
      TutorialSteps.shopTip => shopTip,
      TutorialSteps.craftTip => craftTip,
      _ => 0,
    };
  }
}

/// How long the party must be fighting before [TutorialSteps.watchFight]
/// completes on its own.
const Duration tutorialWatchFight = Duration(milliseconds: 3500);

/// God Hand step 5/5 settles after this much fight time if the player has
/// not long-pressed or tapped the fist yet.
const Duration tutorialGodHandFight = Duration(milliseconds: 6500);

class TutorialEvent {
  const TutorialEvent(this.name, this.params);

  final String name;
  final Map<String, Object> params;
}

class TutorialOutcome {
  const TutorialOutcome(this.state, this.events, {this.walletGold = 0});

  final GameState state;
  final List<TutorialEvent> events;

  /// Gold added to the wallet in this outcome. Never lifetime combat gold.
  final int walletGold;

  static TutorialOutcome same(GameState state) =>
      TutorialOutcome(state, const []);
}

/// One analytics payload shared by every tutorial event.
abstract final class TutorialAnalyticsParams {
  static Map<String, Object> base({
    required String stepId,
    required String cohort,
    int? rewardAmount,
    bool? auto,
    String? tipId,
  }) {
    return <String, Object>{
      'step_id': stepId,
      'step_index': TutorialSteps.indexOf(stepId),
      'cohort': cohort == TutorialProgress.cohortNew
          ? TutorialProgress.cohortNew
          : TutorialProgress.cohortExisting,
      'reward_amount': ?rewardAmount,
      'auto': ?auto,
      'tip_id': ?tipId,
    };
  }
}

/// Pure tutorial rules. Credit and progress land on one [GameState].
abstract final class TutorialMachine {
  static const watchFightMs = 3500;
  static const godHandFightMs = 6500;

  /// Wallet only. Does not call [GameLogic.creditCombatGold] and does not
  /// touch [GameState.lifetimeGoldEarned], so `first_reward` and the
  /// early-tab checks stay tied to combat gold.
  static GameState creditWallet(GameState state, int amount) {
    if (amount <= 0) return state;
    return state.copyWith(gold: state.gold + amount);
  }

  static TutorialOutcome sync(GameState state) {
    if (!RemoteTune.tutorialEnabled) return TutorialOutcome.same(state);
    var progress = state.tutorialProgress;
    if (progress.status == TutorialStatus.skipped) {
      if (progress.skippedViaSettings) {
        return TutorialOutcome.same(state);
      }
      state = state.copyWith(
        tutorialProgress: _reopenLegacySkip(state, progress),
      );
      progress = state.tutorialProgress;
    }
    if (_unseenAutoFinish(progress)) {
      // The previous build marked a played save finished before any card
      // was shown. Open it again. Gold and the rest of the save stay.
      progress = progress.copyWith(
        status: TutorialStatus.active,
        fastForwarded: false,
      );
      state = state.copyWith(tutorialProgress: progress);
    } else if (progress.status == TutorialStatus.completed) {
      return TutorialOutcome.same(state);
    }

    var next = progress;
    var goldState = state;
    final events = <TutorialEvent>[];
    var wallet = 0;

    if (!next.fastForwarded) {
      final forwarded = _fastForward(goldState, next, events);
      goldState = forwarded.$1;
      next = forwarded.$2;
      wallet += forwarded.$3;
    }

    if (next.status == TutorialStatus.active) {
      final lived = _completeLive(goldState, next, events);
      goldState = lived.$1;
      next = lived.$2;
      wallet += lived.$3;
    }
    goldState = goldState.copyWith(tutorialProgress: next);
    goldState = _settlePassedLessons(goldState);
    next = goldState.tutorialProgress;
    final waived = _waiveFarmIfAlreadyLearned(goldState, next, events);
    goldState = waived.$1;
    next = waived.$2;

    if (!next.started) {
      next = next.copyWith(started: true);
      events.insert(
        0,
        TutorialEvent(
          'tutorial_start',
          TutorialAnalyticsParams.base(
            stepId: _startStep(next),
            cohort: next.cohort,
          ),
        ),
      );
    }

    if (next.status == TutorialStatus.completed &&
        progress.status != TutorialStatus.completed) {
      events.add(
        TutorialEvent(
          'tutorial_complete',
          TutorialAnalyticsParams.base(
            stepId: TutorialSteps.godHand,
            cohort: next.cohort,
          ),
        ),
      );
    }

    if (_sameProgress(next, state.tutorialProgress) &&
        goldState.gold == state.gold &&
        events.isEmpty) {
      return TutorialOutcome.same(state);
    }
    return TutorialOutcome(
      goldState.copyWith(tutorialProgress: next),
      events,
      walletGold: wallet,
    );
  }

  /// Fight time only. Background time must not be passed in.
  static TutorialOutcome addFightTime(GameState state, int dtMs) {
    if (dtMs <= 0 || !RemoteTune.tutorialEnabled) {
      return TutorialOutcome.same(state);
    }
    final progress = state.tutorialProgress;
    if (!progress.isActive || progress.stepId != TutorialSteps.watchFight) {
      return TutorialOutcome.same(state);
    }
    if (progress.settledStep(TutorialSteps.watchFight)) {
      return TutorialOutcome.same(state);
    }
    final stamped = state.copyWith(
      tutorialProgress: progress.copyWith(
        watchFightMs: progress.watchFightMs + dtMs,
      ),
    );
    return sync(stamped);
  }

  /// Fist tap or long-press during step 5/5. Pays once and hides the hint.
  static TutorialOutcome noteGodHandEngaged(
    GameState state, {
    bool auto = false,
  }) {
    if (!RemoteTune.tutorialEnabled) return TutorialOutcome.same(state);
    final progress = state.tutorialProgress;
    if (!progress.isActive || progress.stepId != TutorialSteps.godHand) {
      return TutorialOutcome.same(state);
    }
    if (progress.settledStep(TutorialSteps.godHand)) {
      return TutorialOutcome.same(state);
    }
    final events = <TutorialEvent>[];
    final granted = _grant(
      state,
      progress,
      TutorialSteps.godHand,
      amount: TutorialRewards.table(TutorialSteps.godHand),
      auto: auto,
      events: events,
    );
    return TutorialOutcome(
      granted.$1.copyWith(tutorialProgress: granted.$2),
      events,
      walletGold: granted.$3,
    );
  }

  /// FARM or PUSH tapped while the stuck card is up.
  ///
  /// Pays only when that card is on screen during an active tutorial.
  /// A finished tutorial, a card that was never up, and a second tap pay 0.
  /// The chain does not wait on this step.
  static TutorialOutcome noteFarmChoice(GameState state) {
    final progress = state.tutorialProgress;
    if (progress.status != TutorialStatus.active) {
      return TutorialOutcome.same(state);
    }
    if (progress.farmOrPushDone ||
        progress.settledStep(TutorialSteps.farmOrPush)) {
      return TutorialOutcome.same(state);
    }
    if (!isStuck(state)) return TutorialOutcome.same(state);
    if (TutorialPresenter.card(state)?.id != TutorialSteps.farmOrPush) {
      return TutorialOutcome.same(state);
    }
    final events = <TutorialEvent>[];
    final granted = _grantSide(
      state,
      progress,
      TutorialSteps.farmOrPush,
      amount: TutorialRewards.table(TutorialSteps.farmOrPush),
      auto: false,
      events: events,
    );
    final next = granted.$2.copyWith(farmOrPushDone: true);
    return TutorialOutcome(
      granted.$1.copyWith(tutorialProgress: next),
      events,
      walletGold: granted.$3,
    );
  }

  static TutorialOutcome skip(GameState state, {bool viaSettings = false}) {
    final progress = state.tutorialProgress;
    if (progress.status == TutorialStatus.skipped ||
        progress.status == TutorialStatus.completed) {
      return TutorialOutcome.same(state);
    }
    final from = progress.stepId;
    final settled = <String>{
      ...progress.settled,
      ...TutorialSteps.all,
      TutorialSteps.shopTip,
      TutorialSteps.craftTip,
      ...TutorialSteps.lessons,
      ...TutorialSteps.retiredLessons,
    };
    final next = progress.copyWith(
      status: TutorialStatus.skipped,
      fastForwarded: true,
      started: true,
      shopTipSeen: true,
      craftTipSeen: true,
      settled: settled.toList(),
      farmOrPushDone: true,
      skippedViaSettings: viaSettings,
      cardDismissed: const <String>[],
    );
    return TutorialOutcome(state.copyWith(tutorialProgress: next), [
      TutorialEvent(
        'tutorial_skip',
        TutorialAnalyticsParams.base(
          stepId: TutorialSteps.isKnown(from) ? from : TutorialSteps.enterCave,
          cohort: next.cohort,
          rewardAmount: 0,
        ),
      ),
    ]);
  }

  static TutorialOutcome noteImpression(GameState state, String id) {
    if (!RemoteTune.tutorialEnabled) return TutorialOutcome.same(state);
    if (!TutorialSteps.isKnownTipOrStep(id)) return TutorialOutcome.same(state);
    final progress = state.tutorialProgress;
    if (progress.shown.contains(id)) return TutorialOutcome.same(state);
    final next = progress.copyWith(shown: [...progress.shown, id]);
    final tip =
        id == TutorialSteps.shopTip ||
        id == TutorialSteps.craftTip ||
        TutorialSteps.isLesson(id);
    final name = tip ? 'tutorial_tip_shown' : 'tutorial_step_shown';
    return TutorialOutcome(state.copyWith(tutorialProgress: next), [
      TutorialEvent(
        name,
        TutorialAnalyticsParams.base(
          stepId: tip ? progress.stepId : id,
          cohort: progress.cohort,
          tipId: tip ? id : null,
        ),
      ),
    ]);
  }

  /// OK on a chain card or the farm card. Hides the card; the step stays live.
  static TutorialOutcome acknowledgeCard(
    GameState state,
    String id, {
    MenuRouter? router,
  }) {
    if (id == TutorialSteps.shopTip ||
        id == TutorialSteps.craftTip ||
        TutorialSteps.isLesson(id)) {
      return dismissTip(state, id, router: router);
    }
    if (id != TutorialSteps.farmOrPush && !TutorialSteps.chain.contains(id)) {
      return TutorialOutcome.same(state);
    }
    final progress = state.tutorialProgress;
    final scene = TutorialScreen.sceneKey(state, router: router);
    if (TutorialScreen.modalHiddenOnScene(progress, id, scene)) {
      return TutorialOutcome.same(state);
    }
    final hidden = TutorialScreen.markModalHidden(progress, id, scene);
    return TutorialOutcome(
      state.copyWith(
        tutorialProgress: TutorialPromptQueue.recordModalDismiss(
          hidden,
          id,
          state,
        ),
      ),
      const <TutorialEvent>[],
    );
  }

  static TutorialOutcome skipViaSettings(GameState state) {
    return skip(state, viaSettings: true);
  }

  /// First undone step again. Wallet does not repeat tutorial payouts.
  static TutorialOutcome restartTutorial(GameState state) {
    final progress = state.tutorialProgress;
    if (!progress.started) return TutorialOutcome.same(state);
    final reopened = _reopenLegacySkip(state, progress).copyWith(
      started: true,
      fastForwarded: false,
      skippedViaSettings: false,
      lessonBurstCount: 0,
      lessonGapAnchorMs: 0,
      lessonGapAnchorFloor: state.highestFloorCleared,
    );
    if (reopened == progress) return TutorialOutcome.same(state);
    return TutorialOutcome(
      state.copyWith(tutorialProgress: reopened),
      [
        TutorialEvent(
          'tutorial_restart',
          TutorialAnalyticsParams.base(
            stepId: reopened.stepId,
            cohort: reopened.cohort,
          ),
        ),
      ],
    );
  }

  /// After a floor clear, contextual lesson bursts may start again.
  static TutorialOutcome noteFloorClear(GameState state) {
    // First-session modal pacing: a trash-floor clear is not a calm moment.
    // Only town return / leave-cave opens the next tip window.
    if (TutorialPromptQueue.firstSession(state)) {
      return TutorialOutcome.same(state);
    }
    return notePromptCalm(state);
  }

  /// Floor clear, town visit, or similar: release the next queued modal.
  static TutorialOutcome notePromptCalm(GameState state) {
    final progress = state.tutorialProgress;
    final next = TutorialPromptQueue.resetModalBurst(progress, state);
    if (identical(next, progress)) {
      return TutorialOutcome.same(state);
    }
    return TutorialOutcome(
      state.copyWith(tutorialProgress: next),
      const <TutorialEvent>[],
    );
  }

  static TutorialOutcome dismissTip(
    GameState state,
    String tipId, {
    MenuRouter? router,
  }) {
    final lesson = TutorialSteps.isLesson(tipId);
    if (tipId != TutorialSteps.shopTip &&
        tipId != TutorialSteps.craftTip &&
        !lesson) {
      return TutorialOutcome.same(state);
    }
    final progress = state.tutorialProgress;
    final seen = tipId == TutorialSteps.shopTip
        ? progress.shopTipSeen
        : tipId == TutorialSteps.craftTip
        ? progress.craftTipSeen
        : false;
    if (seen || progress.settledStep(tipId)) {
      return TutorialOutcome.same(state);
    }
    final events = <TutorialEvent>[];
    final amount = lesson || progress.status == TutorialStatus.skipped
        ? 0
        : TutorialRewards.table(tipId);
    final granted = _grantSide(
      state,
      progress,
      tipId,
      amount: amount,
      auto: false,
      events: events,
    );
    var next = tipId == TutorialSteps.shopTip
        ? granted.$2.copyWith(shopTipSeen: true)
        : tipId == TutorialSteps.craftTip
        ? granted.$2.copyWith(craftTipSeen: true)
        : granted.$2;
    final scene = TutorialScreen.sceneKey(state, router: router);
    next = TutorialScreen.markModalHidden(next, tipId, scene);
    next = TutorialPromptQueue.recordModalDismiss(next, tipId, state);
    if (lesson) {
      if (tipId == TutorialSteps.ascendGainAll) {
        final merge = <String>{
          ...next.settled,
          TutorialSteps.ascendReset,
          TutorialSteps.ascendStay,
        }.toList();
        next = next.copyWith(settled: merge);
      }
    }
    return TutorialOutcome(
      granted.$1.copyWith(tutorialProgress: next),
      events,
      walletGold: granted.$3,
    );
  }

  static bool isStuck(GameState state) => state.wipeStreakCount >= 2;

  /// A lesson the save has already passed is settled at 0 gold.
  /// No earn event: the card was never the thing that paid.
  static GameState _settlePassedLessons(GameState state) {
    var progress = state.tutorialProgress;
    var changed = false;
    for (final id in TutorialSteps.lessons) {
      if (progress.settledStep(id)) continue;
      if (!TutorialLessons.passed(id, state) &&
          !TutorialLessons.replaced(id, progress)) {
        continue;
      }
      final paid = Map<String, int>.from(progress.paid)..[id] = 0;
      progress = progress.copyWith(
        settled: [...progress.settled, id],
        paid: paid,
      );
      changed = true;
    }
    if (!changed) return state;
    return state.copyWith(tutorialProgress: progress);
  }

  static bool historical(String stepId, GameState state) {
    final progress = state.tutorialProgress;
    return switch (stepId) {
      TutorialSteps.enterCave => _entered(state),
      TutorialSteps.watchFight =>
        progress.watchFightMs >= watchFightMs || _foughtBefore(state),
      TutorialSteps.reachBoss => _reachedBoss(state),
      TutorialSteps.beatBoss => _beatBoss(state),
      TutorialSteps.trainPower => GameLogic.hasForgePurchases(state),
      TutorialSteps.wearGear => _wearsDrop(state),
      TutorialSteps.farmOrPush =>
        progress.farmOrPushDone ||
            state.seenTips.contains('farm_push_mode_ack'),
      TutorialSteps.godHand =>
        state.metaDepth.godHandSmashCount > 0 || state.godHandLevel > 0,
      _ => false,
    };
  }

  /// Live chain. Watch-the-fight waits out the timer even after a fast clear.
  static bool live(String stepId, GameState state) {
    if (stepId == TutorialSteps.watchFight) {
      return state.tutorialProgress.watchFightMs >= watchFightMs;
    }
    return historical(stepId, state);
  }

  /// A played save was marked finished with no card and no gold. That is
  /// not a player SKIP or a walked tutorial.
  static TutorialProgress _reopenLegacySkip(
    GameState state,
    TutorialProgress progress,
  ) {
    final settled = <String>[];
    for (final id in progress.settled) {
      if (TutorialSteps.chain.contains(id) && !historical(id, state)) {
        continue;
      }
      if (TutorialSteps.isLesson(id) &&
          !TutorialLessons.passed(id, state) &&
          !TutorialLessons.replaced(id, progress)) {
        continue;
      }
      settled.add(id);
    }
    String stepId = progress.stepId;
    for (final step in TutorialSteps.chain) {
      if (settled.contains(step)) continue;
      if (!historical(step, state)) {
        stepId = step;
        break;
      }
    }
    return progress.copyWith(
      status: TutorialStatus.active,
      fastForwarded: false,
      skippedViaSettings: false,
      settled: settled,
      stepId: stepId,
      cardDismissed: progress.cardDismissed,
      shopTipSeen: progress.shopTipSeen && progress.shown.contains(TutorialSteps.shopTip),
      craftTipSeen: progress.craftTipSeen && progress.shown.contains(TutorialSteps.craftTip),
    );
  }

  /// Boss-clear celebrate waits while the walk-home tutorial is still due.
  /// Achievement toasts defer while a tutorial modal is up or the burst cap
  /// is closed during the first-session chain.
  static bool shouldDeferAchievementToast(
    GameState state, {
    MenuRouter? router,
  }) {
    if (!RemoteTune.tutorialEnabled) return false;
    if (!TutorialPromptQueue.firstSession(state)) return false;
    if (TutorialPresenter.card(state, router: router) != null) return true;
    if (TutorialPresenter.ringHint(state, router: router) != null) return true;
    if (TutorialPresenter.recovery(state, router: router) != null) return true;
    return !TutorialPromptQueue.modalGapOpen(
      state.tutorialProgress,
      state,
    );
  }

  static bool shouldDeferBossCelebrate(GameState state) {
    if (!RemoteTune.tutorialEnabled) return false;
    final progress = state.tutorialProgress;
    if (progress.status != TutorialStatus.active || !progress.started) {
      return false;
    }
    if (state.bossVictories < 1) return false;
    if (GameLogic.hasForgePurchases(state)) return false;
    if (progress.settledStep(TutorialSteps.trainPower)) return false;
    return true;
  }

  static bool lessonGapOpen(TutorialProgress progress, GameState state) =>
      TutorialPromptQueue.modalGapOpen(progress, state);

  static bool _unseenAutoFinish(TutorialProgress progress) {
    if (progress.status != TutorialStatus.completed) return false;
    if (progress.cohort != TutorialProgress.cohortExisting) return false;
    if (!progress.fastForwarded) return false;
    if (progress.shown.isNotEmpty) return false;
    for (final amount in progress.paid.values) {
      if (amount > 0) return false;
    }
    return true;
  }

  /// Every step this save already satisfies, not only the prefix.
  ///
  /// A veteran who never bought TRAIN still has WEAR and the fist settled
  /// at 0, so the first TRAIN buy pays 10 and not the later steps as well.
  /// SHOP and CRAFT that are already open are the same: done, unpaid.
  /// A brand-new porch has nothing satisfied, so the chain still pays as
  /// the player does each step.
  static (GameState, TutorialProgress, int) _fastForward(
    GameState state,
    TutorialProgress progress,
    List<TutorialEvent> events,
  ) {
    var next = progress;
    var goldState = state;
    for (final step in TutorialSteps.chain) {
      if (step == TutorialSteps.godHand) continue;
      if (next.settledStep(step)) continue;
      if (!historical(step, goldState.copyWith(tutorialProgress: next))) {
        continue;
      }
      final granted = _grantSide(
        goldState,
        next,
        step,
        amount: 0,
        auto: true,
        events: events,
      );
      goldState = granted.$1;
      next = granted.$2;
    }
    if (GameLogic.showDailyChase(goldState)) {
      for (final tip in [TutorialSteps.shopTip, TutorialSteps.craftTip]) {
        final seen = tip == TutorialSteps.shopTip
            ? next.shopTipSeen
            : next.craftTipSeen;
        if (seen || next.settledStep(tip)) continue;
        final granted = _grantSide(
          goldState,
          next,
          tip,
          amount: 0,
          auto: true,
          events: events,
        );
        goldState = granted.$1;
        next = tip == TutorialSteps.shopTip
            ? granted.$2.copyWith(shopTipSeen: true)
            : granted.$2.copyWith(craftTipSeen: true);
      }
    }
    String? unmet;
    for (final step in TutorialSteps.chain) {
      if (step == TutorialSteps.godHand) continue;
      if (!next.settledStep(step)) {
        unmet = step;
        break;
      }
    }
    final fistLeft = !next.settledStep(TutorialSteps.godHand);
    final fistDone = historical(
      TutorialSteps.godHand,
      goldState.copyWith(tutorialProgress: next),
    );
    if (unmet == null && fistLeft && !fistDone) {
      unmet = TutorialSteps.godHand;
    }
    if (unmet == null) {
      // The save already did every chain step, including the boss. Do not
      // send them back to Tap ENTER, and do not finish the tutorial before
      // a card has been shown. God Hand stays up. It pays 0. A new smash
      // or SKIP clears it. holdSmash is the count already on the save.
      final settled = <String>[
        for (final id in next.settled)
          if (id != TutorialSteps.godHand) id,
      ];
      final paid = Map<String, int>.from(next.paid)
        ..remove(TutorialSteps.godHand);
      next = next.copyWith(
        status: TutorialStatus.active,
        stepId: TutorialSteps.godHand,
        fastForwarded: true,
        settled: settled,
        paid: paid,
        holdSmash: goldState.metaDepth.godHandSmashCount,
      );
    } else {
      if (!next.settledStep(TutorialSteps.godHand) &&
          historical(
            TutorialSteps.godHand,
            goldState.copyWith(tutorialProgress: next),
          )) {
        final granted = _grantSide(
          goldState,
          next,
          TutorialSteps.godHand,
          amount: 0,
          auto: true,
          events: events,
        );
        goldState = granted.$1;
        next = granted.$2;
      }
      next = next.copyWith(stepId: unmet, fastForwarded: true, holdSmash: -1);
    }
    return (goldState, next, 0);
  }

  static (GameState, TutorialProgress, int) _completeLive(
    GameState state,
    TutorialProgress progress,
    List<TutorialEvent> events,
  ) {
    var next = progress;
    var goldState = state;
    var wallet = 0;
    var guard = 0;
    while (next.status == TutorialStatus.active &&
        guard < TutorialSteps.chain.length) {
      guard++;
      final step = next.stepId;
      if (!TutorialSteps.chain.contains(step)) break;
      if (next.settledStep(step)) {
        final advanced = _advance(next, step);
        next = advanced;
        continue;
      }
      // God Hand was already used before this tutorial. Leave the card up
      // until a new smash. The old count must not clear it or pay gold.
      if (step == TutorialSteps.godHand &&
          next.holdSmash >= 0 &&
          goldState.metaDepth.godHandSmashCount <= next.holdSmash) {
        break;
      }
      if (!live(step, goldState.copyWith(tutorialProgress: next))) break;
      final heldFist = step == TutorialSteps.godHand && next.holdSmash >= 0;
      final amount = next.settledStep(step) || heldFist
          ? 0
          : TutorialRewards.table(step);
      final granted = _grant(
        goldState,
        next,
        step,
        amount: amount,
        auto: step == TutorialSteps.watchFight,
        events: events,
      );
      goldState = granted.$1;
      next = granted.$2;
      wallet += granted.$3;
    }
    return (goldState, next, wallet);
  }

  /// One step: wallet gold and the settled flag on the same state.
  /// Already-settled steps and a non-positive amount add nothing.
  static (GameState, TutorialProgress, int) _grant(
    GameState state,
    TutorialProgress progress,
    String step, {
    required int amount,
    required bool auto,
    required List<TutorialEvent> events,
  }) {
    final already = progress.settledStep(step);
    final grant = already ? 0 : (amount < 0 ? 0 : amount);
    final paid = Map<String, int>.from(progress.paid);
    if (!already) paid[step] = grant;
    final settled = <String>[
      for (final id in progress.settled) id,
      if (!already) step,
    ];
    final hidden = Map<String, String>.from(progress.cardHiddenOnScene)
      ..remove(step);
    final dismissedScene = Map<String, String>.from(progress.cardDismissedScene)
      ..remove(step);
    var next = progress.copyWith(
      settled: settled,
      paid: paid,
      cardDismissed: progress.cardDismissed.where((id) => id != step).toList(),
      cardHiddenOnScene: hidden,
      cardDismissedScene: dismissedScene,
    );
    final following = TutorialSteps.nextInChain(step);
    if (following == null) {
      next = next.copyWith(status: TutorialStatus.completed);
    } else {
      next = next.copyWith(stepId: following);
    }
    var goldState = state;
    if (grant > 0) {
      goldState = creditWallet(state, grant);
    }
    events.add(
      TutorialEvent(
        'tutorial_step_complete',
        TutorialAnalyticsParams.base(
          stepId: step,
          cohort: progress.cohort,
          rewardAmount: grant,
          auto: auto,
        ),
      ),
    );
    _noteEarn(events, step, grant);
    return (goldState, next, grant);
  }

  /// Already learned FARM/PUSH before this card (an old save). Pay 0.
  static (GameState, TutorialProgress) _waiveFarmIfAlreadyLearned(
    GameState state,
    TutorialProgress progress,
    List<TutorialEvent> events,
  ) {
    if (progress.settledStep(TutorialSteps.farmOrPush) ||
        progress.farmOrPushDone) {
      return (state, progress);
    }
    if (!state.seenTips.contains('farm_push_mode_ack')) {
      return (state, progress);
    }
    final granted = _grantSide(
      state,
      progress,
      TutorialSteps.farmOrPush,
      amount: 0,
      auto: true,
      events: events,
    );
    return (granted.$1, granted.$2.copyWith(farmOrPushDone: true));
  }

  /// Side step: settle and credit without moving the chain.
  static (GameState, TutorialProgress, int) _grantSide(
    GameState state,
    TutorialProgress progress,
    String step, {
    required int amount,
    required bool auto,
    required List<TutorialEvent> events,
  }) {
    if (progress.settledStep(step)) return (state, progress, 0);
    final grant = amount < 0 ? 0 : amount;
    final paid = Map<String, int>.from(progress.paid)..[step] = grant;
    final hidden = Map<String, String>.from(progress.cardHiddenOnScene)
      ..remove(step);
    final dismissedScene = Map<String, String>.from(progress.cardDismissedScene)
      ..remove(step);
    final next = progress.copyWith(
      settled: [...progress.settled, step],
      paid: paid,
      cardDismissed: progress.cardDismissed.where((id) => id != step).toList(),
      cardHiddenOnScene: hidden,
      cardDismissedScene: dismissedScene,
    );
    final goldState = grant > 0 ? creditWallet(state, grant) : state;
    events.add(
      TutorialEvent(
        'tutorial_step_complete',
        TutorialAnalyticsParams.base(
          stepId: step,
          cohort: progress.cohort,
          rewardAmount: grant,
          auto: auto,
        ),
      ),
    );
    _noteEarn(events, step, grant);
    return (goldState, next, grant);
  }

  /// One unsampled earn per paid occasion. Zero grants emit nothing.
  static void _noteEarn(List<TutorialEvent> events, String step, int grant) {
    if (grant <= 0) return;
    events.add(
      TutorialEvent('earn_virtual_currency', <String, Object>{
        'virtual_currency_name': 'gold',
        'value': grant,
        'source': 'tutorial',
        'step_id': step,
      }),
    );
  }

  static TutorialProgress _advance(TutorialProgress progress, String step) {
    final following = TutorialSteps.nextInChain(step);
    if (following == null) {
      return progress.copyWith(status: TutorialStatus.completed);
    }
    return progress.copyWith(stepId: following);
  }

  static String _startStep(TutorialProgress progress) {
    if (progress.status == TutorialStatus.completed) {
      return TutorialSteps.godHand;
    }
    if (TutorialSteps.isKnown(progress.stepId)) return progress.stepId;
    return TutorialSteps.enterCave;
  }

  static bool _entered(GameState state) =>
      state.inDungeon || _foughtBefore(state);

  /// A save that already fought skips Tap ENTER and Watch the fight.
  /// Floor progress, a boss kill, or a hero above level 1 (combat XP)
  /// all count. A brand-new party is still level 1 with no clears.
  static bool _foughtBefore(GameState state) {
    if (state.highestFloorCleared >= 1) return true;
    if (state.metaDepth.lifetimeFloorClears >= 1) return true;
    if (state.metaDepth.lifetimeBossKills > 0) return true;
    if (state.bossVictories > 0 || state.ascensionLevel > 0) return true;
    for (final hero in state.heroRoster) {
      if (hero.level > 1 || hero.xp > 0) return true;
    }
    return false;
  }

  static bool _reachedBoss(GameState state) =>
      state.bossVictories > 0 ||
      state.ascensionLevel > 0 ||
      state.highestFloorCleared >= GameLogic.firstBossFloor ||
      (state.inDungeon &&
          state.currentRoom.floorNumber >= GameLogic.firstBossFloor);

  static bool _beatBoss(GameState state) =>
      state.bossVictories > 0 || state.ascensionLevel > 0;

  static bool _wearsDrop(GameState state) {
    for (final hero in state.heroRoster) {
      for (final item in hero.equipped.values) {
        if (!item.id.startsWith('start_')) return true;
      }
    }
    return false;
  }

  static bool _sameProgress(TutorialProgress a, TutorialProgress b) => a == b;
}

/// What the overlay should say. Farm and the shop/craft tips are not links
/// in the 8-step chain.
/// Non-modal next action. Not a save field.
class TutorialRecovery {
  const TutorialRecovery({
    required this.stepId,
    required this.text,
    required this.anchor,
  });

  final String stepId;
  final String text;

  /// [TutorialAnchor] name. The overlay maps it.
  final String anchor;
}

class TutorialCard {
  const TutorialCard({
    required this.id,
    required this.text,
    required this.counter,
    required this.skipsTutorial,
  });

  final String id;
  final String text;
  final String counter;

  /// Step SKIP ends the tutorial and forfeits unpaid steps.
  /// A tip SKIP only dismisses that tip.
  final bool skipsTutorial;

  bool get isTip =>
      id == TutorialSteps.shopTip ||
      id == TutorialSteps.craftTip ||
      TutorialSteps.isLesson(id);
}

abstract final class TutorialPresenter {
  /// TRAIN step while the party is in the cave: the button is under the
  /// fight, so the card points there instead of at the town MARKET.
  static const trainInCave =
      'TRAIN makes the whole party stronger. Tap TRAIN under the fight and buy one.';

  static const copy = <String, String>{
    TutorialSteps.enterCave:
        'ENTER starts the cave run. Tap ENTER DUNGEON.',
    TutorialSteps.watchFight:
        'Your party fights on its own. Watch the cave.',
    TutorialSteps.reachBoss:
        'PUSH climbs to new floors for loot. Stay on PUSH until floor 2.',
    TutorialSteps.beatBoss:
        'Boss floors pay better loot. Clear this boss.',
    TutorialSteps.trainPower:
        'TRAIN makes the whole party stronger. Tap STORE and buy a TRAIN power.',
    TutorialSteps.wearGear:
        'Better gear raises stats. Tap HEROES and equip it.',
    TutorialSteps.farmOrPush:
        'PUSH climbs for loot. FARM repeats this floor for gold.',
    TutorialSteps.godHand:
        'God Hand steers in a pinch. Long-press the fight or tap the fist.',
    TutorialSteps.shopTip:
        'SHOP: skip ads and grab time packs for longer sessions.',
    TutorialSteps.craftTip:
        'FORGE in MENU makes Apex gear — open it when ready.',
  };

  /// Ring-only hint after OK, only while the target is on this screen.
  static TutorialCard? ringHint(
    GameState state, {
    MenuRouter? router,
    bool Function(String stepId)? hasAnchor,
  }) {
    final progress = state.tutorialProgress;
    if (progress.status != TutorialStatus.active) return null;
    if (progress.status == TutorialStatus.skipped) return null;
    final scene = TutorialScreen.sceneKey(state, router: router);
    if (_offerFarm(state) &&
        TutorialScreen.modalHiddenOnScene(
          progress,
          TutorialSteps.farmOrPush,
          scene,
        )) {
      if (!_stepShowsRing(
        TutorialSteps.farmOrPush,
        state,
        router: router,
        hasAnchor: hasAnchor,
      )) {
        return null;
      }
      return _card(state, TutorialSteps.farmOrPush, skipsTutorial: false);
    }
    final step = chainStep(state);
    if (!TutorialSteps.chain.contains(step) || progress.settledStep(step)) {
      return null;
    }
    if (!TutorialScreen.modalHiddenOnScene(progress, step, scene)) {
      return null;
    }
    if (!_stepShowsRing(step, state, router: router, hasAnchor: hasAnchor)) {
      return null;
    }
    return _card(state, step, skipsTutorial: false);
  }

  static TutorialCard? dismissedHint(GameState state, {MenuRouter? router}) =>
      ringHint(state, router: router);

  static TutorialCard? card(
    GameState state, {
    MenuRouter? router,
    bool Function(String stepId)? hasAnchor,
  }) {
    if (!RemoteTune.tutorialEnabled) return null;
    final progress = state.tutorialProgress;
    if (progress.status == TutorialStatus.active && _offerFarm(state)) {
      return _present(
        state,
        TutorialSteps.farmOrPush,
        router: router,
        hasAnchor: hasAnchor,
        skipsTutorial: false,
      );
    }
    final step = chainStep(state);
    final chainActive =
        progress.status == TutorialStatus.active &&
        TutorialSteps.chain.contains(step) &&
        !progress.settledStep(step);
    if (chainActive && step == TutorialSteps.trainPower) {
      final scene = TutorialScreen.sceneKey(state, router: router);
      if (!TutorialScreen.modalHiddenOnScene(progress, step, scene)) {
        final trainCard = _present(
          state,
          step,
          router: router,
          hasAnchor: hasAnchor,
          skipsTutorial: false,
        );
        if (trainCard != null) return trainCard;
      }
    }
    final lesson = _dueLesson(state, router);
    if (lesson != null) {
      final lessonCard = _presentLesson(
        state,
        lesson,
        router: router,
        hasAnchor: hasAnchor,
      );
      if (lessonCard != null) return lessonCard;
    }
    if (chainActive) {
      final chainCard = _present(
        state,
        step,
        router: router,
        hasAnchor: hasAnchor,
        skipsTutorial: false,
      );
      if (chainCard != null) return chainCard;
    }
    if (progress.status == TutorialStatus.skipped) return null;
    if (!progress.shopTipSeen && MenuTabs.showShop(state)) {
      return _present(
        state,
        TutorialSteps.shopTip,
        router: router,
        hasAnchor: hasAnchor,
        skipsTutorial: false,
      );
    }
    if (!progress.craftTipSeen &&
        MenuTabs.showCraft(state) &&
        !TutorialPromptQueue.suppressCraftMenuTip(state)) {
      return _present(
        state,
        TutorialSteps.craftTip,
        router: router,
        hasAnchor: hasAnchor,
        skipsTutorial: false,
      );
    }
    return null;
  }

  /// ENTER nudge when a cave-only step is still live in town.
  static TutorialCard? enterNudge(
    GameState state, {
    MenuRouter? router,
    bool Function(String stepId)? hasAnchor,
  }) {
    if (state.inDungeon) return null;
    if (router != null && (router.isOpen || router.homeGoldSheetOpen)) {
      return null;
    }
    final progress = state.tutorialProgress;
    if (progress.status != TutorialStatus.active) return null;
    final step = chainStep(state);
    if (progress.settledStep(step)) return null;
    final text = TutorialScreen.enterCaveNudge(step, state);
    if (text == null) return null;
    final scene = TutorialScreen.sceneKey(state, router: router);
    if (TutorialScreen.modalHiddenOnScene(progress, step, scene)) {
      return null;
    }
    if (_present(
          state,
          step,
          router: router,
          hasAnchor: hasAnchor,
          skipsTutorial: false,
        ) !=
        null) {
      return null;
    }
    return TutorialCard(
      id: step,
      text: text,
      counter: '',
      skipsTutorial: false,
    );
  }

  /// One next action when no modal, ring, or ENTER nudge is on screen.
  /// A sheet, the wrong tab, or a dismissed card still leaves this.
  static TutorialRecovery? recovery(
    GameState state, {
    MenuRouter? router,
    bool Function(String stepId)? hasAnchor,
  }) {
    if (!RemoteTune.tutorialEnabled) return null;
    if (!TutorialPromptQueue.firstSession(state)) return null;
    final progress = state.tutorialProgress;
    if (progress.status != TutorialStatus.active) return null;
    final step = chainStep(state);
    if (!TutorialSteps.chain.contains(step) || progress.settledStep(step)) {
      return null;
    }
    if (card(state, router: router, hasAnchor: hasAnchor) != null) return null;
    if (ringHint(state, router: router, hasAnchor: hasAnchor) != null) {
      return null;
    }
    if (enterNudge(state, router: router, hasAnchor: hasAnchor) != null) {
      return null;
    }
    return _recoveryFor(step, state, router);
  }

  static TutorialRecovery _recoveryFor(
    String step,
    GameState state,
    MenuRouter? router,
  ) {
    final sheet = _sheetOpen(router);
    final gold = _goldSurface(router);
    final onTrain = router != null && _onTrainTab(router);
    if (step == TutorialSteps.trainPower) {
      if (gold && !onTrain) {
        return const TutorialRecovery(
          stepId: TutorialSteps.trainPower,
          text: 'TRAIN spends gold on power. Tap TRAIN and buy one.',
          anchor: 'train',
        );
      }
      if (gold && onTrain) {
        return const TutorialRecovery(
          stepId: TutorialSteps.trainPower,
          text: 'Buy a TRAIN power with gold.',
          anchor: 'train',
        );
      }
      if (state.inDungeon) {
        if (sheet) {
          return const TutorialRecovery(
            stepId: TutorialSteps.trainPower,
            text: 'Close this sheet. Then open TRAIN.',
            anchor: 'sheetClose',
          );
        }
        // TRAIN is under the fight. Do not send the party home for it.
        return const TutorialRecovery(
          stepId: TutorialSteps.trainPower,
          text: TutorialPresenter.trainInCave,
          anchor: 'train',
        );
      }
      if (sheet) {
        return const TutorialRecovery(
          stepId: TutorialSteps.trainPower,
          text: 'Close this sheet. Then open TRAIN.',
          anchor: 'sheetClose',
        );
      }
      return const TutorialRecovery(
        stepId: TutorialSteps.trainPower,
        text: 'Open TRAIN under the fight and buy a power.',
        anchor: 'market',
      );
    }
    if (step == TutorialSteps.wearGear) {
      if (router != null &&
          router.isOpen &&
          router.route == MenuRoute.gear) {
        return const TutorialRecovery(
          stepId: TutorialSteps.wearGear,
          text: 'Wear a stronger piece.',
          anchor: 'heroes',
        );
      }
      if (sheet) {
        return const TutorialRecovery(
          stepId: TutorialSteps.wearGear,
          text: 'Close this. Then tap HEROES.',
          anchor: 'sheetClose',
        );
      }
      return const TutorialRecovery(
        stepId: TutorialSteps.wearGear,
        text: 'Tap HEROES and wear better gear.',
        anchor: 'heroes',
      );
    }
    if (step == TutorialSteps.godHand ||
        step == TutorialSteps.watchFight ||
        step == TutorialSteps.reachBoss ||
        step == TutorialSteps.beatBoss) {
      if (state.inDungeon) {
        if (sheet) {
          return TutorialRecovery(
            stepId: step,
            text: 'Close this. Then stay with the fight.',
            anchor: 'sheetClose',
          );
        }
        final anchor = step == TutorialSteps.godHand ? 'godHand' : 'fight';
        return TutorialRecovery(
          stepId: step,
          text: copy[step] ?? 'Stay with the fight.',
          anchor: anchor,
        );
      }
      if (sheet) {
        return TutorialRecovery(
          stepId: step,
          text: 'Close this. Then tap ENTER DUNGEON.',
          anchor: 'sheetClose',
        );
      }
      return TutorialRecovery(
        stepId: step,
        text: 'Tap ENTER DUNGEON.',
        anchor: 'enter',
      );
    }
    if (sheet) {
      return TutorialRecovery(
        stepId: step,
        text: 'Close this. Then tap ENTER DUNGEON.',
        anchor: 'sheetClose',
      );
    }
    return TutorialRecovery(
      stepId: step,
      text: copy[step] ?? 'Tap ENTER DUNGEON.',
      anchor: 'enter',
    );
  }

  /// A real menu route or the cave TRAIN/MARKET sheet — not the town VAULT
  /// lesson latch ([MenuRouter.vaultLesson]), which can stay true in a fight.
  static bool _sheetOpen(MenuRouter? router) {
    if (router == null) return false;
    return router.isOpen || router.homeGoldSheetOpen;
  }

  static bool _goldSurface(MenuRouter? router) {
    if (router == null) return false;
    if (router.homeGoldSheetOpen) return true;
    return router.isOpen && router.route == MenuRoute.gold;
  }

  static bool _onTrainTab(MenuRouter router) {
    if (router.homeGoldSheetOpen) return router.homeGoldTab == 0;
    return router.isOpen &&
        router.route == MenuRoute.gold &&
        router.goldPanel == GoldPanel.tracks;
  }

  static bool _stepShowsRing(
    String id,
    GameState state, {
    MenuRouter? router,
    bool Function(String stepId)? hasAnchor,
  }) {
    final anchorOk = hasAnchor?.call(id) ?? true;
    return TutorialScreen.targetPresent(
      id,
      state,
      router: router,
      anchorRegistered: anchorOk,
    );
  }

  static TutorialCard? _present(
    GameState state,
    String id, {
    MenuRouter? router,
    bool Function(String stepId)? hasAnchor,
    required bool skipsTutorial,
  }) {
    final progress = state.tutorialProgress;
    if (TutorialPromptQueue.repeatsBackToBack(id, progress)) return null;
    if (!TutorialPromptQueue.modalGapOpen(progress, state)) return null;
    if (!TutorialScreen.modalChromeClear(
      state,
      router: router,
      stepId: id,
    )) {
      return null;
    }
    final scene = TutorialScreen.sceneKey(state, router: router);
    if (TutorialScreen.modalHiddenOnScene(progress, id, scene)) return null;
    final anchorOk = hasAnchor?.call(id) ?? true;
    if (!TutorialScreen.targetPresent(
      id,
      state,
      router: router,
      anchorRegistered: anchorOk,
    )) {
      return null;
    }
    return _card(state, id, skipsTutorial: skipsTutorial);
  }

  static TutorialCard? _presentLesson(
    GameState state,
    String lesson, {
    MenuRouter? router,
    bool Function(String stepId)? hasAnchor,
  }) {
    final progress = state.tutorialProgress;
    if (TutorialPromptQueue.repeatsBackToBack(lesson, progress)) return null;
    if (!TutorialPromptQueue.modalGapOpen(progress, state)) return null;
    if (!TutorialScreen.modalChromeClear(
      state,
      router: router,
      stepId: lesson,
    )) {
      return null;
    }
    final scene = TutorialScreen.sceneKey(state, router: router);
    if (TutorialScreen.modalHiddenOnScene(progress, lesson, scene)) return null;
    final anchorOk = hasAnchor?.call(lesson) ?? true;
    if (!TutorialScreen.targetPresent(
      lesson,
      state,
      router: router,
      anchorRegistered: anchorOk,
    )) {
      return null;
    }
    return TutorialCard(
      id: lesson,
      text: TutorialLessons.text(lesson, state),
      counter: 'TIP',
      skipsTutorial: false,
    );
  }

  /// Reach-boss and beat-boss share the screen with [FirstClimbCoach].
  /// The tutorial card is the one line while it is up.
  static bool hidesClimbCoach(GameState state) {
    final shown = card(state);
    if (shown == null) return false;
    return shown.id == TutorialSteps.reachBoss ||
        shown.id == TutorialSteps.beatBoss ||
        shown.id == TutorialSteps.enterCave ||
        shown.id == TutorialSteps.watchFight ||
        TutorialSteps.bossLessons.contains(shown.id);
  }

  /// The lesson that should be on screen, if any.
  static String? _dueLesson(GameState state, MenuRouter? router) {
    final progress = state.tutorialProgress;
    if (progress.status == TutorialStatus.skipped) return null;
    // A finished run's cave lessons wait with the SHOP tip while the
    // upgrade drawer is open. Town lessons (Ascend) stay on screen.
    if (progress.status == TutorialStatus.completed &&
        state.inDungeon &&
        router != null &&
        router.tutorialModalBlocked(state)) {
      return null;
    }
    for (final id in TutorialSteps.lessons) {
      if (progress.settledStep(id)) continue;
      if (TutorialLessons.passed(id, state)) continue;
      if (TutorialPromptQueue.deferLessonUntilChainSettled(id, state)) {
        continue;
      }
      if (TutorialPromptQueue.deferTownSquareLesson(state, progress)) {
        if (id == TutorialSteps.townReturn) continue;
      }
      if (TutorialPromptQueue.deferBossLessonsUntilTrainDetour(state, id)) {
        continue;
      }
      if (!TutorialLessons.trigger(id, state, router: router)) continue;
      if (!_lessonCoversChain(id, state)) continue;
      if (TutorialPromptQueue.repeatsBackToBack(id, progress)) continue;
      if (!TutorialScreen.modalChromeClear(
        state,
        router: router,
        stepId: id,
      )) {
        continue;
      }
      if (!TutorialScreen.targetPresent(
        id,
        state,
        router: router,
        anchorRegistered: true,
      )) {
        continue;
      }
      if (!TutorialMachine.lessonGapOpen(progress, state)) return null;
      return id;
    }
    return null;
  }

  /// Climb cards stay up until the boss floor. Town and Ascend wait
  /// until that climb card is done. On the walk home, only the square
  /// card may sit in front of Buy a TRAIN power. A building card can
  /// cover that step once its door is open.
  static bool _lessonCoversChain(String id, GameState state) {
    if (TutorialSteps.bossLessons.contains(id)) {
      if (TutorialPromptQueue.deferBossLessonsUntilTrainDetour(state, id)) {
        return false;
      }
      return true;
    }
    final progress = state.tutorialProgress;
    if (progress.status != TutorialStatus.active) return true;
    final step = chainStep(state);
    if (progress.settledStep(step)) return true;
    if (id == TutorialSteps.trainAbout) return step == TutorialSteps.trainPower;
    if (id == TutorialSteps.heroesAbout) return step == TutorialSteps.wearGear;
    if (step == TutorialSteps.trainPower) {
      return id == TutorialSteps.townReturn || TutorialSteps.isTownBuilding(id);
    }
    return step != TutorialSteps.enterCave &&
        step != TutorialSteps.watchFight &&
        step != TutorialSteps.reachBoss &&
        step != TutorialSteps.beatBoss;
  }

  /// Before the first sync, show the first step this save has not already
  /// done. A stored step 1 on a fought save would otherwise cover the town.
  static String chainStep(GameState state) {
    final progress = state.tutorialProgress;
    if (progress.fastForwarded) return progress.stepId;
    for (final step in TutorialSteps.chain) {
      if (progress.settledStep(step)) continue;
      if (!TutorialMachine.historical(step, state)) return step;
    }
    return progress.stepId;
  }

  static bool _offerFarm(GameState state) {
    final progress = state.tutorialProgress;
    if (progress.farmOrPushDone ||
        progress.settledStep(TutorialSteps.farmOrPush) ||
        progress.status == TutorialStatus.skipped ||
        state.seenTips.contains('farm_push_mode_ack')) {
      return false;
    }
    return TutorialMachine.isStuck(state);
  }

  static TutorialCard _card(
    GameState state,
    String id, {
    required bool skipsTutorial,
  }) {
    return TutorialCard(
      id: id,
      text: id == TutorialSteps.trainPower && state.inDungeon
          ? trainInCave
          : copy[id] ?? '',
      counter: _counterLabel(state, id),
      skipsTutorial: skipsTutorial,
    );
  }

  static String _counterLabel(GameState state, String id) {
    if (id == TutorialSteps.shopTip || id == TutorialSteps.craftTip) {
      return 'TIP';
    }
    if (id == TutorialSteps.farmOrPush) return 'TIP';
    if (TutorialPromptQueue.firstSession(state)) {
      final fixed = TutorialPromptQueue.newGameChainCounter(id);
      if (fixed != null) return fixed;
      // The tour is 4 numbered steps. God Hand is an ordinary tip.
      if (id == TutorialSteps.godHand) return 'TIP';
    }
    final progress = state.tutorialProgress;
    final visible = <String>[];
    for (final step in TutorialSteps.chain) {
      final settledUnseen =
          progress.settledStep(step) && !progress.shown.contains(step);
      if (settledUnseen) continue;
      visible.add(step);
    }
    final at = visible.indexOf(id);
    if (at < 0) return 'TIP';
    return 'Step ${at + 1} of ${visible.length}';
  }
}

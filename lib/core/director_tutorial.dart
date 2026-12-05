part of 'game_director.dart';

/// Guided tutorial on the live director. Credit and progress land in one
/// state object, then one save write.
extension GameDirectorTutorial on GameDirector {
  void _noteTutorialFightDt(int dtMs) {
    if (dtMs <= 0 || _appPaused || filmCaptureActive) return;
    final progress = _state.tutorialProgress;
    if (!progress.isActive) return;
    if (progress.stepId == TutorialSteps.watchFight &&
        !progress.settledStep(TutorialSteps.watchFight)) {
      _tutorialFightPendingMs += dtMs;
    }
    if (progress.stepId == TutorialSteps.godHand &&
        !progress.settledStep(TutorialSteps.godHand)) {
      _tutorialGodHandPendingMs += dtMs;
      if (_tutorialGodHandPendingMs >= TutorialMachine.godHandFightMs) {
        _tutorialGodHandPendingMs = 0;
        _commitTutorial(
          TutorialMachine.noteGodHandEngaged(_state, auto: true),
        );
        _dismissGodHandCoachAfterSettle();
      }
    }
  }

  /// Writes the fight clock into the save. [force] keeps a partial second
  /// across backgrounding. A live tick waits until a full second, or until
  /// the watch step is done.
  void _drainTutorialClock({bool force = false}) {
    if (_tutorialFightPendingMs <= 0) return;
    final progress = _state.tutorialProgress;
    final nextMs = progress.watchFightMs + _tutorialFightPendingMs;
    final due =
        force ||
        _tutorialFightPendingMs >= 1000 ||
        nextMs >= TutorialMachine.watchFightMs;
    if (!due) return;
    _state = _state.copyWith(
      tutorialProgress: progress.copyWith(watchFightMs: nextMs),
    );
    _tutorialFightPendingMs = 0;
  }

  void _emitTutorial(TutorialOutcome outcome) {
    for (final event in outcome.events) {
      unawaited(AppAnalytics.logTutorial(event.name, event.params));
    }
  }

  /// Fast-forward or start. Does not write the file. Callers persist.
  void _activateTutorial() {
    if (_durableSaveBlocked) return;
    _drainTutorialClock(force: true);
    final outcome = TutorialMachine.sync(_state);
    if (!identical(outcome.state, _state)) {
      _state = outcome.state;
    }
    _emitTutorial(outcome);
  }

  /// Stamp the clock, then sync, so a save cannot land without the timer.
  void _foldTutorialForSave() {
    if (_tutorialPersistGuard || _durableSaveBlocked) return;
    _tutorialPersistGuard = true;
    _drainTutorialClock(force: true);
    final before = _state;
    final outcome = TutorialMachine.sync(_state);
    if (!identical(outcome.state, _state)) {
      _state = outcome.state;
    }
    _emitTutorial(outcome);
    _tutorialPersistGuard = false;
    if (!identical(_state, before)) _directorNotify();
  }

  void _commitTutorial(TutorialOutcome outcome) {
    _emitTutorial(outcome);
    if (identical(outcome.state, _state)) return;
    if (_isLoading) {
      _state = outcome.state;
      _directorNotify();
      return;
    }
    _applyUpgrade(outcome.state);
  }

  void noteTutorialImpression(String id) {
    _commitTutorial(TutorialMachine.noteImpression(_state, id));
  }

  void skipTutorial() {
    _commitTutorial(TutorialMachine.skip(_state));
  }

  void skipTutorialFromSettings() {
    _commitTutorial(TutorialMachine.skipViaSettings(_state));
  }

  void restartTutorialFromSettings() {
    _commitTutorial(TutorialMachine.restartTutorial(_state));
  }

  void acknowledgeTutorialCard(String id, {MenuRouter? router}) {
    _commitTutorial(TutorialMachine.acknowledgeCard(_state, id, router: router));
    flushDeferredBossCelebrate();
    flushDeferredAchievementUnlocks();
  }

  void dismissTutorialTip(String tipId, {MenuRouter? router}) {
    _commitTutorial(TutorialMachine.dismissTip(_state, tipId, router: router));
    flushDeferredBossCelebrate();
    flushDeferredAchievementUnlocks();
  }

  void deferBossCelebrate(String text) {
    if (text.isEmpty) return;
    _deferredBossCelebrate = text;
  }

  void flushDeferredBossCelebrate() {
    final text = _deferredBossCelebrate;
    if (text == null || text.isEmpty) return;
    if (TutorialMachine.shouldDeferBossCelebrate(_state)) return;
    _deferredBossCelebrate = null;
    presentClear(text);
  }

  void noteTutorialFloorClear() {
    _commitTutorial(TutorialMachine.noteFloorClear(_state));
  }

  void noteTutorialPromptCalm() {
    _commitTutorial(TutorialMachine.notePromptCalm(_state));
    flushDeferredAchievementUnlocks();
  }

  void _noteTutorialGodHandEngaged() {
    final progress = _state.tutorialProgress;
    if (!progress.isActive || progress.stepId != TutorialSteps.godHand) return;
    if (progress.settledStep(TutorialSteps.godHand)) return;
    final outcome = TutorialMachine.noteGodHandEngaged(_state);
    if (identical(outcome.state, _state)) return;
    _tutorialGodHandPendingMs = 0;
    _commitTutorial(outcome);
    _dismissGodHandCoachAfterSettle();
  }

  void _dismissGodHandCoachAfterSettle() {
    if (!_state.tutorialProgress.settledStep(TutorialSteps.godHand)) return;
    if (_state.seenTips.contains('godhand')) return;
    final next = GameLogic.dismissTip(_state, 'godhand');
    if (identical(next, _state)) return;
    _applyUpgrade(next);
  }

  @visibleForTesting
  void debugNoteTutorialFightMs(int ms) => _noteTutorialFightDt(ms);

  void deferAdConsentUntilCalm() {
    _pendingAdConsent = true;
  }

  bool _directorTutorialCalm() {
    if (awaitingWipeChoice) return false;
    if (!_state.inDungeon) return true;
    final world = spatial;
    if (world == null) return false;
    if (world.bossBannerTimer > 0) return false;
    if (_state.keystoneRunActive && _state.keystoneTimerMs > 0) return false;
    if (_state.inGreaterRift) return false;
    if (world.awaitingExit) return true;
    return !world.enemies.any((e) => e.isAlive);
  }

  void maybePresentDeferredAdConsent() {
    if (!_pendingAdConsent) return;
    if (_state.metaDepth.roi2.consentPrompted) {
      _pendingAdConsent = false;
      return;
    }
    if (!_directorTutorialCalm()) return;
    if (TutorialPresenter.card(_state) != null) return;
    if (!AdConsentTutorialGate.mayPresentConsent(_state)) return;
    _pendingAdConsent = false;
    _state = _state.copyWith(
      metaDepth: _state.metaDepth.copyWith(
        roi2: _state.metaDepth.roi2.copyWith(consentPrompted: true),
      ),
    );
    unawaited(AdRewarded.presentConsentIfNeeded());
    _directorNotify();
  }
}

part of 'game_director.dart';

/// Guided tutorial on the live director. Credit and progress land in one
/// state object, then one save write.
extension GameDirectorTutorial on GameDirector {
  void _noteTutorialFightDt(int dtMs) {
    if (dtMs <= 0 || _appPaused || filmCaptureActive) return;
    final progress = _state.tutorialProgress;
    if (!progress.isActive) return;
    if (progress.stepId != TutorialSteps.watchFight) return;
    if (progress.settledStep(TutorialSteps.watchFight)) return;
    _tutorialFightPendingMs += dtMs;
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

  void dismissTutorialTip(String tipId) {
    _commitTutorial(TutorialMachine.dismissTip(_state, tipId));
  }
}

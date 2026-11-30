part of 'game_director.dart';

/// Set from capture bootstrap when the capture entry point boots (see main_capture).
bool Function()? debugFilmPersistSuppress;

extension GameDirectorFilmCapture on GameDirector {
  bool get filmCaptureSuppressSave =>
      debugFilmPersistSuppress?.call() ?? false;

  double get filmTimeScale {
    if (!filmCaptureActive) return 1.0;
    final s = FilmModeSession.instance.timeScale;
    if (s <= 0) return 1.0;
    return s.clamp(0.25, 4.0);
  }

  /// Uses dev time scale when capture is off; capture uses [filmTimeScale].
  double get combatDebugScale {
    if (filmCaptureActive) return filmTimeScale;
    return debugTimeScale;
  }

  void filmStartBossScene({
    required String dungeonId,
    int? layoutSeed,
    bool? invulnerable,
    bool? winnable,
  }) {
    if (!filmCaptureActive) return;
    FilmPersistGate.suppress = true;
    if (invulnerable != null) {
      FilmModeSession.instance.invulnerableParty = invulnerable;
    }
    if (winnable != null) {
      FilmModeSession.instance.winnableParty = winnable;
    }
    final seed = layoutSeed ?? FilmModeSession.instance.sceneSeed ?? 42_001;
    final next = FilmScene.prepareCaptureScene(
      state: _state,
      dungeonId: dungeonId,
      layoutSeed: seed,
      winnable: FilmModeSession.instance.winnableParty,
    );
    _flushHubIdle();
    _state = next;
    _lastStashLen = _state.gearStash.length;
    _autosaveAccum = 0;
    _beginRunIncomeSession();
    _rebuildSpatial();
    if (enableSpatialLoop) {
      _startSpatialLoop();
    }
    _syncHubIdleTimer();
    filmNotifyUi();
  }

  @visibleForTesting
  void filmNotifyUi() => notifyListeners();

  void filmLeaveSuppress() {
    if (!filmCaptureActive) return;
    FilmPersistGate.suppress = false;
  }

  void filmArmDropBurst({required LootRarity rarity, required int count}) {
    if (!filmCaptureActive) return;
    FilmModeSession.instance.burstRarity = rarity;
    FilmModeSession.instance.burstCount = count.clamp(0, 24);
  }
}
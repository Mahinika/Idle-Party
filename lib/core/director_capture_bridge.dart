part of 'game_director.dart';

extension GameDirectorCaptureBridge on GameDirector {
  bool get filmCaptureSuppressSave =>
      filmCaptureActive && FilmRuntime.suppressPersist;

  double get captureTimeScale {
    if (!filmCaptureActive) return 1.0;
    final s = FilmRuntime.timeScale;
    if (s <= 0) return 1.0;
    return s.clamp(0.25, 4.0);
  }

  double get combatDebugScale =>
      filmCaptureActive ? captureTimeScale : debugTimeScale;

  void startCaptureBossScene({
    required String dungeonId,
    int? layoutSeed,
    bool? invulnerable,
    bool? winnable,
  }) {
    if (!filmCaptureActive) return;
    final build = FilmCaptureDelegate.buildBossScene;
    if (build == null) return;
    if (invulnerable != null) FilmRuntime.invulnerableParty = invulnerable;
    if (winnable != null) FilmRuntime.winnableParty = winnable;
    final next = build(
      state: _state,
      dungeonId: dungeonId,
      layoutSeed: layoutSeed,
      winnable: FilmRuntime.winnableParty,
    );
    if (next == null) return;
    FilmRuntime.suppressPersist = true;
    _applyCaptureScene(next);
  }

  void armCaptureDropBurst({required LootRarity rarity, required int count}) {
    if (!filmCaptureActive) return;
    FilmRuntime.burstRarity = rarity;
    FilmRuntime.burstCount = count.clamp(0, 24);
  }

  void _applyCaptureScene(GameState next) {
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
    refreshCaptureUi();
  }
}
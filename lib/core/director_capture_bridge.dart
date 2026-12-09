part of 'game_director.dart';

extension GameDirectorCaptureBridge on GameDirector {
  bool get filmCaptureSuppressSave =>
      filmCaptureActive && FilmRuntime.suppressPersist;

  double get captureTimeScale {
    if (!filmCaptureActive) return 1.0;
    if (FilmRuntime.rushToPayoff && _captureBossAboveRushLine()) {
      return FilmRuntime.rushScale;
    }
    final s = FilmRuntime.timeScale;
    if (s <= 0) return 1.0;
    return s.clamp(0.25, 4.0);
  }

  bool _captureBossAboveRushLine() {
    final world = _spatial;
    if (world == null) return false;
    for (final e in world.enemies) {
      if (e.role != EnemyRole.boss || e.hp <= 0 || e.maxHp <= 0) continue;
      return e.hp / e.maxHp > FilmRuntime.rushBossHpFrac;
    }
    return false;
  }

  double get combatDebugScale =>
      filmCaptureActive ? captureTimeScale : debugTimeScale;

  void startCaptureBossScene({
    required String dungeonId,
    int? layoutSeed,
    bool? invulnerable,
    bool? winnable,
    int? heroLevel,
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
      heroLevel: heroLevel,
    );
    if (next == null) return;
    FilmRuntime.suppressPersist = true;
    _applyCaptureScene(next);
  }

  /// What a recording script needs to cut on the payoff: is the boss still
  /// up, how many enemies are left. Polled over localhost `/status`.
  Map<String, Object?> captureStatus() {
    if (!filmCaptureActive) return const {};
    final world = _spatial;
    final enemies = world?.enemies ?? const [];
    var alive = 0;
    var bossAlive = false;
    var bossPresent = false;
    for (final e in enemies) {
      if (e.role == EnemyRole.boss) bossPresent = true;
      if (e.hp <= 0) continue;
      alive++;
      if (e.role == EnemyRole.boss) bossAlive = true;
    }
    return {
      'inDungeon': _state.inDungeon,
      'zone': _state.dungeonId,
      'preset': FilmRuntime.presetName,
      'speed': captureTimeScale,
      'hudHidden': FilmRuntime.hudHidden,
      'enemiesAlive': alive,
      'bossPresent': bossPresent,
      'bossAlive': bossAlive,
      'bossKills': FilmRuntime.bossKills,
      'partyLevel': GameLogic.partyMeanLevel(_state),
      'wipeCard': _awaitingWipeChoice,
      'uiPaused': _uiPaused,
    };
  }

  void armCaptureDropBurst({required LootRarity rarity, required int count}) {
    if (!filmCaptureActive) return;
    FilmRuntime.burstRarity = rarity;
    FilmRuntime.burstCount = count.clamp(0, 24);
  }

  void _applyCaptureScene(GameState next) {
    // A wipe card left over from an earlier take freezes the sim; a scene
    // always starts a fresh fight.
    _awaitingWipeChoice = false;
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

import '../core/film_capture_gate.dart';
import '../core/film_runtime.dart';
import '../core/game_director.dart';
import '../models/loot.dart';

/// A ready-made highlight moment for Shorts. One call stages the scene and
/// every camera toggle, so a recording script only has to start the screen
/// recorder and wait for the payoff.
///
/// Presets live in memory. They never write the capture save, and the capture
/// save never touches the Play save (`icap_` prefix).
class FilmPreset {
  const FilmPreset({
    required this.name,
    required this.hook,
    required this.zone,
    this.seed = 42_001,
    this.heroLevel,
    this.speed = 1.0,
    this.hudHidden = true,
    this.critMode = 1,
    this.lockBoss = true,
    this.zoomCols = 3,
    this.burstRarity,
    this.burstCount = 0,
    this.invulnerable = true,
    this.winnable = true,
    this.rushToPayoff = true,
  });

  /// Id used by `/preset` and the clip factory (`tool/shorts/`).
  final String name;

  /// Suggested on-screen hook, at most six words (Shorts rule).
  final String hook;

  final String zone;
  final int seed;

  /// Null means max level. A low value films the weak half of a contrast clip.
  final int? heroLevel;
  final double speed;
  final bool hudHidden;

  /// 0 hides CRIT numbers, 1 keeps the big payoffs.
  final int critMode;
  final bool lockBoss;
  final double zoomCols;
  final LootRarity? burstRarity;
  final int burstCount;
  final bool invulnerable;
  final bool winnable;

  /// Fast-forward to the last quarter of the boss, then play [speed].
  final bool rushToPayoff;

  Map<String, Object?> toJson() => {
    'name': name,
    'hook': hook,
    'zone': zone,
    'seed': seed,
    'heroLevel': heroLevel,
    'speed': speed,
    'hudHidden': hudHidden,
    'critMode': critMode,
    'lockBoss': lockBoss,
    'zoomCols': zoomCols,
    'burstRarity': burstRarity?.name,
    'burstCount': burstCount,
    'invulnerable': invulnerable,
    'winnable': winnable,
    'rushToPayoff': rushToPayoff,
  };
}

abstract final class FilmPresets {
  /// Ordered by how well each kind did on the channels (Dec 2026): progression
  /// and zone tours first, generic fights last.
  static final List<FilmPreset> all = List.unmodifiable(<FilmPreset>[
    // Contrast pair: record both, the factory splices them side by side.
    FilmPreset(
      name: 'weak_party',
      hook: 'Level 1 party',
      zone: 'sandy',
      heroLevel: 1,
      winnable: false,
      rushToPayoff: false,
      critMode: 0,
      zoomCols: 2,
    ),
    FilmPreset(
      name: 'max_party',
      hook: 'Level 100 party',
      zone: 'sandy',
      zoomCols: 2,
    ),
    FilmPreset(
      name: 'boss_kill',
      hook: 'One hit boss',
      zone: 'king',
      zoomCols: 4,
    ),
    FilmPreset(
      name: 'loot_rain',
      hook: 'Legendary loot explosion',
      zone: 'hell',
      burstRarity: LootRarity.legendary,
      burstCount: 12,
      zoomCols: 3,
    ),
    FilmPreset(
      name: 'crit_slowmo',
      hook: 'Watch this crit',
      zone: 'storm',
      speed: 0.5,
      zoomCols: 5,
    ),
    FilmPreset(
      name: 'fast_forward',
      hook: 'Idle for 10 seconds',
      zone: 'crystal',
      speed: 4,
      rushToPayoff: false,
      lockBoss: false,
      zoomCols: 0,
      critMode: 0,
    ),
    // Zone tour: one boss per zone, the factory cuts ~1 s from each.
    for (final z in _tourZones)
      FilmPreset(
        name: 'tour_$z',
        hook: 'Every cave is different',
        zone: z,
        speed: 2,
        zoomCols: 1,
      ),
  ]);

  static const _tourZones = [
    'sandy',
    'goblin',
    'king',
    'underworld',
    'dead',
    'hell',
    'crystal',
    'tide',
    'ember',
    'grove',
    'storm',
    'rime',
    'fen',
    'brass',
    'veil',
  ];

  static FilmPreset? byName(String name) {
    for (final p in all) {
      if (p.name == name) return p;
    }
    return null;
  }

  /// Sets every capture toggle, stages the scene, then arms the loot burst.
  /// Returns false when capture is off or the name is unknown.
  static bool apply(GameDirector director, String name) {
    if (!filmCaptureActive) return false;
    final p = byName(name);
    if (p == null) return false;
    FilmRuntime.timeScale = p.speed;
    FilmRuntime.hudHidden = p.hudHidden;
    FilmRuntime.critMode = p.critMode;
    FilmRuntime.lockOnBoss = p.lockBoss;
    FilmRuntime.zoomColsDelta = p.zoomCols;
    FilmRuntime.presetName = p.name;
    FilmRuntime.rushToPayoff = p.rushToPayoff;
    director.startCaptureBossScene(
      dungeonId: p.zone,
      layoutSeed: p.seed,
      invulnerable: p.invulnerable,
      winnable: p.winnable,
      heroLevel: p.heroLevel,
    );
    final rarity = p.burstRarity;
    if (rarity != null && p.burstCount > 0) {
      director.armCaptureDropBurst(rarity: rarity, count: p.burstCount);
    }
    director.refreshCaptureUi();
    return true;
  }
}

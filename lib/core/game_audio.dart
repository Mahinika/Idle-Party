import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

import '../models/loot.dart';
import 'audio_assets.dart';
import 'audio_failure_report.dart';
import 'crash_report.dart';
import 'audio_variation_bank.dart';
import 'combat_feel.dart';
import 'music_playback_plan.dart';
import 'music_playlist.dart';
import 'music_score.dart';

enum AmbienceKind { none, hub, dungeon }

enum _CombatFamily { melee, bow, spell, priority }

/// Platform SFX/haptics + SoLoud backend. Director's audio port — lives in
/// core so [GameDirector] does not import ui/.
abstract final class GameAudio {
  static bool muted = false;
  static bool hapticsEnabled = true;

  /// Master SFX gain 0..1 (default 0.45).
  static double sfxVolume = 0.70;

  /// Ambience gain 0..1 (default 0.20).
  static double ambienceVolume = 0.20;

  /// Background music gain 0..1 (default 0.22).
  static double musicVolume = 0.40;

  /// Per play-id floor so the same weapon does not hammer.
  /// Short enough that a kill and a crit still speak after a swing.
  static const combatFeelMinGap = Duration(milliseconds: 280);

  /// Sliding window for total combat feel *events* (not layers).
  static const combatWindow = Duration(milliseconds: 200);
  static const combatWindowMax = 2;

  static const lootMinGap = Duration(milliseconds: 1200);
  static const unlockMinGap = Duration(seconds: 2);
  static const uiMinGap = Duration(milliseconds: 80);

  static bool _ready = false;
  static bool _initFailed = false;

  /// Bumps when the engine is torn down so an in-flight load does not retry
  /// against a disposed SoLoud.
  static int _assetLoadGeneration = 0;
  static final Map<String, AudioSource> _sourcesByPath =
      <String, AudioSource>{};
  static AudioSource? _hubAmb;
  static final Map<String, AudioSource> _byPath = <String, AudioSource>{};
  static final MusicPlaylist _playlist = MusicPlaylist();
  static String? _trackPath;
  static final Map<ZoneMood, AudioSource> _moodAmb = <ZoneMood, AudioSource>{};
  static ZoneMood _audibleMood = ZoneMood.warm;
  static bool _encounterHot = false;
  static final List<DateTime> _launchWindowAt = <DateTime>[];
  static DateTime? _lastLaunchAt;

  /// Phone-friendly cap. Music and air are protected so hits can steal the rest.
  static const voiceCap = 24;
  static const dropQuietLayersAt = 18;
  static AudioSource? _resolveMusic;
  static AudioSource? _downMusic;
  static SoundHandle? _ambienceHandle;
  static SoundHandle? _musicHandle;
  static AmbienceKind _ambience = AmbienceKind.none;
  static bool _backgroundPaused = false;
  static final MusicScore _score = MusicScore();
  static MusicStem _playing = MusicStem.none;
  static Timer? _scoreTimer;
  static int _fadeGen = 0;
  static final Map<String, DateTime> _lastPlayAt = <String, DateTime>{};
  static final Map<_CombatFamily, DateTime> _lastFamilyAt =
      <_CombatFamily, DateTime>{};
  static final List<DateTime> _combatWindowAt = <DateTime>[];
  static DateTime? _lastLootAt;
  static DateTime? _lastUnlockAt;
  static DateTime? _lastUiAt;
  static final Map<String, DateTime> _lastCueAt = <String, DateTime>{};
  static final DateTime _epoch = DateTime.fromMillisecondsSinceEpoch(0);
  static final math.Random _rng = math.Random();

  /// Per-id gain multiplier on top of [sfxVolume].
  static const Map<String, double> _idGain = <String, double>{
    'ui': 0.75,
    'ui_tap': 0.48,
    'ui_tab': 0.46,
    'ui_confirm': 0.74,
    'ui_back': 0.66,
    'ui_deny': 0.70,
    'loot': 0.80,
    'loot_rare': 0.84,
    'loot_epic': 0.88,
    'loot_legendary': 0.92,
    'gold': 0.78,
    'equip': 0.76,
    'forge_up': 0.80,
    'achievement': 0.82,
    'ascend': 0.84,
    'enemy_hit': 0.74,
    'low_hp': 0.86,
    'hero_down': 0.84,
    'heal': 0.84,
    'shield': 0.66,
    'boss_tell': 0.78,
    'enrage': 0.82,
    'enemy_die_flesh': 0.70,
    'enemy_die_bone': 0.70,
    'enemy_die_stone': 0.72,
    'unlock': 0.72,
    'level': 0.78,
    'clear': 0.70,
    'boss': 0.75,
    'wipe': 0.78,
    'flask': 0.82,
    'crit': 0.96,
    'kill': 0.92,
    'hit_blade': 0.88,
    'hit_axe': 0.90,
    'hit_blunt': 0.90,
    'hit_dagger': 0.85,
    'hit_fist': 0.86,
    'hit_bow': 0.84,
    'bow_release': 0.80,
    'cast_fire': 0.74,
    'cast_frost': 0.74,
    'cast_holy': 0.72,
    'cast_shadow': 0.74,
    'cast_arcane': 0.74,
    'cast_nature': 0.72,
    'cast_lightning': 0.76,
    'cast_demon': 0.76,
    'cast_poison': 0.72,
    'spell_fire': 0.86,
    'spell_frost': 0.86,
    'spell_holy': 0.84,
    'spell_shadow': 0.86,
    'spell_arcane': 0.86,
    'spell_nature': 0.86,
    'spell_lightning': 0.88,
    'spell_demon': 0.88,
    'spell_poison': 0.84,
    'swish_melee': 0.55,
    'swish_bow': 0.50,
    'mat_flesh': 0.82,
    'mat_bone': 0.78,
    'mat_wet': 0.74,
    'mat_stone': 0.80,
  };

  /// Test hook: counts play attempts that passed mute/rate-limit gates.
  @visibleForTesting
  static int debugPlayCount = 0;

  /// Fight stings that briefly duck bed music and cave air.
  @visibleForTesting
  static int debugDuckCount = 0;

  /// Test clock so a gap can be measured without sleeping.
  @visibleForTesting
  static DateTime? debugNow;

  /// Ids that reached [_hapticFor], including ones with no pulse.
  @visibleForTesting
  static final List<String> debugHapticIds = <String>[];

  static DateTime _clock() => debugNow ?? DateTime.now();

  /// Test hook: how many times ambience/music were actually (re)started.
  @visibleForTesting
  static int debugBackgroundStartCount = 0;

  @visibleForTesting
  @visibleForTesting
  static double debugEffectiveMusicVolume() => _effectiveMusicVolume();

  @visibleForTesting
  static void debugSetEncounterHot(bool hot) {
    _encounterHot = hot;
  }

  static void debugReset() {
    debugPlayCount = 0;
    debugDuckCount = 0;
    debugBackgroundStartCount = 0;
    debugHapticIds.clear();
    debugNow = null;
    _lastPlayAt.clear();
    _lastFamilyAt.clear();
    _combatWindowAt.clear();
    _lastLootAt = null;
    _lastUnlockAt = null;
    _lastUiAt = null;
    _lastCueAt.clear();
    _audibleMood = ZoneMood.warm;
    _encounterHot = false;
    _launchWindowAt.clear();
    _lastLaunchAt = null;
    _trackPath = null;
    _playlist.reset();
    AudioVariationCatalog.resetMemory();
    _sfxReady = false;
    _warmFuture = null;
    _scoreTimer?.cancel();
    _scoreTimer = null;
    _score.reset();
    _playing = MusicStem.none;
    _fadeGen++;
  }

  static bool get isReady => _ready;

  /// True once SFX banks + dungeon bed are loaded (may lag [isReady]).
  static bool get sfxReady => _sfxReady;

  static bool _sfxReady = false;
  static Future<void>? _warmFuture;

  /// Boots SoLoud + hub ambience/music only — keeps cold start off the main
  /// hitch. Call [warmRemainingAssets] (unawaited) right after.
  static Future<void> init() async {
    if (_ready || _initFailed) return;
    var engineUp = false;
    try {
      final soloud = SoLoud.instance;
      if (!soloud.isInitialized) {
        await soloud.init();
      }
      engineUp = true;
      soloud.setMaxActiveVoiceCount(voiceCap);
      _hubAmb = await soloud.loadAsset(AudioAssets.hubAmbience);
      for (final path in AudioAssets.hubTracks) {
        await _loadPath(path);
      }
      _ready = true;
    } catch (e, st) {
      _initFailed = true;
      if (kDebugMode) debugPrint('GameAudio.init failed: $e\n$st');
      // A missing native library throws on SoLoud.instance itself. Touching
      // it again here would escape this catch and fail the boot test.
      if (engineUp) {
        AudioFailureReport.loadFailed(AudioAssets.hubAmbience, e, st);
      }
    }
  }

  /// Loads SFX banks + dungeon bed off the critical path. Yields between
  /// assets so the first hub frame can paint.
  static Future<void> warmRemainingAssets() {
    return _warmFuture ??= _warmRemainingAssets();
  }

  static Future<void> _warmRemainingAssets() async {
    if (!_ready || _initFailed) return;
    var loading = '';
    try {
      final soloud = SoLoud.instance;
      for (final bank in AudioVariationCatalog.banks.values) {
        for (final v in bank.variations) {
          if (_sourcesByPath.containsKey(v.path)) continue;
          loading = v.path;
          _sourcesByPath[v.path] = await soloud.loadAsset(v.path);
          await Future<void>.delayed(Duration.zero);
        }
      }
      loading = AudioAssets.resolveMusic;
      _resolveMusic ??= await soloud.loadAsset(AudioAssets.resolveMusic);
      loading = AudioAssets.downMusic;
      _downMusic ??= await soloud.loadAsset(AudioAssets.downMusic);
      _sfxReady = true;
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('GameAudio.warmRemainingAssets failed: $e\n$st');
      }
      if (loading.isNotEmpty) {
        AudioFailureReport.loadFailed(loading, e, st);
      }
    }
  }

  /// Ensures dungeon bed is present before [setAmbience] (hub bed is in [init]).
  static Future<void> _ensureBedFor(AmbienceKind kind) async {
    if (!_ready || _initFailed) return;
    if (kind != AmbienceKind.dungeon) return;
    await _ensureMood(_score.mood);
  }

  static Future<void> _ensureMood(ZoneMood mood) async {
    if (!_ready || _initFailed) return;
    try {
      final soloud = SoLoud.instance;
      _moodAmb[mood] ??= await soloud.loadAsset(
        AudioAssets.dungeonAmbience(mood),
      );
      for (final path in AudioAssets.dungeonTracks(mood)) {
        await _loadPath(path);
      }
      for (final path in AudioAssets.bossTracks) {
        await _loadPath(path);
      }
    } catch (e, st) {
      final path = AudioAssets.dungeonAmbience(mood);
      if (kDebugMode) debugPrint('GameAudio mood load failed: $path: $e\n$st');
      AudioFailureReport.loadFailed(path, e, st);
    }
  }

  static Future<AudioSource?> _loadPath(String path, {int attempt = 0}) async {
    final cached = _byPath[path];
    if (cached != null) return cached;
    if (!_ready || _initFailed) return null;
    if (!SoLoud.instance.isInitialized) return null;
    final generation = _assetLoadGeneration;
    try {
      final source = await SoLoud.instance.loadAsset(path);
      if (generation != _assetLoadGeneration || !_ready) {
        try {
          await SoLoud.instance.disposeSource(source);
        } catch (e, st) {
          if (kDebugMode) {
            debugPrint('GameAudio drop stale source failed: $path: $e\n$st');
          }
        }
        return null;
      }
      _byPath[path] = source;
      return source;
    } catch (e, st) {
      if (kDebugMode) debugPrint('GameAudio load failed: $path: $e\n$st');
      // One retry. A cold start on the emulator can fail the first
      // loadAsset of bed_dark.ogg before the engine is ready to decode,
      // and a restart can dispose SoLoud under the in-flight load.
      if (debugRetryAssetLoad(
        attempt: attempt,
        ready: _ready && !_initFailed,
        generation: generation,
        nowGeneration: _assetLoadGeneration,
      )) {
        await Future<void>.delayed(const Duration(milliseconds: 150));
        if (generation != _assetLoadGeneration || !_ready) return null;
        return _loadPath(path, attempt: attempt + 1);
      }
      if (generation == _assetLoadGeneration) {
        AudioFailureReport.loadFailed(path, e, st);
      }
      return null;
    }
  }

  /// True only for the first failure while this engine generation is still up.
  @visibleForTesting
  static bool debugRetryAssetLoad({
    required int attempt,
    required bool ready,
    required int generation,
    required int nowGeneration,
  }) => attempt == 0 && ready && generation == nowGeneration;

  @visibleForTesting
  static int get debugAssetLoadGeneration => _assetLoadGeneration;

  /// Drops songs that are not part of the place the party is in.
  static Future<void> _dropUnusedTracks(Set<String> keep) async {
    if (!_ready) return;
    final drop = _byPath.keys.where((path) => !keep.contains(path)).toList();
    for (final path in drop) {
      final source = _byPath.remove(path);
      if (source == null) continue;
      try {
        await SoLoud.instance.disposeSource(source);
      } catch (e, st) {
        if (kDebugMode) debugPrint('GameAudio dispose track failed: $e\n$st');
      }
    }
  }

  static Set<String> _tracksForPlace() {
    if (_score.place == MusicPlace.hub) {
      return AudioAssets.hubTracks.toSet();
    }
    if (_score.place == MusicPlace.dungeon) {
      return <String>{
        ...AudioAssets.dungeonTracks(_score.mood),
        ...AudioAssets.bossTracks,
      };
    }
    return <String>{?_trackPath};
  }

  static void disposeEngine() {
    _assetLoadGeneration++;
    if (!_ready) return;
    try {
      stopAmbience();
      SoLoud.instance.deinit();
    } catch (e, st) {
      if (kDebugMode) debugPrint('GameAudio disposeEngine failed: $e\n$st');
    }
    _sourcesByPath.clear();
    _byPath.clear();
    _trackPath = null;
    _hubAmb = null;
    _moodAmb.clear();
    _audibleMood = ZoneMood.warm;
    _encounterHot = false;
    _resolveMusic = null;
    _downMusic = null;
    _scoreTimer?.cancel();
    _scoreTimer = null;
    _score.reset();
    _playing = MusicStem.none;
    _ready = false;
    _sfxReady = false;
    _warmFuture = null;
  }

  static void applyVolumes({double? sfx, double? ambience, double? music}) {
    if (sfx != null) sfxVolume = sfx.clamp(0.0, 1.0);
    if (ambience != null) {
      ambienceVolume = ambience.clamp(0.0, 1.0);
      _refreshAmbienceVolume();
    }
    if (music != null) {
      musicVolume = music.clamp(0.0, 1.0);
      _refreshMusicVolume();
    }
  }

  static void setMuted(bool value) {
    if (muted == value) return;
    muted = value;
    if (muted) {
      stopAmbience();
    }
    // Unmute playback is the caller's [setAmbience] so the place and boss
    // cue stay in one path (settings always follows this with a sync).
  }

  static void play(String id) {
    if (muted) return;
    if (id == 'ui') id = 'ui_tap';
    final now = _clock();

    if (id.startsWith('ui_')) {
      final last = _lastUiAt ?? _epoch;
      if (now.difference(last) < uiMinGap) return;
      _lastUiAt = now;
    } else if (AudioAssets.lootIds.contains(id)) {
      final last = _lastLootAt ?? _epoch;
      if (now.difference(last) < lootMinGap) return;
      _lastLootAt = now;
    } else if (id == 'unlock' || id == 'achievement' || id == 'ascend') {
      final last = _lastUnlockAt ?? _epoch;
      if (now.difference(last) < unlockMinGap) return;
      _lastUnlockAt = now;
    }

    if (AudioAssets.combatFeelIds.contains(id)) {
      if (id.startsWith('hit') || id.startsWith('spell_')) {
        playCombatHit(CombatFeelHit(impactId: id));
        return;
      }
      if (!_admitCombatFeel(id, now)) return;
    }

    debugPlayCount++;
    _hapticFor(id);
    _playLayer(id, volumeMul: 1.0, pan: 0.0, speedMul: 1.0);
    if (id == 'wipe' ||
        id == 'boss' ||
        id == 'clear' ||
        id == 'loot_legendary' ||
        id == 'ascend' ||
        id == 'crit' ||
        id == 'kill') {
      _duckBackgroundBriefly();
    }
  }

  /// Hero hurt, tells, and deaths. Separate from the weapon hammer.
  static void playCue(String id) {
    if (muted || !AudioAssets.bodyCueIds.contains(id)) return;
    final now = _clock();
    final gap = switch (id) {
      'enemy_hit' => const Duration(milliseconds: 360),
      'low_hp' => const Duration(seconds: 9),
      'heal' || 'shield' => const Duration(milliseconds: 520),
      'boss_tell' || 'enrage' => const Duration(milliseconds: 900),
      _ => const Duration(milliseconds: 280),
    };
    final last = _lastCueAt[id] ?? _epoch;
    if (now.difference(last) < gap) return;
    _lastCueAt[id] = now;
    debugPlayCount++;
    _hapticFor(id);
    if (id == 'heal' ||
        id == 'low_hp' ||
        id == 'hero_down' ||
        id == 'boss_tell') {
      _duckBackgroundBriefly();
    }
    final cueVol = id == 'low_hp' ? 1.12 : 1.0;
    _playLayer(id, volumeMul: cueVol, pan: 0.0, speedMul: 1.0);
  }

  /// Arrow string or spell cast. Separate limiter so shots do not eat hits.
  static void playLaunch(String id) {
    if (muted || !AudioAssets.launchIds.contains(id)) return;
    final now = _clock();
    if (!_admitLaunch(now)) return;
    debugPlayCount++;
    _hapticFor(id.startsWith('cast_') ? 'spell_fire' : 'hit_bow');
    _playLayer(id, volumeMul: 1.0, pan: 0.0, speedMul: 1.0);
  }

  static bool _admitLaunch(DateTime now) {
    final last = _lastLaunchAt ?? _epoch;
    // Casts and bow releases share one short gap so a volley stays readable.
    if (now.difference(last) < const Duration(milliseconds: 120)) return false;
    _launchWindowAt.removeWhere((t) => now.difference(t) >= combatWindow);
    if (_launchWindowAt.length >= combatWindowMax) return false;
    _lastLaunchAt = now;
    _launchWindowAt.add(now);
    return true;
  }

  /// UI and body chirps yield when the phone is already full of hits.
  static bool _shouldDrop(String id) {
    final quiet =
        id.startsWith('mat_') ||
        id.startsWith('swish_') ||
        id.startsWith('ui_');
    if (!quiet) return false;
    try {
      return SoLoud.instance.getActiveVoiceCount() >= dropQuietLayersAt;
    } catch (e, st) {
      CrashReport.recordNonFatal(e, st, reason: 'game_audio:voice_count');
      return false;
    }
  }

  /// Fight is up: cave air steps back so hits read. Returns over about 1.5s.
  static void setEncounterHot(bool hot) {
    if (_encounterHot == hot) return;
    _encounterHot = hot;
    final handle = _ambienceHandle;
    if (!_ready || muted) return;
    try {
      final soloud = SoLoud.instance;
      if (handle != null) {
        soloud.fadeVolume(
          handle,
          _effectiveAmbienceVolume(),
          const Duration(milliseconds: 1500),
        );
      }
      final mus = _musicHandle;
      if (mus != null) {
        soloud.fadeVolume(
          mus,
          _musicGain(_playing),
          const Duration(milliseconds: 1500),
        );
      }
    } catch (e, st) {
      if (kDebugMode) debugPrint('GameAudio encounter duck failed: $e\n$st');
    }
  }

  /// Layered combat hit: optional swish → impact → soft material chirp.
  static void playCombatHit(CombatFeelHit hit) {
    if (muted) return;
    final now = _clock();
    final id = hit.impactId;
    if (!_admitCombatFeel(id, now)) {
      if (id.startsWith('hit') || id.startsWith('spell_')) {
        _hapticFor('hit_blade');
      }
      return;
    }

    debugPlayCount++;
    _hapticFor(id);

    final distGain = CombatFeel.distanceGain(hit.distance);
    final pan = hit.panBias.clamp(-0.55, 0.55);
    final volMul = (0.82 + _rng.nextDouble() * 0.20) * distGain;
    final heavyMul = hit.heavy ? 1.12 : 1.0;
    final speedMul = hit.heavy ? 0.94 : 1.0;
    final isSpell = id.startsWith('spell_');

    if (hit.withSwish && !isSpell) {
      // Follow-through sits about 10 dB under the weapon contact.
      _playLayer(
        CombatFeel.swishIdFor(id),
        volumeMul: volMul * 0.26,
        pan: pan,
        speedMul: speedMul,
        heavy: hit.heavy,
      );
    }

    final impactDelay = hit.withSwish && !isSpell
        ? const Duration(milliseconds: 55)
        : Duration.zero;
    void playImpactAndMat() {
      if (muted) return;
      _playLayer(
        id,
        volumeMul: volMul * heavyMul,
        pan: pan,
        speedMul: speedMul,
        heavy: hit.heavy,
      );
      // Material chirps are physical-only — spells keep school identity.
      if (!isSpell) {
        // Body layer sits about 3 dB under the weapon contact.
        _playLayer(
          CombatFeel.materialSfxId(hit.material),
          volumeMul: volMul * 0.71,
          pan: pan * 0.8,
          speedMul: speedMul,
          heavy: false,
        );
      }
    }

    if (impactDelay == Duration.zero) {
      playImpactAndMat();
    } else {
      Future<void>.delayed(impactDelay, playImpactAndMat);
    }
  }

  static void _playLayer(
    String id, {
    required double volumeMul,
    required double pan,
    required double speedMul,
    bool heavy = false,
  }) {
    if (!_ready) return;
    if (_shouldDrop(id)) return;
    final bank = AudioVariationCatalog.banks[id];
    if (bank == null || bank.isEmpty) return;
    var path = '';
    try {
      final variation = bank.pick(_rng, heavy: heavy);
      path = variation.path;
      final source = _sourcesByPath[variation.path];
      if (source == null) return;
      final pitched = variation.rollPitch(_rng) * speedMul;
      final pitch = speedMul > 1.15
          ? pitched.clamp(0.85, 1.50)
          : pitched.clamp(0.85, 1.15);
      final layerVol = (variation.rollVolume(_rng) * volumeMul).clamp(0.0, 1.5);
      final gain = _idGain[id] ?? 1.0;
      final soloud = SoLoud.instance;
      final handle = soloud.play(
        source,
        volume: (sfxVolume * gain * layerVol).clamp(0.0, 1.0),
        pan: pan.clamp(-1.0, 1.0),
        paused: pitch != 1.0,
      );
      if (pitch != 1.0) {
        soloud.setRelativePlaySpeed(handle, pitch);
        soloud.setPause(handle, false);
      }
    } catch (e, st) {
      if (kDebugMode) debugPrint('GameAudio play failed: $e\n$st');
      if (path.isNotEmpty) AudioFailureReport.playFailed(path, e, st);
    }
  }

  static bool _admitCombatFeel(String id, DateTime now) {
    final family = _familyFor(id);
    final familyGap = switch (family) {
      _CombatFamily.melee => const Duration(milliseconds: 140),
      _CombatFamily.bow => const Duration(milliseconds: 160),
      _CombatFamily.spell => const Duration(milliseconds: 150),
      // A kill and a crit both speak even when a swing just filled the window.
      _CombatFamily.priority => Duration.zero,
    };
    final lastFamily = _lastFamilyAt[family] ?? _epoch;
    if (now.difference(lastFamily) < familyGap) return false;

    final lastId = _lastPlayAt[id] ?? _epoch;
    if (now.difference(lastId) < combatFeelMinGap) return false;

    _combatWindowAt.removeWhere((t) => now.difference(t) >= combatWindow);
    final priority = AudioAssets.priorityFeelIds.contains(id);
    if (!priority && _combatWindowAt.length >= combatWindowMax) {
      return false;
    }

    _lastPlayAt[id] = now;
    _lastFamilyAt[family] = now;
    _combatWindowAt.add(now);
    return true;
  }

  static _CombatFamily _familyFor(String id) {
    if (AudioAssets.priorityFeelIds.contains(id)) {
      return _CombatFamily.priority;
    }
    if (AudioAssets.bowFeelIds.contains(id)) return _CombatFamily.bow;
    if (AudioAssets.spellFeelIds.contains(id)) return _CombatFamily.spell;
    return _CombatFamily.melee;
  }

  static Future<void> setAmbience(
    AmbienceKind kind, {
    bool forceRestart = false,
    bool? bossFight,
    int floor = 0,
    String? dungeonId,
  }) async {
    final now = DateTime.now();
    final placeChanged = _score.setPlace(_placeOf(kind), now);
    final moodChanged =
        dungeonId != null &&
        _score.setMood(AudioAssets.moodForDungeon(dungeonId));
    final bossChanged = bossFight != null && kind == AmbienceKind.dungeon
        ? _score.syncBoss(active: bossFight, floor: floor, now: now)
        : false;
    _ambience = kind;
    if (kind != AmbienceKind.dungeon) _encounterHot = false;
    if (!_ready || muted || _backgroundPaused) {
      if (muted) stopAmbience();
      return;
    }
    _ensureScoreTimer();
    // Rest is a real state (no music handle). Do not treat that as a
    // failed start and restart the bed on every settings sync.
    final musicOk = _musicMatches();
    if (MusicPlaybackPlan.canSkipAmbienceRestart(
      forceRestart: forceRestart,
      placeChanged: placeChanged,
      bossChanged: bossChanged,
      moodChanged: moodChanged,
      sameKind: kind == _ambience,
      ambienceHandleLive: _voiceLive(_ambienceHandle),
      musicInSync: musicOk,
    )) {
      return;
    }
    await _ensureBedFor(kind);
    if (forceRestart ||
        placeChanged ||
        moodChanged ||
        _ambienceHandle == null) {
      _restartAmbienceOnly();
    }
    if (forceRestart ||
        placeChanged ||
        bossChanged ||
        moodChanged ||
        !musicOk) {
      await _realizeMusic(
        restart: forceRestart || placeChanged || bossChanged || moodChanged,
      );
    }
  }

  /// Fight state, without going through a full ambience restart.
  static void syncBossFight({required bool active, required int floor}) {
    if (_score.syncBoss(active: active, floor: floor, now: DateTime.now())) {
      unawaited(_realizeMusic());
    }
  }

  /// Stairs opened. Short resolution, then quiet.
  static void noteFloorClear(int floor) {
    if (_score.noteClear(floor, DateTime.now())) {
      unawaited(_realizeMusic());
    }
  }

  /// Party wiped. Falling phrase, then a longer quiet.
  static void noteWipe() {
    if (_score.noteWipe(DateTime.now())) {
      unawaited(_realizeMusic());
    }
  }

  static MusicPlace _placeOf(AmbienceKind kind) => switch (kind) {
    AmbienceKind.hub => MusicPlace.hub,
    AmbienceKind.dungeon => MusicPlace.dungeon,
    AmbienceKind.none => MusicPlace.none,
  };

  static bool _voiceLive(SoundHandle? handle) {
    if (handle == null || !_ready) return false;
    try {
      return SoLoud.instance.getIsValidVoiceHandle(handle);
    } catch (e, st) {
      CrashReport.recordNonFatal(e, st, reason: 'game_audio:voice_live');
      return false;
    }
  }

  @visibleForTesting
  static bool debugMusicMatches() => _musicMatches();

  static bool _musicMatches() {
    return MusicPlaybackPlan.musicMatches(
      score: _score,
      playing: _playing,
      musicHandleLive: _voiceLive(_musicHandle),
      audibleMood: _audibleMood,
      muted: muted,
      musicVolume: musicVolume,
    );
  }

  /// Restores bed music after a fullscreen ad or consent form when lifecycle
  /// resume did not run. No-op while muted or backgrounded.
  static void resyncAfterInterrupt() {
    if (!MusicPlaybackPlan.shouldPlayBackground(
      engineReady: _ready,
      muted: muted,
      backgroundPaused: _backgroundPaused,
    )) {
      return;
    }
    unawaited(
      setAmbience(
        _ambience,
        forceRestart: !_musicMatches() || !_voiceLive(_ambienceHandle),
      ),
    );
  }

  static void _ensureScoreTimer() {
    if (_scoreTimer != null) return;
    // Widget tests boot the app. A periodic timer left running fails the test.
    final binding = SchedulerBinding.instance.runtimeType.toString();
    if (binding.contains('Test')) return;
    _scoreTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_ready || _backgroundPaused) return;
      final advanced = _score.tick(DateTime.now());
      if (muted) return;
      // Heal a dead voice handle or advance the score clock to the next bed.
      if (!advanced && _musicMatches()) return;
      unawaited(_realizeMusic(restart: true));
    });
  }

  static void _restartAmbienceOnly() {
    final amb = _ambienceHandle;
    _ambienceHandle = null;
    if (_ready && amb != null) {
      try {
        SoLoud.instance.stop(amb);
      } catch (e, st) {
        if (kDebugMode) debugPrint('GameAudio ambience stop failed: $e\n$st');
      }
    }
    if (!_ready || muted || _backgroundPaused) return;
    final ambSource = switch (_ambience) {
      AmbienceKind.hub => _hubAmb,
      AmbienceKind.dungeon => _moodAmb[_score.mood],
      AmbienceKind.none => null,
    };
    if (ambSource == null) return;
    try {
      debugBackgroundStartCount++;
      final handle = SoLoud.instance.play(
        ambSource,
        volume: _effectiveAmbienceVolume(),
        looping: true,
      );
      SoLoud.instance.setProtectVoice(handle, true);
      _ambienceHandle = handle;
      unawaited(_dropOtherAmbience());
    } catch (e, st) {
      _ambienceHandle = null;
      if (kDebugMode) debugPrint('GameAudio ambience start failed: $e\n$st');
      final path = switch (_ambience) {
        AmbienceKind.hub => AudioAssets.hubAmbience,
        AmbienceKind.dungeon => AudioAssets.dungeonAmbience(_score.mood),
        AmbienceKind.none => '',
      };
      if (path.isNotEmpty) AudioFailureReport.playFailed(path, e, st);
    }
  }

  static Future<void> _realizeMusic({bool restart = false}) async {
    if (!_ready || muted || _backgroundPaused) return;
    final stem = musicVolume <= 0.01 ? MusicStem.none : _score.stem;
    if (!restart &&
        _playing == stem &&
        (stem == MusicStem.none || _musicHandle != null)) {
      return;
    }
    final gen = ++_fadeGen;
    final previous = _musicHandle;
    _musicHandle = null;
    _playing = stem;
    final fade = _fadeFor(stem);
    _releaseHandle(previous, fade);
    if (stem == MusicStem.none) return;
    if (_isPlaylist(stem)) {
      _trackPath = _pickTrack(stem);
    }
    await _ensureStem(stem);
    if (gen != _fadeGen || muted || _backgroundPaused) return;
    final source = _sourceFor(stem);
    if (source == null) {
      _playing = MusicStem.none;
      return;
    }
    try {
      final soloud = SoLoud.instance;
      if (stem == MusicStem.hub || stem == MusicStem.dungeon) {
        final length = soloud.getLength(source);
        _score.setBedLimit(length);
      }
      final handle = soloud.play(source, volume: 0.001, looping: _loops(stem));
      if (gen != _fadeGen) {
        _releaseHandle(handle, Duration.zero);
        return;
      }
      soloud.setProtectVoice(handle, true);
      _musicHandle = handle;
      if (stem == MusicStem.dungeon) _audibleMood = _score.mood;
      soloud.fadeVolume(handle, _musicGain(stem), fade);
      unawaited(
        Future<void>.delayed(fade, () async {
          if (!_ready) return;
          await _dropUnusedTracks(_tracksForPlace());
        }),
      );
    } catch (e, st) {
      _musicHandle = null;
      _playing = MusicStem.none;
      if (kDebugMode) debugPrint('GameAudio music start failed: $e\n$st');
      final path = switch (stem) {
        MusicStem.resolve => AudioAssets.resolveMusic,
        MusicStem.down => AudioAssets.downMusic,
        _ => _trackPath ?? '',
      };
      if (path.isNotEmpty) AudioFailureReport.playFailed(path, e, st);
    }
  }

  static Future<void> _ensureStem(MusicStem stem) async {
    if (!_ready) return;
    var loading = '';
    try {
      final soloud = SoLoud.instance;
      switch (stem) {
        case MusicStem.hub:
          for (final path in AudioAssets.hubTracks) {
            await _loadPath(path);
          }
        case MusicStem.dungeon:
          await _ensureMood(_score.mood);
          final path = _trackPath;
          if (path != null) await _loadPath(path);
        case MusicStem.boss:
          for (final path in AudioAssets.bossTracks) {
            await _loadPath(path);
          }
        case MusicStem.resolve:
          loading = AudioAssets.resolveMusic;
          _resolveMusic ??= await soloud.loadAsset(loading);
        case MusicStem.down:
          loading = AudioAssets.downMusic;
          _downMusic ??= await soloud.loadAsset(loading);
        case MusicStem.none:
          break;
      }
    } catch (e, st) {
      if (kDebugMode) debugPrint('GameAudio stem load failed: $e\n$st');
      if (loading.isNotEmpty) AudioFailureReport.loadFailed(loading, e, st);
    }
  }

  static bool _isPlaylist(MusicStem stem) =>
      stem == MusicStem.hub ||
      stem == MusicStem.dungeon ||
      stem == MusicStem.boss;

  static String _pickTrack(MusicStem stem) => switch (stem) {
    MusicStem.hub => _playlist.pick('hub', AudioAssets.hubTracks, _rng),
    MusicStem.dungeon => _playlist.pick(
      'dungeon-${_score.mood.name}',
      AudioAssets.dungeonTracks(_score.mood),
      _rng,
    ),
    MusicStem.boss => _playlist.pick('boss', AudioAssets.bossTracks, _rng),
    _ => AudioAssets.hubMusic,
  };

  static AudioSource? _sourceFor(MusicStem stem) => switch (stem) {
    MusicStem.hub ||
    MusicStem.dungeon ||
    MusicStem.boss => _trackPath == null ? null : _byPath[_trackPath],
    MusicStem.resolve => _resolveMusic,
    MusicStem.down => _downMusic,
    MusicStem.none => null,
  };

  /// Hub and cave beds loop until the score starts the next song, so the
  /// ear does not drop out between the file end and the one-second clock.
  /// Boss holds until the fight ends.
  static bool _loops(MusicStem stem) =>
      stem == MusicStem.boss ||
      stem == MusicStem.hub ||
      stem == MusicStem.dungeon;

  static Future<void> _dropOtherAmbience() async {
    if (!_ready) return;
    final keep = _ambience == AmbienceKind.dungeon ? _score.mood : null;
    final drop = _moodAmb.keys.where((mood) => mood != keep).toList();
    for (final mood in drop) {
      final source = _moodAmb.remove(mood);
      if (source == null) continue;
      try {
        await SoLoud.instance.disposeSource(source);
      } catch (e, st) {
        if (kDebugMode) {
          debugPrint('GameAudio ambience dispose failed: $e\n$st');
        }
      }
    }
  }

  static double _stemGain(MusicStem stem) => switch (stem) {
    MusicStem.boss => 1.08,
    MusicStem.resolve => 1.04,
    _ => 1.0,
  };

  static double _musicGain(MusicStem stem) =>
      (_effectiveMusicVolume() * _stemGain(stem)).clamp(0.0, 1.0);

  static Duration _fadeFor(MusicStem stem) => switch (stem) {
    MusicStem.boss => const Duration(milliseconds: 420),
    MusicStem.resolve || MusicStem.down => const Duration(milliseconds: 280),
    MusicStem.none => const Duration(milliseconds: 1600),
    _ => const Duration(milliseconds: 1100),
  };

  static void _releaseHandle(SoundHandle? handle, Duration fade) {
    if (handle == null || !_ready) return;
    try {
      if (fade == Duration.zero) {
        SoLoud.instance.stop(handle);
        return;
      }
      SoLoud.instance.fadeVolume(handle, 0, fade);
      Future<void>.delayed(fade, () {
        try {
          SoLoud.instance.stop(handle);
        } catch (e, st) {
          if (kDebugMode) debugPrint('GameAudio fade stop failed: $e\n$st');
        }
      });
    } catch (e, st) {
      if (kDebugMode) debugPrint('GameAudio music release failed: $e\n$st');
    }
  }

  static void stopAmbience() {
    final amb = _ambienceHandle;
    final mus = _musicHandle;
    _ambienceHandle = null;
    _musicHandle = null;
    _playing = MusicStem.none;
    _fadeGen++;
    if (!_ready) return;
    try {
      final soloud = SoLoud.instance;
      if (amb != null) soloud.stop(amb);
      if (mus != null) soloud.stop(mus);
    } catch (e, st) {
      if (kDebugMode) debugPrint('GameAudio stopAmbience failed: $e\n$st');
    }
  }

  /// App lifecycle: pause ambience + music when backgrounded.
  ///
  /// [release] also stops voices and the score timer so a hidden process
  /// is not holding decoded audio streams open. A brief inactive shade
  /// swipe should leave [release] false.
  static void onAppPaused({bool release = false}) {
    _backgroundPaused = true;
    if (release) {
      stopAmbience();
      _scoreTimer?.cancel();
      _scoreTimer = null;
      return;
    }
    _pauseBackgroundInternal();
  }

  static void onAppResumed() {
    _backgroundPaused = false;
    if (!muted) {
      unawaited(setAmbience(_ambience, forceRestart: true));
    }
  }

  static void _pauseBackgroundInternal() {
    if (!_ready) return;
    try {
      final soloud = SoLoud.instance;
      final amb = _ambienceHandle;
      if (amb != null) soloud.setPause(amb, true);
      final mus = _musicHandle;
      if (mus != null) soloud.setPause(mus, true);
    } catch (_) {
      stopAmbience();
    }
  }

  static void _refreshAmbienceVolume() {
    final h = _ambienceHandle;
    if (h == null || !_ready) return;
    try {
      SoLoud.instance.setVolume(h, _effectiveAmbienceVolume());
    } catch (e, st) {
      if (kDebugMode) debugPrint('GameAudio ambience volume failed: $e\n$st');
    }
  }

  static void _refreshMusicVolume() {
    if (!_ready) return;
    final h = _musicHandle;
    if (musicVolume <= 0.01) {
      if (h != null) {
        _releaseHandle(h, const Duration(milliseconds: 200));
        _musicHandle = null;
        _playing = MusicStem.none;
      }
      return;
    }
    if (h != null) {
      try {
        SoLoud.instance.setVolume(h, _musicGain(_playing));
      } catch (e, st) {
        if (kDebugMode) debugPrint('GameAudio music volume failed: $e\n$st');
      }
      return;
    }
    if (_score.stem != MusicStem.none && !muted && !_backgroundPaused) {
      unawaited(_realizeMusic(restart: true));
    }
  }

  static double _effectiveAmbienceVolume() {
    if (muted) return 0.0;
    final base = ambienceVolume.clamp(0.0, 1.0);
    return _encounterHot ? base * 0.50 : base;
  }

  static double _effectiveMusicVolume() {
    if (muted) return 0.0;
    final base = musicVolume.clamp(0.0, 1.0);
    return _encounterHot ? base * 0.58 : base;
  }

  static void _duckBackgroundBriefly() {
    debugDuckCount++;
    if (_playing == MusicStem.boss ||
        _playing == MusicStem.resolve ||
        _playing == MusicStem.down) {
      return;
    }
    final amb = _ambienceHandle;
    final mus = _musicHandle;
    if (!_ready || muted) return;
    if (amb == null && mus == null) return;
    try {
      final soloud = SoLoud.instance;
      final ambBase = _effectiveAmbienceVolume();
      if (amb != null) soloud.setVolume(amb, ambBase * 0.30);
      if (mus != null) soloud.setVolume(mus, _musicGain(_playing) * 0.28);
      Future<void>.delayed(const Duration(milliseconds: 820), () {
        if (muted) return;
        try {
          if (amb != null && _ambienceHandle == amb) {
            soloud.setVolume(amb, _effectiveAmbienceVolume());
          }
          if (mus != null && _musicHandle == mus) {
            soloud.setVolume(mus, _musicGain(_playing));
          }
        } catch (e, st) {
          if (kDebugMode) debugPrint('GameAudio duck restore failed: $e\n$st');
        }
      });
    } catch (e, st) {
      if (kDebugMode) debugPrint('GameAudio duck failed: $e\n$st');
    }
  }

  static void _hapticFor(String id) {
    debugHapticIds.add(id);
    switch (id) {
      case 'hit_blade':
      case 'hit_axe':
      case 'hit_blunt':
      case 'hit_dagger':
      case 'hit_fist':
      case 'hit_bow':
      case 'spell_fire':
      case 'spell_frost':
      case 'spell_holy':
      case 'spell_shadow':
      case 'spell_arcane':
      case 'spell_nature':
      case 'spell_lightning':
      case 'spell_demon':
      case 'spell_poison':
        _haptic(HapticFeedback.selectionClick, light: true);
      case 'kill':
      case 'crit':
      case 'flask':
      case 'level':
      case 'clear':
        _haptic(HapticFeedback.mediumImpact);
      case 'loot':
      case 'loot_rare':
      case 'unlock':
        _haptic(HapticFeedback.lightImpact, light: true);
      case 'loot_epic':
        _haptic(HapticFeedback.mediumImpact);
      case 'loot_legendary':
        _haptic(HapticFeedback.heavyImpact);
      case 'ui_tap':
      case 'ui_tab':
      case 'ui_confirm':
      case 'ui_back':
      case 'ui_deny':
        _haptic(HapticFeedback.selectionClick, light: true);
      case 'enemy_hit':
      case 'shield':
      case 'heal':
        _haptic(HapticFeedback.selectionClick, light: true);
      case 'low_hp':
        _haptic(HapticFeedback.mediumImpact);
      case 'hero_down':
      case 'boss_tell':
      case 'enrage':
        _haptic(HapticFeedback.mediumImpact);
      case 'wipe':
      case 'boss':
      case 'ascend':
        _haptic(HapticFeedback.heavyImpact);
      default:
        break;
    }
  }

  /// Headless unit tests grant rewards before a binding exists. Haptics
  /// need [ServicesBinding]; skip them instead of throwing.
  static bool get _hapticsReady {
    var ready = true;
    assert(() {
      try {
        ServicesBinding.instance;
      } on FlutterError {
        ready = false;
      }
      return true;
    }());
    return ready;
  }

  static bool coalesceLightHaptics = false;
  static DateTime? _lastLightHaptic;

  static void _haptic(Future<void> Function() pulse, {bool light = false}) {
    if (!hapticsEnabled || !_hapticsReady) return;
    if (light && coalesceLightHaptics) {
      final now = DateTime.now();
      final last = _lastLightHaptic;
      if (last != null &&
          now.difference(last) < const Duration(milliseconds: 200)) {
        return;
      }
      _lastLightHaptic = now;
    }
    pulse();
  }

  static void hit() => play('hit_blade');
  static void kill() => play('kill');
  static void crit() => play('crit');
  static void loot() => lootRarity(LootRarity.common);
  static void lootRarity(LootRarity rarity) =>
      play(AudioAssets.lootIdFor(rarity));
  static void gold() => play('gold');
  static void equip() => play('equip');
  static DateTime? _lastForgeUpAt;
  static int _forgeUpStreak = 0;

  /// Consecutive upgrade taps rise in pitch, then reset after a short pause.
  static void forgeUp() {
    if (muted) return;
    final now = _clock();
    final last = _lastForgeUpAt;
    if (last != null &&
        now.difference(last) < const Duration(milliseconds: 900)) {
      _forgeUpStreak = (_forgeUpStreak + 1).clamp(0, 7);
    } else {
      _forgeUpStreak = 0;
    }
    _lastForgeUpAt = now;
    debugPlayCount++;
    _hapticFor('forge_up');
    final speed = 1.0 + _forgeUpStreak * 0.07;
    _playLayer('forge_up', volumeMul: 1.0, pan: 0.0, speedMul: speed);
  }

  static void achievement() => play('achievement');
  static void ascend() => play('ascend');
  static void flask() => play('flask');
  static void levelUp() => play('level');
  static void wipe() => play('wipe');
  static void boss() => play('boss');

  /// Boss room just opened. Same sting as [boss], when the banner arms.
  static void bossIntro() => play('boss');
  static void clear() => play('clear');
  static void unlock() => play('unlock');
  static void ui() => uiTap();
  static void uiTap() => play('ui_tap');
  static void uiTab() => play('ui_tab');
  static void uiConfirm() => play('ui_confirm');
  static void uiBack() => play('ui_back');
  static void uiDeny() => play('ui_deny');
}

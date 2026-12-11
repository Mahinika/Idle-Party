import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'dart:math';

import 'package:idle_party/core/audio_assets.dart';
import 'package:idle_party/core/audio_variation_bank.dart';
import 'package:idle_party/core/combat_feel.dart';
import 'package:idle_party/core/game_audio.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/music_playlist.dart';
import 'package:idle_party/core/music_playback_plan.dart';
import 'package:idle_party/core/music_score.dart';
import 'package:idle_party/models/dungeon_def.dart';
import 'package:idle_party/models/enemy.dart';
import 'package:idle_party/models/loot.dart';
import 'package:idle_party/spatial/spatial_combat.dart';
import 'package:idle_party/spatial/tile_map.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('audio asset catalog files exist', () {
    for (final path in AudioAssets.allCatalogPaths) {
      expect(File(path).existsSync(), isTrue, reason: path);
    }
  });

  test('hit families ship mix variants', () {
    for (final id in <String>[
      'hit_blade',
      'hit_axe',
      'hit_blunt',
      'hit_dagger',
      'hit_fist',
    ]) {
      final variants = AudioAssets.sfxVariants[id]!;
      expect(variants, hasLength(6), reason: id);
    }
    expect(AudioAssets.sfxVariants['hit_bow'], hasLength(4));
    expect(AudioAssets.sfxVariants.containsKey('hit'), isFalse);
  });

  test('spells skip material layer policy in CombatFeel wiring', () {
    // Physical uses swish; spells do not — GameAudio also skips mat_* on spells.
    expect(CombatFeel.swishIdFor('hit_blade'), 'swish_melee');
    expect(CombatFeel.swishIdFor('spell_fire'), 'swish_bow');
  });

  test('spell families ship six mix variants', () {
    for (final id in AudioAssets.spellFeelIds) {
      final variants = AudioAssets.sfxVariants[id]!;
      expect(variants, hasLength(6), reason: id);
    }
  });

  test('variation catalog covers every sfx play id', () {
    for (final id in AudioAssets.sfxVariants.keys) {
      expect(AudioVariationCatalog.banks.containsKey(id), isTrue, reason: id);
      expect(
        AudioVariationCatalog.banks[id]!.variations,
        isNotEmpty,
        reason: id,
      );
    }
  });

  test('AudioVariationBank pick respects heavy bias', () {
    final bank = AudioVariationBank([
      AudioVariation(id: 'a', path: 'p/a.wav', weight: 1.0),
      AudioVariation(id: 'b', path: 'p/b.wav', weight: 1.0),
      AudioVariation(id: 'c', path: 'p/c.wav', weight: 1.0),
      AudioVariation(id: 'd', path: 'p/d.wav', weight: 1.0),
      AudioVariation(id: 'e', path: 'p/e.wav', weight: 1.0),
      AudioVariation(id: 'f', path: 'p/f.wav', weight: 1.0),
    ]);
    final rng = Random(42);
    var heavyLast = 0;
    var normalLast = 0;
    for (var i = 0; i < 200; i++) {
      if (bank.pick(rng, heavy: true).id == 'f') heavyLast++;
      if (bank.pick(Random(i), heavy: false).id == 'f') normalLast++;
    }
    expect(heavyLast, greaterThan(normalLast));
  });

  test('swish and material layer assets exist', () {
    for (final id in <String>[
      'swish_melee',
      'swish_bow',
      'mat_flesh',
      'mat_bone',
      'mat_wet',
      'mat_stone',
    ]) {
      expect(AudioAssets.sfxVariants.containsKey(id), isTrue, reason: id);
    }
  });

  test('CombatFeel distance gain falls off with range', () {
    expect(CombatFeel.distanceGain(0), closeTo(1.0, 0.01));
    expect(CombatFeel.distanceGain(8), lessThan(0.6));
    expect(CombatFeel.distanceGain(40), closeTo(0.28, 0.01));
  });

  test('CombatFeel maps archetypes to materials', () {
    expect(
      CombatFeel.materialFor(EnemyArchetype.swarm),
      CombatHitMaterial.wet,
    );
    expect(
      CombatFeel.materialFor(EnemyArchetype.glass),
      CombatHitMaterial.bone,
    );
    expect(
      CombatFeel.materialFor(EnemyArchetype.tank),
      CombatHitMaterial.stone,
    );
  });

  test('mute blocks GameAudio play counting', () {
    GameAudio.debugReset();
    GameAudio.muted = true;
    GameAudio.hit();
    GameAudio.ui();
    expect(GameAudio.debugPlayCount, 0);

    GameAudio.muted = false;
    GameAudio.ui();
    expect(GameAudio.debugPlayCount, 1);
  });

  test('SFX warm flag starts false until remaining assets load', () {
    GameAudio.debugReset();
    expect(GameAudio.sfxReady, isFalse);
  });

  test('combat feel SFX is rate-limited per id', () {
    GameAudio.debugReset();
    GameAudio.muted = false;
    for (var i = 0; i < 20; i++) {
      GameAudio.play('hit_blade');
    }
    expect(GameAudio.debugPlayCount, 1);

    GameAudio.debugReset();
    GameAudio.play('spell_fire');
    expect(GameAudio.debugPlayCount, 1);

    for (var i = 0; i < 10; i++) {
      GameAudio.play('spell_fire');
    }
    expect(GameAudio.debugPlayCount, 1);
  });

  test('combat window caps overlapping feel clips', () {
    GameAudio.debugReset();
    GameAudio.muted = false;
    GameAudio.play('hit_blade');
    expect(GameAudio.debugPlayCount, 1);
    // Same family gap blocks a second melee immediately.
    GameAudio.play('hit_axe');
    expect(GameAudio.debugPlayCount, 1);
  });

  test('encounter hot lowers music headroom for impacts', () {
    GameAudio.debugReset();
    GameAudio.musicVolume = 0.40;
    GameAudio.debugSetEncounterHot(false);
    expect(GameAudio.debugEffectiveMusicVolume(), closeTo(0.40, 0.001));
    GameAudio.debugSetEncounterHot(true);
    expect(GameAudio.debugEffectiveMusicVolume(), closeTo(0.40 * 0.58, 0.001));
  });

  test('crit, kill, and heal duck the fight bed briefly', () {
    GameAudio.debugReset();
    GameAudio.muted = false;
    GameAudio.crit();
    GameAudio.kill();
    GameAudio.playCue('heal');
    expect(GameAudio.debugDuckCount, 3);
  });

  test('low hp warning cue is wired', () {
    expect(AudioAssets.bodyCueIds, contains('low_hp'));
    expect(
      File(AudioAssets.sfxVariants['low_hp']!.single).existsSync(),
      isTrue,
    );
    expect(
      AudioVariationCatalog.banks.containsKey('low_hp'),
      isTrue,
    );
  });

  test('a kill and a crit still speak after a swing', () {
    GameAudio.debugReset();
    GameAudio.muted = false;
    final t = DateTime.utc(2026, 11, 9, 12);
    GameAudio.debugNow = t;
    GameAudio.play('hit_blade');
    GameAudio.play('kill');
    GameAudio.play('crit');
    expect(GameAudio.debugPlayCount, 3);
  });

  test('two hits 200ms apart both play and a third inside the window does not', () {
    GameAudio.debugReset();
    GameAudio.muted = false;
    final t = DateTime.utc(2026, 11, 9, 12);
    GameAudio.debugNow = t;
    GameAudio.play('hit_blade');
    GameAudio.debugNow = t.add(const Duration(milliseconds: 200));
    GameAudio.play('hit_bow');
    expect(GameAudio.debugPlayCount, 2);

    GameAudio.debugReset();
    GameAudio.debugNow = t;
    GameAudio.play('hit_blade');
    GameAudio.play('spell_fire');
    GameAudio.play('hit_bow');
    expect(GameAudio.debugPlayCount, 2);
  });

  test('ui and rare loot ask for a haptic', () {
    GameAudio.debugReset();
    GameAudio.muted = false;
    GameAudio.hapticsEnabled = false;
    GameAudio.play('ui_confirm');
    GameAudio.play('loot_legendary');
    expect(GameAudio.debugHapticIds, containsAll(['ui_confirm', 'loot_legendary']));
  });

  test('loot SFX is rate-limited (~1.2s)', () {
    GameAudio.debugReset();
    GameAudio.muted = false;
    GameAudio.loot();
    GameAudio.loot();
    expect(GameAudio.debugPlayCount, 1);
  });

  test('unlock SFX is rate-limited (~2s)', () {
    GameAudio.debugReset();
    GameAudio.muted = false;
    GameAudio.unlock();
    GameAudio.unlock();
    expect(GameAudio.debugPlayCount, 1);
  });

  test('ui SFX is debounced (~80ms) but not combat-limited', () {
    GameAudio.debugReset();
    GameAudio.muted = false;
    for (var i = 0; i < 5; i++) {
      GameAudio.ui();
    }
    expect(GameAudio.debugPlayCount, 1);
  });

  test('combatHitId maps weapons and spell schools', () {
    expect(
      AudioAssets.combatHitId(weaponType: WeaponType.sword),
      'hit_blade',
    );
    expect(AudioAssets.combatHitId(weaponType: WeaponType.axe), 'hit_axe');
    expect(AudioAssets.combatHitId(weaponType: WeaponType.mace), 'hit_blunt');
    expect(
      AudioAssets.combatHitId(weaponType: WeaponType.dagger),
      'hit_dagger',
    );
    expect(AudioAssets.combatHitId(weaponType: WeaponType.fist), 'hit_fist');
    expect(AudioAssets.combatHitId(weaponType: WeaponType.bow), 'hit_bow');
    expect(
      AudioAssets.combatHitId(style: SpellBoltStyle.fire),
      'spell_fire',
    );
    expect(
      AudioAssets.combatHitId(style: SpellBoltStyle.frost),
      'spell_frost',
    );
    expect(
      AudioAssets.combatHitId(style: SpellBoltStyle.lightning),
      'spell_lightning',
    );
    expect(
      AudioAssets.combatHitId(style: SpellBoltStyle.demon),
      'spell_demon',
    );
    expect(
      AudioAssets.combatHitId(style: SpellBoltStyle.poison),
      'spell_poison',
    );
    expect(
      AudioAssets.combatHitId(style: SpellBoltStyle.arrow),
      'hit_bow',
    );
  });

  test('setMuted does not restart background when mute flag is unchanged', () {
    GameAudio.debugReset();
    GameAudio.muted = false;
    // Same value as current — must not force-restart (was restarting music
    // on every UI button via _syncDevicePrefs → setMuted(false)).
    GameAudio.setMuted(false);
    expect(GameAudio.muted, isFalse);
    expect(GameAudio.debugBackgroundStartCount, 0);

    GameAudio.setMuted(true);
    expect(GameAudio.muted, isTrue);
    // Stop path only — no start while muted / engine may be offline in tests.
    expect(GameAudio.debugBackgroundStartCount, 0);

    GameAudio.setMuted(true);
    expect(GameAudio.debugBackgroundStartCount, 0);
  });

  test('sfx, ambience, and music volumes round-trip in save JSON', () {
    final state = GameLogic.createInitialState(now: DateTime(2026, 8, 30))
        .copyWith(
          sfxVolume: 0.35,
          ambienceVolume: 0.15,
          musicVolume: 0.65,
          soundMuted: false,
        );
    final decoded = GameLogic.stateFromJson(state.toJson());
    expect(decoded.sfxVolume, closeTo(0.35, 0.001));
    expect(decoded.ambienceVolume, closeTo(0.15, 0.001));
    expect(decoded.musicVolume, closeTo(0.65, 0.001));
    expect(decoded.soundMuted, isFalse);
  });

  test('every cave has a mood bed and the folder stays under 25 MB', () {
    expect(AudioAssets.moodForDungeon('sandy'), ZoneMood.warm);
    expect(AudioAssets.moodForDungeon('goblin'), ZoneMood.warm);
    expect(AudioAssets.moodForDungeon('king'), ZoneMood.dark);
    expect(
      AudioAssets.moodForDungeon('tide'),
      isNot(AudioAssets.moodForDungeon('fen')),
    );
    for (final dungeon in DungeonCatalog.all) {
      final mood = AudioAssets.moodForDungeon(dungeon.id);
      expect(
        AudioAssets.allCatalogPaths,
        contains(AudioAssets.dungeonMusic(mood)),
        reason: dungeon.id,
      );
      expect(
        File(AudioAssets.dungeonMusic(mood)).existsSync(),
        isTrue,
        reason: dungeon.id,
      );
      expect(
        File(AudioAssets.dungeonAmbience(mood)).existsSync(),
        isTrue,
        reason: dungeon.id,
      );
    }
    var bytes = 0;
    for (final entity in Directory('assets/custom/audio').listSync(recursive: true)) {
      if (entity is File) bytes += entity.lengthSync();
    }
    expect(bytes, lessThan(AudioAssets.maxCatalogBytes));
  });

  test('a bank never plays the same take twice in a row', () {
    final bank = AudioVariationBank([
      AudioVariation(id: 'a', path: 'p/a.wav'),
      AudioVariation(id: 'b', path: 'p/b.wav'),
      AudioVariation(id: 'c', path: 'p/c.wav'),
    ]);
    final rng = Random(7);
    var previous = '';
    for (var i = 0; i < 40; i++) {
      final id = bank.pick(rng).id;
      expect(id, isNot(previous));
      previous = id;
    }
  });

  test('launch ids cover bows and spells and skip plain weapons', () {
    expect(AudioAssets.launchIdFor(SpellBoltStyle.arrow), 'bow_release');
    expect(AudioAssets.launchIdFor(SpellBoltStyle.fire), 'cast_fire');
    expect(AudioAssets.launchIdFor(SpellBoltStyle.frost), 'cast_frost');
    expect(AudioAssets.launchIdFor(SpellBoltStyle.weapon), isNull);
    expect(AudioAssets.sfxVariants['bow_release'], hasLength(4));
    for (final id in AudioAssets.launchIds) {
      expect(AudioAssets.sfxVariants.containsKey(id), isTrue, reason: id);
      expect(File(AudioAssets.sfxVariants[id]!.first).existsSync(), isTrue);
    }
  });

  test('a hero arrow and spell queue a launch; enemies stay quiet', () {
    final state = GameLogic.createInitialState(now: DateTime(2026, 10, 4));
    final world = _quietWorld();
    SpatialCombat.addProjectile(
      world,
      SpatialProjectile(
        x: 2,
        y: 2,
        vx: 3,
        vy: 0,
        damage: 4,
        team: SpatialTeam.hero,
        style: SpellBoltStyle.arrow,
      ),
    );
    final shot = SpatialCombat.step(world, state, dt: 0.05);
    expect(shot.feelLaunches, <String>['bow_release']);

    final magic = _quietWorld();
    SpatialCombat.addProjectile(
      magic,
      SpatialProjectile(
        x: 2,
        y: 2,
        vx: 3,
        vy: 0,
        damage: 4,
        team: SpatialTeam.hero,
        style: SpellBoltStyle.fire,
        delay: 0.2,
      ),
    );
    final waiting = SpatialCombat.step(magic, state, dt: 0.05);
    expect(waiting.feelLaunches, isEmpty);
    SpatialStepResult? heard;
    for (var i = 0; i < 8; i++) {
      heard = SpatialCombat.step(magic, state, dt: 0.05);
      if (heard.feelLaunches.isNotEmpty) break;
    }
    expect(heard!.feelLaunches, <String>['cast_fire']);

    final enemy = _quietWorld();
    SpatialCombat.addProjectile(
      enemy,
      SpatialProjectile(
        x: 2,
        y: 2,
        vx: -1,
        vy: 0,
        damage: 4,
        team: SpatialTeam.enemy,
        style: SpellBoltStyle.arrow,
      ),
    );
    expect(
      SpatialCombat.step(enemy, state, dt: 0.05).feelLaunches,
      isEmpty,
    );

    final offline = _quietWorld(afk: true);
    SpatialCombat.addProjectile(
      offline,
      SpatialProjectile(
        x: 2,
        y: 2,
        vx: 3,
        vy: 0,
        damage: 4,
        team: SpatialTeam.hero,
        style: SpellBoltStyle.frost,
      ),
    );
    expect(
      SpatialCombat.step(offline, state, dt: 0.05).feelLaunches,
      isEmpty,
    );
  });

  test('playlist never repeats a song and prefers the least played', () {
    final playlist = MusicPlaylist();
    final rng = Random(3);
    const tracks = <String>['a', 'b', 'c'];
    final seen = <String>[
      for (var i = 0; i < 12; i++) playlist.pick('hub', tracks, rng),
    ];
    for (var i = 1; i < seen.length; i++) {
      expect(seen[i], isNot(seen[i - 1]));
    }
    final counts = <String, int>{};
    for (final id in seen) {
      counts[id] = (counts[id] ?? 0) + 1;
    }
    expect(counts.length, 3);
    final values = counts.values.toList()..sort();
    expect(values.last - values.first, lessThanOrEqualTo(1));
  });

  test('bed length comes from the song when the score is told', () {
    final score = MusicScore();
    final start = DateTime(2026, 10, 4);
    score.setPlace(MusicPlace.hub, start);
    score.setBedLimit(const Duration(seconds: 5));
    expect(score.tick(start.add(const Duration(seconds: 4))), isFalse);
    expect(score.tick(start.add(const Duration(seconds: 5))), isTrue);
    expect(score.cue, MusicCue.bed);
    expect(score.stem, MusicStem.hub);
  });

  test('attribution names every shipped audio file', () {
    final note = File(
      'assets/custom/audio/ATTRIBUTION.md',
    ).readAsStringSync();
    final mentioned = RegExp(
      r'`((?:sfx|music|ambience)/[^`]+)`',
    ).allMatches(note).map((m) => 'assets/custom/audio/${m.group(1)}').toSet();
    final onDisk = <String>{};
    for (final entity in Directory(
      'assets/custom/audio',
    ).listSync(recursive: true)) {
      if (entity is! File) continue;
      final path = entity.path.replaceAll('\\', '/');
      if (!path.endsWith('.ogg') && !path.endsWith('.mp3')) continue;
      onDisk.add(path.substring(path.indexOf('assets/custom/audio/')));
    }
    expect(mentioned, onDisk);
  });

  test('offline fights stay silent and a live step drains cues', () {
    final world = _quietWorld();
    combatNoteAudioCue(world, 'enemy_hit');
    expect(world.pendingAudioCues, <String>['enemy_hit']);
    final state = GameLogic.createInitialState(now: DateTime(2026, 9, 29));
    final result = SpatialCombat.step(world, state, dt: 0.05);
    expect(world.pendingAudioCues, isEmpty);
    expect(result.audioCues, <String>['enemy_hit']);

    final offline = _quietWorld(afk: true);
    combatNoteAudioCue(offline, 'boss_tell');
    expect(offline.pendingAudioCues, isEmpty);
    final silent = SpatialCombat.step(offline, state, dt: 0.05);
    expect(silent.audioCues, isEmpty);
  });

  test('music playback plan marks missing handle as out of sync', () {
    final score = MusicScore();
    score.setPlace(MusicPlace.hub, DateTime.utc(2026, 11, 24));
    expect(
      MusicPlaybackPlan.musicMatches(
        score: score,
        playing: MusicStem.hub,
        musicHandleLive: false,
        audibleMood: ZoneMood.warm,
        muted: false,
        musicVolume: GameAudio.musicVolume,
      ),
      isFalse,
    );
  });

  test('new save defaults raise music and sfx', () {
    final state = GameLogic.createInitialState(now: DateTime(2026, 9, 10));
    expect(state.sfxVolume, closeTo(kNewInstallSfxVolume, 0.001));
    expect(state.sfxVolume, greaterThan(kLegacySfxVolume));
    expect(state.ambienceVolume, closeTo(0.20, 0.001));
    expect(state.musicVolume, closeTo(kNewInstallMusicVolume, 0.001));
    expect(state.musicVolume, greaterThan(kLegacyMusicVolume));
  });

  test('a saved volume stays, and a missing key keeps the old default', () {
    final fresh = GameLogic.createInitialState(now: DateTime(2026, 9, 10));
    final kept = fresh.copyWith(sfxVolume: 0.45, musicVolume: 0.22);
    final round = GameLogic.stateFromJson(kept.toJson());
    expect(round.sfxVolume, closeTo(0.45, 0.001));
    expect(round.musicVolume, closeTo(0.22, 0.001));

    final legacy = Map<String, dynamic>.from(fresh.toJson())
      ..remove('sfxVolume')
      ..remove('musicVolume');
    final loaded = GameLogic.stateFromJson(legacy);
    expect(loaded.sfxVolume, closeTo(kLegacySfxVolume, 0.001));
    expect(loaded.musicVolume, closeTo(kLegacyMusicVolume, 0.001));
    expect(loaded.gold, fresh.gold);
    expect(loaded.partyName, fresh.partyName);
  });
}

SpatialWorld _quietWorld({bool afk = false}) {
  const cols = 8;
  const rows = 8;
  final tiles = List<TileKind>.filled(cols * rows, TileKind.floor);
  return SpatialWorld(
    map: TileMap(
      cols: cols,
      rows: rows,
      tiles: tiles,
      spawnPoints: const [(2, 2)],
      exitPoint: (5, 5),
      enemySpawns: const [(6, 2)],
    ),
    heroes: [
      SpatialActor(
        id: 'h',
        name: 'h',
        team: SpatialTeam.hero,
        x: 2,
        y: 2,
        hp: 100,
        maxHp: 100,
        attack: 10,
        defense: 5,
        moveSpeed: 2,
        attackRange: 1.2,
        attackCooldown: 1,
      ),
    ],
    enemies: <SpatialActor>[],
    projectiles: <SpatialProjectile>[],
    groundLoot: <GroundLoot>[],
    pets: <SpatialActor>[],
    isTreasure: false,
    afkAssist: afk,
  );
}

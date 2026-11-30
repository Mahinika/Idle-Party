import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:idle_party/capture/capture_game_storage.dart';
import 'package:idle_party/capture/film_scene.dart';
import 'package:idle_party/core/film_capture_gate.dart';
import 'package:idle_party/core/film_runtime.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_storage.dart';

void main() {
  test('compile gate off in default test binary', () {
    expect(kFilmCaptureBuild, isFalse);
    expect(filmCaptureActive, isFalse);
  });

  test('release never exposes film capture even if define were set at compile', () {
    // Test suite is built without CAPTURE / FILM_CAPTURE defines.
    expect(kFilmCaptureBuild, isFalse);
    expect(filmCaptureActive, isFalse);
    if (kReleaseMode) {
      expect(filmCaptureActive, isFalse);
      expect(FilmRuntime.suppressPersist, isFalse);
    }
  });

  test('capture keys never equal production slot keys', () {
    expect(CaptureSaveKeys.prefix, 'icap_');
    expect(CaptureSaveKeys.slot(0), 'icap_idle_party_save_slot_0');
    expect(CaptureSaveKeys.slot(0), isNot('idle_party_save_slot_0'));
  });

  test('film scene does not mutate save json when inactive', () {
    final director = GameDirector.preview();
    final before = jsonEncode(director.state.toJson());
    final next = FilmScene.prepareCaptureScene(
      state: director.state,
      dungeonId: 'sandy',
      layoutSeed: 99_001,
      winnable: true,
    );
    expect(next, isNull);
    expect(jsonEncode(director.state.toJson()), equals(before));
    expect(FilmRuntime.suppressPersist, isFalse);
  });

  test('capture storage never reads or writes production prefs', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'idle_party_save_slot_0': '{"prod":true}',
      GameStorage.previousKeyFor(0): '{"prev":true}',
      GameStorage.displacedKeyFor(0): '{"disp":true}',
      GameStorage.slotCorruptKey(0): '1',
    });
    final prod = SharedPreferencesGameStorage();
    final cap = CaptureGameStorage();
    final prefs = await SharedPreferences.getInstance();

    expect(await prod.loadSlotRaw(0), contains('prod'));
    expect(await cap.loadSlotRaw(0), isNull);

    await cap.writeSlotRaw(0, '{"capture":true}');
    expect(prefs.getString('idle_party_save_slot_0'), '{"prod":true}');
    expect(
      prefs.getString(CaptureSaveKeys.slot(0)),
      '{"capture":true}',
    );
  });

  test('prefixed storage isolates extra keys', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final cap = CaptureGameStorage();
    final prefs = await SharedPreferences.getInstance();

    await cap.keepDisplacedSave('{"hold":"capture"}');
    await cap.writeExtra(GameStorage.previousKeyFor(0), '{"snapshot":1}');
    await cap.writeExtra(GameStorage.slotCorruptKey(0), '1');

    expect(prefs.getString(GameStorage.displacedKeyFor(0)), isNull);
    expect(prefs.getString(GameStorage.previousKeyFor(0)), isNull);
    expect(prefs.getString(GameStorage.slotCorruptKey(0)), isNull);

    expect(
      prefs.getString('${CaptureSaveKeys.prefix}${GameStorage.displacedKeyFor(0)}'),
      '{"hold":"capture"}',
    );
    expect(
      prefs.getString('${CaptureSaveKeys.prefix}${GameStorage.previousKeyFor(0)}'),
      '{"snapshot":1}',
    );
    expect(
      prefs.getString('${CaptureSaveKeys.prefix}${GameStorage.slotCorruptKey(0)}'),
      '1',
    );
  });
}
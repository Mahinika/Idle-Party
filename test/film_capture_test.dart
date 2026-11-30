import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:idle_party/capture/capture_game_storage.dart';
import 'package:idle_party/capture/film_capture_build.dart';
import 'package:idle_party/capture/film_mode_session.dart';
import 'package:idle_party/capture/film_scene.dart';
import 'package:idle_party/core/game_director.dart';

void main() {
  test('film capture is off without FILM_CAPTURE define', () {
    expect(kFilmCaptureBuild, isFalse);
    expect(filmCaptureActive, isFalse);
  });

  test('release mode never enables film capture', () {
    if (kReleaseMode) {
      expect(filmCaptureActive, isFalse);
    }
  });

  test('capture storage keys never equal production keys', () {
    expect(CaptureSaveKeys.prefix, isNotEmpty);
    expect(CaptureSaveKeys.slot(0), startsWith(CaptureSaveKeys.prefix));
    expect(
      CaptureSaveKeys.slot(0),
      isNot('idle_party_save_slot_0'),
    );
  });

  test('film scene does not mutate save json when inactive', () {
    final director = GameDirector.preview();
    final before = jsonEncode(director.state.toJson());
    final next = FilmScene.prepareCaptureScene(
      state: director.state,
      dungeonId: 'sandy',
      layoutSeed: 99_001,
    );
    expect(jsonEncode(next.toJson()), equals(before));
    expect(FilmPersistGate.suppress, isFalse);
  });

  test('capture prefs use isolated prefix only', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'idle_party_save_slot_0': '{"v":1}',
      CaptureSaveKeys.slot(0): '{"capture":true}',
    });
    final prod = SharedPreferencesGameStorage();
    final cap = CaptureGameStorage();
    final prodRaw = await prod.loadSlotRaw(0);
    final capRaw = await cap.loadSlotRaw(0);
    expect(prodRaw, contains('"v":1'));
    expect(capRaw, contains('capture'));
  });
}
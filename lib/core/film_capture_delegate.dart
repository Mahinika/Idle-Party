import 'package:flutter/widgets.dart';

import 'game_director.dart';
import 'game_state.dart';
import 'game_storage.dart';
import 'film_capture_gate.dart';

/// Capture-only behavior registered from [main_capture.dart]. Prod keeps null.
abstract final class FilmCaptureDelegate {
  static void Function()? installBootstrap;
  static GameStorage Function()? storageFactory;
  static GameState? Function({
    required GameState state,
    required String dungeonId,
    int? layoutSeed,
    required bool winnable,
    int? heroLevel,
  })?
  buildBossScene;
  static void Function(GameDirector)? onDirectorCreated;
  static Future<void> Function()? stopHttp;
  static Widget Function(GameDirector director)? buildSettingsSection;

  static void runBootstrap() {
    if (!filmCaptureActive) return;
    installBootstrap?.call();
  }

  static void onCreate(GameDirector director) {
    if (!filmCaptureActive) return;
    onDirectorCreated?.call(director);
  }

  static Future<void> stop() async {
    if (!filmCaptureActive) return;
    await stopHttp?.call();
  }

  static Widget? settingsSection(GameDirector director) {
    if (!filmCaptureActive) return null;
    return buildSettingsSection?.call(director);
  }
}

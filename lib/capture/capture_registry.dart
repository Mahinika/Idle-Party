import 'dart:async';

import '../core/app_analytics.dart';
import '../core/film_capture_delegate.dart';
import '../core/film_capture_gate.dart';
import 'capture_game_storage.dart';
import 'film_capture_http.dart';
import 'film_mode_panel.dart';
import 'film_scene.dart';

/// Wired once from [main_capture.dart] before `app.main()`.
void registerCaptureModule() {
  if (!filmCaptureActive) return;
  FilmCaptureDelegate.installBootstrap = _install;
  FilmCaptureDelegate.buildBossScene =
      ({
        required state,
        required dungeonId,
        layoutSeed,
        required winnable,
        heroLevel,
      }) => FilmScene.prepareCaptureScene(
        state: state,
        dungeonId: dungeonId,
        layoutSeed: layoutSeed,
        winnable: winnable,
        heroLevel: heroLevel,
      );
  FilmCaptureDelegate.buildSettingsSection = (director) =>
      FilmModePanel(director: director);
  FilmCaptureDelegate.runBootstrap();
}

void _install() {
  FilmCaptureDelegate.storageFactory = CaptureGameStorage.new;
  AppAnalytics.debugSkipRemote = true;
  FilmCaptureDelegate.onDirectorCreated = (director) {
    FilmCaptureHttp.bindDirector(director);
    unawaited(FilmCaptureHttp.ensureStarted());
  };
  FilmCaptureDelegate.stopHttp = FilmCaptureHttp.stop;
}

import 'dart:async';

import '../core/app_analytics.dart';
import '../core/game_director.dart';
import 'capture_game_storage.dart';
import 'film_capture_build.dart';
import 'film_capture_http.dart';
import 'film_mode_session.dart';

/// Registers capture-only services before `main.dart` boots the app.
void installCaptureHooks() {
  if (!filmCaptureActive) return;
  GameDirector.debugStorageFactory = CaptureGameStorage.new;
  debugFilmPersistSuppress = () => FilmPersistGate.suppress;
  AppAnalytics.debugSkipRemote = true;
  GameDirector.debugOnCreate = (director) {
    FilmCaptureHttp.bindDirector(director);
    unawaited(FilmCaptureHttp.ensureStarted());
  };
}
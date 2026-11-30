import '../core/game_director.dart';

/// Web and tests: no Dart [HttpServer]. Use the in-app panel or [WebClickBridge].
abstract final class FilmCaptureHttp {
  static void bindDirector(GameDirector director) {}

  static Future<void> ensureStarted() async {}

  static Future<void> stop() async {}
}
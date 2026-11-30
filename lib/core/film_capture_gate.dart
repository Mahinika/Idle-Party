import 'package:flutter/foundation.dart';

/// Compile-time gate (`--dart-define=CAPTURE=true` or `FILM_CAPTURE=true`).
/// Prod [main.dart] does not pass these defines; capture boots via
/// [main_capture.dart].
const bool kFilmCaptureBuild =
    bool.fromEnvironment('FILM_CAPTURE') ||
    bool.fromEnvironment('CAPTURE');

/// True when capture tooling may run (never on Play release).
bool get filmCaptureActive =>
    kFilmCaptureBuild && (kDebugMode || kProfileMode);
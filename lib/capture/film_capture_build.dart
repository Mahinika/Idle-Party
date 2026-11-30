import 'package:flutter/foundation.dart';

/// Compile-time gate. Pass either dart-define on Android `capture` or web robot:
/// `--dart-define=FILM_CAPTURE=true` or `--dart-define=CAPTURE=true`.
const bool kFilmCaptureBuild =
    bool.fromEnvironment('FILM_CAPTURE') ||
    bool.fromEnvironment('CAPTURE');

/// True when film/capture tooling may run. Never true on Play release builds
/// (no [kFilmCaptureBuild]) or in release mode.
bool get filmCaptureActive =>
    kFilmCaptureBuild && (kDebugMode || kProfileMode);
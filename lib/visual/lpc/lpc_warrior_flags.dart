import 'package:flutter/foundation.dart';

/// Debug-only LPC warrior paperdoll. Always false in release builds.
///
/// No Remote Config — QA enables via MORE → SETTINGS (debug) or
/// `--dart-define=LPC_WARRIOR_PAPERDOLL=true` in debug/profile builds.
abstract final class LpcWarriorPaperdollFlags {
  static const compileEnable = bool.fromEnvironment(
    'LPC_WARRIOR_PAPERDOLL',
    defaultValue: false,
  );

  static bool _debugSession = false;

  static bool get enabled {
    if (kReleaseMode) return false;
    return compileEnable || _debugSession;
  }

  static void setDebugSession(bool value) {
    assert(kDebugMode);
    _debugSession = value;
  }

  @visibleForTesting
  static void setDebugSessionForTest(bool value) => _debugSession = value;

  @visibleForTesting
  static void resetForTest() => _debugSession = false;
}
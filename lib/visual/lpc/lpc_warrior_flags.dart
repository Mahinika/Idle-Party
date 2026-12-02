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

  static final _LpcWarriorFlagNotifier _notifier = _LpcWarriorFlagNotifier();

  /// Rebuild dolls and merge fight art when the debug toggle changes.
  static Listenable get listenable => _notifier;

  static bool get enabled {
    if (kReleaseMode) return false;
    return compileEnable || _debugSession;
  }

  static void setDebugSession(bool value) {
    assert(kDebugMode);
    if (_debugSession == value) return;
    _debugSession = value;
    _notifier.touch();
  }

  @visibleForTesting
  static void setDebugSessionForTest(bool value) {
    _debugSession = value;
    _notifier.touch();
  }

  @visibleForTesting
  static void resetForTest() {
    _debugSession = false;
    _notifier.touch();
  }
}

final class _LpcWarriorFlagNotifier extends ChangeNotifier {
  void touch() => notifyListeners();
}
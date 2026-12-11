import 'package:flutter/foundation.dart';

/// LPC hero fight / debug paperdoll flags. [fightEnabled] is always true in
/// release builds. Debug/profile builds use the dart-define, the DEV toggle,
/// or Remote Config `lpc_heroes_enabled`. [enabled] (GEAR/hub dolls) stays
/// debug-only and false in release; GEAR dolls stay on the cutout skeleton.
///
/// QA in debug: MORE → SETTINGS (DEV: LPC WARRIOR PAPERDOLL) or
/// `--dart-define=LPC_WARRIOR_PAPERDOLL=true`.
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

  static bool _remote = false;

  /// Remote Config `lpc_heroes_enabled`. Turns LPC heroes on in dungeon
  /// fights in debug/profile builds. Release fights are always LPC when the
  /// hero has shipped frames. GEAR and hub dolls keep the cutout skeleton.
  static void setRemote(bool value) {
    if (_remote == value) return;
    _remote = value;
    _notifier.touch();
  }

  /// LPC heroes in fights. Release builds are always on; otherwise debug
  /// toggle, dart-define, or Remote Config.
  static bool get fightEnabled {
    if (kReleaseMode) return true;
    return enabled || _remote;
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
    _remote = false;
    _notifier.touch();
  }
}

final class _LpcWarriorFlagNotifier extends ChangeNotifier {
  void touch() => notifyListeners();
}

@Deprecated('Use LpcWarriorPaperdollFlags')
typedef LpcHeroPaperdollFlags = LpcWarriorPaperdollFlags;
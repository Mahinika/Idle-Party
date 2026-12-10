import 'package:flutter/foundation.dart';

/// LPC hero fight / debug paperdoll flags. [enabled] (GEAR/hub dolls) is
/// debug-only and false in release; [fightEnabled] also follows Remote Config
/// `lpc_heroes_enabled`. GEAR dolls stay on the cutout skeleton.
///
/// QA enables via MORE → SETTINGS (debug) or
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

  static bool _remote = false;

  /// Remote Config `lpc_heroes_enabled`. Turns LPC heroes on in dungeon
  /// fights only, in release too. GEAR and hub dolls keep the shipped art.
  static void setRemote(bool value) {
    if (_remote == value) return;
    _remote = value;
    _notifier.touch();
  }

  /// LPC heroes in fights: debug toggle, dart-define, or Remote Config.
  static bool get fightEnabled => enabled || _remote;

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
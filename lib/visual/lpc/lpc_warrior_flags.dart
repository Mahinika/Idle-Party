import 'package:flutter/foundation.dart';

/// LPC hero paperdoll flags for fights and menu dolls (GEAR, roster, pickers).
/// Release builds are always on when the hero has shipped LPC frames.
/// Debug/profile: dart-define, DEV toggle, or Remote Config `lpc_heroes_enabled`.
///
/// QA in debug: MORE → SETTINGS (DEV: LPC WARRIOR PAPERDOLL) or
/// `--dart-define=LPC_WARRIOR_PAPERDOLL=true`.
abstract final class LpcWarriorPaperdollFlags {
  static const compileEnable = bool.fromEnvironment(
    'LPC_WARRIOR_PAPERDOLL',
    defaultValue: false,
  );

  static bool _debugSession = false;
  static bool _remote = false;

  static final _LpcWarriorFlagNotifier _notifier = _LpcWarriorFlagNotifier();

  /// Rebuild dolls and merge fight art when the debug toggle changes.
  static Listenable get listenable => _notifier;

  /// Remote Config `lpc_heroes_enabled` (debug/profile fights and menu dolls).
  static void setRemote(bool value) {
    if (_remote == value) return;
    _remote = value;
    _notifier.touch();
  }

  static bool get _lpcHeroesOn {
    if (kReleaseMode) return true;
    return compileEnable || _debugSession || _remote;
  }

  /// Menu / GEAR dolls ([HeroDollSprite]).
  static bool get enabled => _lpcHeroesOn;

  /// Dungeon fights and menu dolls — same gate as [enabled].
  static bool get fightEnabled => _lpcHeroesOn;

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
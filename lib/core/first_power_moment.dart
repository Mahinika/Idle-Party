/// The first time the party gets stronger in a new game. Presentation only.
///
/// Before the first boss, a fresh party has every hero at Lv1. The first
/// floor clear that lifts any hero past Lv1 is the moment the game should
/// stop and say so: a longer freeze, a shake, the level sting and a banner
/// that pops in. It fires once per game without a save field, because the
/// condition (everyone was Lv1, no Ascend, no boss kill) can only be true
/// once.
abstract final class FirstPowerMoment {
  /// Fight freeze for the moment. Longer than the boss freeze (75 ms) so it
  /// reads as a beat, short enough not to feel like a hitch.
  static const double holdSeconds = 0.28;

  /// Banner life. Longer than a floor clear (2.8 s).
  static const double bannerSeconds = 4.0;

  /// Shake strength, between a kill (0.28) and a wipe (0.72).
  static const double shake = 0.55;

  /// Banner text, or null when this clear is not the first power moment.
  ///
  /// [levelsBefore] and [levelsAfter] are hero levels in the same order,
  /// [names] the shown names for [levelsAfter].
  static String? line({
    required List<int> levelsBefore,
    required List<int> levelsAfter,
    required List<String> names,
    required int ascensionLevel,
    required int bossVictories,
  }) {
    if (ascensionLevel > 0 || bossVictories > 0) return null;
    if (levelsBefore.isEmpty) return null;
    if (levelsBefore.any((l) => l > 1)) return null;
    var first = -1;
    var count = 0;
    for (var i = 0; i < levelsAfter.length; i++) {
      final before = i < levelsBefore.length ? levelsBefore[i] : 0;
      if (before <= 0) continue;
      if (levelsAfter[i] > before) {
        count++;
        if (first < 0) first = i;
      }
    }
    if (first < 0) return null;
    if (count > 1) return 'LEVEL UP! Party Lv ${levelsAfter[first]}';
    final name = first < names.length ? names[first].trim() : '';
    if (name.isEmpty) return 'LEVEL UP! Lv ${levelsAfter[first]}';
    return 'LEVEL UP! $name Lv ${levelsAfter[first]}';
  }

  /// HOME layout has no toast row over the cave fight. The banner still
  /// shows there, over the fight, while [power] is up.
  static bool homeShellShows({
    required bool hasToast,
    required bool inDungeon,
    required bool routerOpen,
    required bool power,
  }) {
    if (!hasToast) return false;
    if (!inDungeon || routerOpen) return true;
    return power;
  }

  /// Where the HOME-layout banner sits over the cave fight: under the
  /// coach card, above the party.
  static const double homeFightAlignY = -0.25;
}

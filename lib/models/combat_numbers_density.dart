/// How many routine combat gutter numbers to show (SETTINGS → DISPLAY).
enum CombatNumbersDensity {
  /// Every merged gutter hit and heal.
  all,

  /// Hide or soften tiny routine ticks; crits and big hits stay loud.
  fewer,

  /// No routine damage/heal gutters; DODGE / BLOCK / PARRY still show.
  off;

  String get settingsLabel => switch (this) {
    CombatNumbersDensity.all => 'Combat numbers: All',
    CombatNumbersDensity.fewer => 'Combat numbers: Fewer',
    CombatNumbersDensity.off => 'Combat numbers: Off',
  };

  String get settingsHint => switch (this) {
    CombatNumbersDensity.all => 'Every hit and heal in the side gutters',
    CombatNumbersDensity.fewer =>
        'Skip tiny ticks; crits and big hits stay large',
    CombatNumbersDensity.off =>
        'Side numbers off — DODGE, BLOCK, and PARRY stay on',
  };

  CombatNumbersDensity get next => switch (this) {
    CombatNumbersDensity.all => CombatNumbersDensity.fewer,
    CombatNumbersDensity.fewer => CombatNumbersDensity.off,
    CombatNumbersDensity.off => CombatNumbersDensity.all,
  };

  /// Old saves without the field keep today’s full gutters.
  static CombatNumbersDensity fromJson(Object? raw) {
    if (raw is String) {
      return switch (raw) {
        'fewer' => CombatNumbersDensity.fewer,
        'off' => CombatNumbersDensity.off,
        'all' => CombatNumbersDensity.all,
        _ => CombatNumbersDensity.all,
      };
    }
    return CombatNumbersDensity.all;
  }
}
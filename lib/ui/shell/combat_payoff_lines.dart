/// English payoff shout lines for mid-fight combat feel (floaters / banners).
abstract final class CombatPayoffLines {
  static const String overkill = 'OVERKILL';
  static const String triple = 'TRIPLE';
  static const String rampage = 'RAMPAGE';

  /// Seconds between kills to keep a fast-kill chain.
  static const double fastKillWindowSec = 3.5;

  /// One hit must deal at least this multiple of remaining HP to shout overkill.
  static const double overkillDamageMul = 2.0;

  /// Crit damage must reach this multiple of a typical non-crit hit to pause.
  static const double oversizedCritMul = 2.0;
}
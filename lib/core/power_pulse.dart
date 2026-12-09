import 'game_state.dart';
import 'party_power.dart';

/// One number for "how strong is the party right now", so the home screen can
/// show a short "STRONGER +N" line when it goes up (gear, level, TRAIN).
///
/// [PartyPower.score] covers gear, levels and meta. TRAIN and the other run
/// upgrades live in the run bonuses, so they are added here with rough weights.
abstract final class PowerPulse {
  static int strength(GameState s) =>
      PartyPower.score(s) +
      s.attackBonus * 12 +
      s.defenseBonus * 3 +
      s.vitalityBonus * 2 +
      s.attackSpeedBonus * 6 +
      s.critBonus * 6 +
      s.masteryBonus * 6;

  /// Gain worth a line. Tiny moves (rounding) stay quiet.
  static bool worthShowing(int before, int now) => now - before >= 2;
}

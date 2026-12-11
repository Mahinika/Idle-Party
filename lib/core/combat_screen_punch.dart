/// Very short camera punch when a hit clears the big-damage bar.
/// Presentation only; [GameDirector.pulseCombatShake] skips battery saver
/// and reduce-motion.
abstract final class CombatScreenPunch {
  /// Peak shake 0..1 (mapped to tiles in [dungeonCamShake]).
  static const double strength = 0.20;

  /// Throttle so a cleave or multi-target spell is one punch per beat.
  static const double cooldownSec = 0.12;
}
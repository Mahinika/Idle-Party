import '../models/vfx_quality.dart';
import 'boss_hit_stop.dart';

/// C1: a boss kill is an event. After the [BossHitStop] freeze the fight
/// runs in slow motion for a moment, the screen shakes, and gold rains
/// over the boss. Presentation only: kill gold, XP and drops are the same.
abstract final class BossFinale {
  /// Real seconds of slow motion after the kill.
  static const double slowSeconds = 0.9;

  /// Fight speed while slowed (0.3 = 30 %).
  static const double slowScale = 0.3;

  /// Camera shake on the kill.
  static const double shake = 0.9;

  /// Short shake when the boss name card appears.
  static const double introShake = 0.35;

  /// Gold coins that fall over the boss. Sparks, not loot.
  static const int coinCount = 12;

  /// Same gate as [BossHitStop]: no slow motion at 2× pace, under a debug
  /// speed-up, with several sim steps per frame, or with minimal VFX.
  static bool allow({
    required int pace,
    required double debugScale,
    required VfxQuality vfx,
    required int steps,
  }) => BossHitStop.allow(
    pace: pace,
    debugScale: debugScale,
    vfx: vfx,
    steps: steps,
  );

  /// Sim seconds to advance for [dt] real seconds while [slowLeft] real
  /// seconds of slow motion remain. Returns the new remainder too.
  static ({double simDt, double slowLeft}) slice(double dt, double slowLeft) {
    if (slowLeft <= 0) return (simDt: dt, slowLeft: 0);
    final slowPart = dt < slowLeft ? dt : slowLeft;
    final rest = dt - slowPart;
    return (simDt: slowPart * slowScale + rest, slowLeft: slowLeft - slowPart);
  }
}

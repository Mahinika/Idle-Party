import '../hero_anim_state.dart';
import 'lpc_warrior_catalog.dart';

abstract final class LpcWarriorAnim {
  /// Maps live fight animation to LPC sheet stem.
  static String stem({
    required HeroAnimPose pose,
    bool dodging = false,
    bool parrying = false,
  }) {
    if (pose.blocking) return 'block';
    if (dodging) return 'dodge';
    if (parrying) return 'parry';
    return switch (pose.kind) {
      HeroAnimKind.walk => 'walk',
      HeroAnimKind.attack => 'slash',
      HeroAnimKind.hit => 'hit',
      HeroAnimKind.death => 'death',
      HeroAnimKind.victory => 'victory',
      HeroAnimKind.cast => 'slash',
      HeroAnimKind.idle => 'idle',
    };
  }

  static int frameIndex(HeroAnimPose pose) =>
      pose.frame.clamp(0, LpcWarriorCatalog.framesPerAnim - 1);
}
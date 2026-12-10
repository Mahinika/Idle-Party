import '../body_family.dart';
import '../hero_anim_state.dart';
import 'lpc_frame_catalog.dart';

abstract final class LpcFightAnim {
  /// Maps live fight animation to prototype frame stem.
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
      HeroAnimKind.attack => 'attack',
      HeroAnimKind.hit => 'hurt',
      HeroAnimKind.death => 'death',
      HeroAnimKind.victory => 'idle',
      HeroAnimKind.cast => 'cast',
      HeroAnimKind.idle => 'idle',
    };
  }

  static int frameIndex(
    HeroAnimPose pose,
    String stem, {
    BodyFamily family = BodyFamily.warrior,
  }) {
    final count = LpcFrameCatalog.frameCount(stem, family: family);
    if (count <= 1) return 0;
    final p = pose.progress.clamp(0.0, 1.0);
    switch (stem) {
      case 'walk':
        return (p * count).floor().clamp(0, count - 1);
      case 'idle':
        return pose.frame.clamp(0, count - 1);
      case 'attack':
      case 'cast':
      case 'hurt':
      case 'death':
      case 'block':
      case 'dodge':
      case 'parry':
        return (p * count).floor().clamp(0, count - 1);
      default:
        return pose.frame.clamp(0, count - 1);
    }
  }
}
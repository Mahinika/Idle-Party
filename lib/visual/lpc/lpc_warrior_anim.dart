import '../body_family.dart';
import '../hero_anim_state.dart';
import 'lpc_fight_anim.dart';

export 'lpc_fight_anim.dart' show LpcFightAnim;

@Deprecated('Use LpcFightAnim')
abstract final class LpcWarriorAnim {
  static String stem({
    required HeroAnimPose pose,
    bool dodging = false,
    bool parrying = false,
  }) =>
      LpcFightAnim.stem(
        pose: pose,
        dodging: dodging,
        parrying: parrying,
      );

  static int frameIndex(
    HeroAnimPose pose,
    String stem, {
    BodyFamily family = BodyFamily.warrior,
  }) =>
      LpcFightAnim.frameIndex(pose, stem, family: family);
}
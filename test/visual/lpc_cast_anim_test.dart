import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/visual/body_family.dart';
import 'package:idle_party/visual/hero_anim_state.dart';
import 'package:idle_party/visual/lpc/lpc_fight_anim.dart';
import 'package:idle_party/visual/lpc/lpc_frame_catalog.dart';
import 'package:idle_party/visual/lpc/lpc_gear_tier.dart';

void main() {
  test('cast pose maps to the cast stem', () {
    const pose = HeroAnimPose(
      kind: HeroAnimKind.cast,
      frame: 0,
      progress: 0.5,
    );
    expect(LpcFightAnim.stem(pose: pose), 'cast');
  });

  test('hasCastClip matches shipped spellcast bodies', () {
    expect(LpcFrameCatalog.hasCastClip(BodyFamily.mage), isTrue);
    expect(LpcFrameCatalog.hasCastClip(BodyFamily.healer), isTrue);
    expect(LpcFrameCatalog.hasCastClip(BodyFamily.warrior), isFalse);
    expect(LpcFrameCatalog.hasCastClip(BodyFamily.rogue), isFalse);
  });

  test('mage cast tier frames alias spellcast attack composites', () {
    expect(
      LpcFrameCatalog.framePath(
        tier: LpcGearTier.none,
        stem: 'cast',
        frameIndex: 3,
        family: BodyFamily.mage,
      ),
      'assets/custom/char/mage/lpc/frames/none_attack_3.png',
    );
    expect(LpcFrameCatalog.frameCount('cast', family: BodyFamily.mage), 7);
  });
}
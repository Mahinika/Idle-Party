import 'dart:ui' as ui;

import '../../models/hero.dart';
import '../body_family.dart';
import '../character_visual_painter.dart';
import 'lpc_warrior_draw.dart';
import '../character_visual_pose.dart';
import '../hero_anim_state.dart';
import 'lpc_gear_layers.dart';
import 'lpc_layer_cache.dart';
import 'lpc_warrior_anim.dart';
import 'lpc_warrior_catalog.dart';
import 'lpc_warrior_tier.dart';

/// Draws one restyled LPC composite frame when debug flag is on.
abstract final class LpcWarriorPainter {
  static final ui.Paint _blit = ui.Paint()
    ..filterQuality = ui.FilterQuality.none
    ..isAntiAlias = false;

  /// Returns false when the frame PNG is missing → caller falls back to rig.
  static bool paint(
    ui.Canvas canvas,
    ui.Offset center,
    double size, {
    required CharacterVisualPose pose,
    required Map<String, ui.Image> images,
    required PartyHero hero,
    double alpha = 1,
    bool dodging = false,
    bool parrying = false,
  }) {
    final family = pose.bodyFamily;
    if (family == null || !LpcWarriorCatalog.drawsFamily(family)) return false;

    final stem = LpcWarriorAnim.stem(
      pose: pose.anim,
      dodging: dodging,
      parrying: parrying,
    );
    // Warrior, rogue, healer: the per-slot layer bake shows what the hero
    // wears. Until it is ready the tier composite frames draw (warrior,
    // mage); rogue and healer have none and keep the rig meanwhile.
    final layered = LpcGearLayers.supports(family)
        ? LpcLayerCache.frameForPose(hero, stem, pose.anim)
        : null;
    ui.Image? image = layered?.$1;
    if (image == null && LpcWarriorCatalog.supports(family)) {
      final frame = LpcWarriorAnim.frameIndex(pose.anim, stem, family: family);
      image =
          images[LpcWarriorCatalog.framePath(
            tier: LpcWarriorGearTierResolver.forHero(hero),
            stem: stem,
            frameIndex: frame,
            family: family,
          )];
    }
    if (image == null) return false;

    final span = LpcWarriorDraw.drawSpan(size);
    final dst = CharacterVisualPainter.alignedRect(center, span);
    final src =
        layered?.$2 ??
        ui.Rect.fromLTWH(
          0,
          0,
          LpcWarriorCatalog.frameWidth.toDouble(),
          LpcWarriorCatalog.frameHeight.toDouble(),
        );

    canvas.save();
    if (pose.flipX) {
      canvas.translate(dst.center.dx, dst.center.dy);
      canvas.scale(-1, 1);
      canvas.translate(-dst.center.dx, -dst.center.dy);
    }
    _blit.color = ui.Color.fromRGBO(255, 255, 255, alpha);
    _blit.blendMode = ui.BlendMode.srcOver;
    canvas.drawImageRect(image, src, dst, _blit);
    canvas.restore();
    return true;
  }

  /// Paths needed for one hero pose (dungeon cache slice).
  static Set<String> pathsForHero(PartyHero hero, HeroAnimPose anim) {
    if (!LpcWarriorCatalog.supportsHero(hero)) return const {};
    final tier = LpcWarriorGearTierResolver.forHero(hero);
    final stem = LpcWarriorAnim.stem(pose: anim);
    final family = BodyFamilyCatalog.familyFor(hero);
    final frame = LpcWarriorAnim.frameIndex(anim, stem, family: family);
    return {
      LpcWarriorCatalog.framePath(
        tier: tier,
        stem: stem,
        frameIndex: frame,
        family: family,
      ),
    };
  }
}

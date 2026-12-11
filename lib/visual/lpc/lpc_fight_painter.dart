import 'dart:ui' as ui;

import '../../models/hero.dart';
import '../body_family.dart';
import '../character_visual_painter.dart';
import '../character_visual_pose.dart';
import '../hero_anim_state.dart';
import 'lpc_fight_anim.dart';
import 'lpc_fight_draw.dart';
import 'lpc_frame_catalog.dart';
import 'lpc_gear_layers.dart';
import 'lpc_gear_tier.dart';
import 'lpc_layer_cache.dart';

/// Draws one LPC fight frame for any supported [BodyFamily].
///
/// Returns false when no frame is ready — caller falls back to the cutout rig.
abstract final class LpcFightPainter {
  static final ui.Paint _blit = ui.Paint()
    ..filterQuality = ui.FilterQuality.none
    ..isAntiAlias = false;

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
    final family = BodyFamilyCatalog.familyFor(hero);
    if (!LpcFrameCatalog.drawsFamily(family)) return false;
    if (pose.anim.kind == HeroAnimKind.cast &&
        !LpcFrameCatalog.hasCastClip(family)) {
      return false;
    }

    final stem = LpcFightAnim.stem(
      pose: pose.anim,
      dodging: dodging,
      parrying: parrying,
    );
    // Warrior, rogue, healer: per-slot layer bake when ready. Tier composites
    // for warrior and mage; other families keep the rig until art exists.
    final layered = LpcGearLayers.supports(family)
        ? LpcLayerCache.frameForPose(hero, stem, pose.anim)
        : null;
    ui.Image? image = layered?.$1;
    if (image == null && LpcFrameCatalog.hasTierFrames(family)) {
      final frame = LpcFightAnim.frameIndex(pose.anim, stem, family: family);
      image =
          images[LpcFrameCatalog.framePath(
            tier: LpcGearTierResolver.forHero(hero),
            stem: stem,
            frameIndex: frame,
            family: family,
          )];
    }
    if (image == null) return false;

    final span = LpcFightDraw.drawSpan(size);
    final dst = CharacterVisualPainter.alignedRect(center, span);
    final src =
        layered?.$2 ??
        ui.Rect.fromLTWH(
          0,
          0,
          LpcFrameCatalog.frameWidth.toDouble(),
          LpcFrameCatalog.frameHeight.toDouble(),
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
    if (!LpcFrameCatalog.supportsHero(hero)) return const {};
    final tier = LpcGearTierResolver.forHero(hero);
    final stem = LpcFightAnim.stem(pose: anim);
    final family = BodyFamilyCatalog.familyFor(hero);
    final frame = LpcFightAnim.frameIndex(anim, stem, family: family);
    return {
      LpcFrameCatalog.framePath(
        tier: tier,
        stem: stem,
        frameIndex: frame,
        family: family,
      ),
    };
  }
}
import 'dart:ui' as ui;

import '../../models/hero.dart';
import '../body_family.dart';
import '../character_visual_painter.dart';
import '../character_visual_pose.dart';
import '../hero_anim_state.dart';
import 'lpc_warrior_anim.dart';
import 'lpc_warrior_catalog.dart';
import 'lpc_warrior_tier.dart';

/// Composes LPC-layout warrior layers when debug flag is on.
abstract final class LpcWarriorPainter {
  static final ui.Paint _blit = ui.Paint()
    ..filterQuality = ui.FilterQuality.none
    ..isAntiAlias = false;

  /// Returns false when a required sheet is missing → caller falls back to rig.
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
    if (pose.bodyFamily != BodyFamily.warrior) return false;

    final tier = LpcWarriorGearTierResolver.forHero(hero);
    final anim = LpcWarriorAnim.stem(
      pose: pose.anim,
      dodging: dodging,
      parrying: parrying,
    );
    final frame = LpcWarriorAnim.frameIndex(pose.anim);

    for (final layer in LpcWarriorCatalog.layerOrder) {
      final path = LpcWarriorCatalog.sheetPath(
        tier: tier,
        layer: layer,
        anim: anim,
      );
      final sheet = images[path];
      if (sheet == null) {
        if (LpcWarriorCatalog.requiredLayers.contains(layer)) return false;
        continue;
      }
      if (!_drawFrame(
        canvas,
        center,
        size,
        sheet: sheet,
        frame: frame,
        flipX: pose.flipX,
        alpha: alpha,
        mask: layer == 'helmet_mask',
      )) {
        if (LpcWarriorCatalog.requiredLayers.contains(layer)) return false;
      }
    }
    return true;
  }

  static bool _drawFrame(
    ui.Canvas canvas,
    ui.Offset center,
    double size, {
    required ui.Image sheet,
    required int frame,
    required bool flipX,
    required double alpha,
    required bool mask,
  }) {
    final span = CharacterVisualPainter.pixelSpan(size);
    final dst = CharacterVisualPainter.alignedRect(center, span);
    final fw = LpcWarriorCatalog.frameWidth.toDouble();
    final fh = LpcWarriorCatalog.frameHeight.toDouble();
    final src = ui.Rect.fromLTWH(frame * fw, 0, fw, fh);
    if (src.right > sheet.width || fh > sheet.height) return false;

    canvas.save();
    if (flipX) {
      canvas.translate(dst.center.dx, dst.center.dy);
      canvas.scale(-1, 1);
      canvas.translate(-dst.center.dx, -dst.center.dy);
    }
    if (mask) {
      _blit.blendMode = ui.BlendMode.dstOut;
    } else {
      _blit.blendMode = ui.BlendMode.srcOver;
    }
    _blit.color = ui.Color.fromRGBO(255, 255, 255, alpha);
    canvas.drawImageRect(sheet, src, dst, _blit);
    _blit.blendMode = ui.BlendMode.srcOver;
    canvas.restore();
    return true;
  }

  /// Paths needed for one hero pose (dungeon cache slice).
  static Set<String> pathsForHero(PartyHero hero, HeroAnimPose anim) {
    final tier = LpcWarriorGearTierResolver.forHero(hero);
    final stem = LpcWarriorAnim.stem(pose: anim);
    return LpcWarriorCatalog.layerOrder
        .map(
          (layer) => LpcWarriorCatalog.sheetPath(
            tier: tier,
            layer: layer,
            anim: stem,
          ),
        )
        .toSet();
  }
}
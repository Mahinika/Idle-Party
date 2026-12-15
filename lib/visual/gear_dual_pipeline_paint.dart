import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../assets/custom_assets.dart';
import '../models/hero.dart';
import 'body_family.dart';
import 'lpc/lpc_gear_layers.dart';
import 'character_visual_pose.dart';
import 'hero_anim_state.dart';
import 'lpc/lpc_fight_body_art.dart';
import 'lpc/lpc_fight_painter.dart';
import 'lpc/lpc_frame_catalog.dart';
import 'lpc/lpc_layer_cache.dart';
import 'owned_gear_assets.dart';
import 'rig/hero_rig_library.dart';
import 'rig/hero_rig_painter.dart';

/// Loaded art for one [PartyHero] on both GEAR cutout and LPC fight paths.
final class GearDualPipelineArt {
  const GearDualPipelineArt({
    required this.rigBody,
    required this.rigOverlays,
    required this.lpcImages,
  });

  final ui.Image rigBody;
  final Map<String, ui.Image> rigOverlays;
  final Map<String, ui.Image> lpcImages;
}

/// Side-by-side cutout skeleton vs LPC fight frame (same idle pose and gear).
abstract final class GearDualPipelinePaint {
  static const idle = HeroAnimPose(kind: HeroAnimKind.idle, frame: 0);

  static Future<GearDualPipelineArt?> load(
    PartyHero hero, {
    required Future<ui.Image?> Function(String path, {int targetWidth}) decode,
    int targetWidth = 128,
  }) async {
    if (CustomAssets.hasUniqueHeroSprite(hero.specId)) return null;

    final bodyPath = BodyFamilyCatalog.assetFor(hero, HeroAnimKind.idle);
    final body = await decode(bodyPath, targetWidth: targetWidth);
    if (body == null) return null;

    await HeroRigLibrary.load(BodyFamilyCatalog.familyFor(hero));
    await HeroRigPainter.warmHero(hero);

    final pose = CharacterVisualPose.resolve(
      hero: hero,
      anim: idle,
      owned: true,
    );
    final rigOverlays = <String, ui.Image>{};
    final paths = <String>{
      if (pose.bodyTintAsset != null) pose.bodyTintAsset!,
      for (final layer in pose.layers)
        if (layer.ownedAsset != null) layer.ownedAsset!,
    };
    for (final path in paths) {
      final image = await decode(path, targetWidth: targetWidth);
      if (image != null) {
        rigOverlays[path] = image;
        continue;
      }
      final idleFb = OwnedGearAssets.idleFallback(path);
      final native = OwnedGearAssets.nativeCutFallback(
        idleFb == path ? path : idleFb,
      );
      final fallback = idleFb != path ? idleFb : native;
      if (fallback != null && fallback != path) {
        final fbImage = await decode(fallback, targetWidth: targetWidth);
        if (fbImage != null) rigOverlays[path] = fbImage;
      }
    }

    final lpcImages = <String, ui.Image>{};
    if (LpcFrameCatalog.drawsHeroInFight(hero)) {
      await LpcFightBodyArt.loadMissingInto(
        lpcImages,
        [hero],
        load: decode,
        targetWidth: targetWidth,
        idleOnly: true,
      );
      if (LpcGearLayers.supports(BodyFamilyCatalog.familyFor(hero))) {
        await LpcLayerCache.ensure(hero);
      }
    }

    return GearDualPipelineArt(
      rigBody: body,
      rigOverlays: rigOverlays,
      lpcImages: lpcImages,
    );
  }

  /// Paints [hero] into [panel] using the cutout rig only.
  static void paintCutout(
    Canvas canvas,
    Rect panel,
    PartyHero hero, {
    required ui.Image rigBody,
    required Map<String, ui.Image> rigOverlays,
    int partyIndex = 0,
  }) {
    _paintHalf(
      canvas,
      panel,
      hero,
      partyIndex: partyIndex,
      rigBody: rigBody,
      rigOverlays: rigOverlays,
      lpcImages: const {},
      lpc: false,
    );
  }

  /// Paints [hero] into [panel] using [LpcFightPainter] (fight pipeline).
  static void paintLpc(
    Canvas canvas,
    Rect panel,
    PartyHero hero, {
    required Map<String, ui.Image> lpcImages,
    int partyIndex = 0,
  }) {
    _paintHalf(
      canvas,
      panel,
      hero,
      partyIndex: partyIndex,
      rigBody: null,
      rigOverlays: const {},
      lpcImages: lpcImages,
      lpc: true,
    );
  }

  static void _paintHalf(
    Canvas canvas,
    Rect panel,
    PartyHero hero, {
    required int partyIndex,
    required ui.Image? rigBody,
    required Map<String, ui.Image> rigOverlays,
    required Map<String, ui.Image> lpcImages,
    required bool lpc,
  }) {
    final pose = CharacterVisualPose.resolve(
      hero: hero,
      anim: idle,
      partyIndex: partyIndex,
      owned: true,
    );
    final center = panel.center;
    final span = panel.shortestSide * 0.88;
    if (lpc) {
      LpcFightPainter.paint(
        canvas,
        center,
        span,
        pose: pose,
        images: lpcImages,
        hero: hero,
      );
      return;
    }
    if (rigBody == null) return;
    final images = Map<String, ui.Image>.of(rigOverlays);
    final idleAsset = pose.bodyIdleAsset;
    if (idleAsset != null) images[idleAsset] = rigBody;
    HeroRigPainter.paintOwned(
      canvas,
      center,
      span,
      body: rigBody,
      images: images,
      pose: pose,
      heroId: hero.id,
    );
  }
}
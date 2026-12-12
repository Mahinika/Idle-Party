import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/models/hero.dart';
import 'package:idle_party/visual/body_family.dart';
import 'package:idle_party/visual/character_visual_pose.dart';
import 'package:idle_party/visual/gear_dual_pipeline_paint.dart';
import 'package:idle_party/visual/hero_anim_state.dart';
import 'package:idle_party/visual/lpc/lpc_fight_painter.dart';
import 'package:idle_party/visual/lpc/lpc_frame_catalog.dart';
import 'package:idle_party/visual/lpc/lpc_gear_tier.dart';
import 'package:idle_party/visual/lpc/lpc_layer_cache.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_flags.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_tier.dart';
import 'package:idle_party/visual/rig/hero_rig_painter.dart';

import 'lpc_warrior_tier_harness.dart';

String? get _artifactOut => Platform.environment['GEAR_DUAL_PIPELINE_OUT'];

Future<ui.Image> _loadPng(String path) async {
  final bytes = await File(path).readAsBytes();
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  codec.dispose();
  return frame.image;
}

Future<Map<String, ui.Image>> _lpcIdleImages(PartyHero hero) async {
  final tier = LpcGearTierResolver.forHero(hero);
  final family = BodyFamilyCatalog.familyFor(hero);
  final out = <String, ui.Image>{};
  for (final path in LpcFrameCatalog.pathsForIdleTier(tier, family: family)) {
    out[path] = await _loadPng(path);
  }
  return out;
}

Future<(ui.Image body, Map<String, ui.Image> overlays)> _rigArt(
  PartyHero hero,
) async {
  final bodyPath = BodyFamilyCatalog.assetFor(hero, HeroAnimKind.idle);
  final body = await _loadPng(bodyPath);
  final pose = CharacterVisualPose.resolve(
    hero: hero,
    anim: GearDualPipelinePaint.idle,
    owned: true,
  );
  final overlays = <String, ui.Image>{};
  for (final layer in pose.layers) {
    final path = layer.ownedAsset;
    if (path == null) continue;
    overlays[path] = await _loadPng(path);
  }
  return (body, overlays);
}

Future<ui.Image> _renderCompare(PartyHero hero) async {
  final w = 720;
  final h = 400;
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(
    ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    ui.Paint()..color = const ui.Color(0xFF0B0709),
  );

  final (body, overlays) = await _rigArt(hero);
  final lpcImages = await _lpcIdleImages(hero);
  final halfW = w / 2;

  GearDualPipelinePaint.paintCutout(
    canvas,
    ui.Rect.fromLTRB(8, 48, halfW - 4, h - 8),
    hero,
    rigBody: body,
    rigOverlays: overlays,
  );
  GearDualPipelinePaint.paintLpc(
    canvas,
    ui.Rect.fromLTRB(halfW + 4, 48, w - 8, h - 8),
    hero,
    lpcImages: lpcImages,
  );

  final picture = recorder.endRecording();
  final image = await picture.toImage(w, h);
  picture.dispose();
  return image;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    LpcLayerCache.enabled = false;
  });

  tearDown(() {
    LpcWarriorPaperdollFlags.resetForTest();
    LpcLayerCache.resetForTest();
    LpcLayerCache.enabled = true;
  });

  test('cutout and LPC pipelines paint the same geared hero', () async {
    final hero = lpcTierTank(LpcWarriorGearTier.high);
    expect(LpcFrameCatalog.drawsHeroInFight(hero), isTrue);

    final shot = await _renderCompare(hero);
    final rgba = await shot.toByteData(format: ui.ImageByteFormat.rawRgba);
    expect(rgba, isNotNull);

    final pose = CharacterVisualPose.resolve(
      hero: hero,
      anim: GearDualPipelinePaint.idle,
      owned: true,
    );
    final lpcImages = await _lpcIdleImages(hero);
    final probe = ui.PictureRecorder();
    expect(
      LpcFightPainter.paint(
        ui.Canvas(probe),
        const ui.Offset(64, 64),
        96,
        pose: pose,
        images: lpcImages,
        hero: hero,
      ),
      isTrue,
    );
    final (body, overlays) = await _rigArt(hero);
    final rigProbe = ui.PictureRecorder();
    final imgs = Map<String, ui.Image>.of(overlays);
    final idle = pose.bodyIdleAsset;
    if (idle != null) imgs[idle] = body;
    expect(
      HeroRigPainter.paintOwned(
        ui.Canvas(rigProbe),
        const ui.Offset(64, 64),
        96,
        body: body,
        images: imgs,
        pose: pose,
        heroId: hero.id,
      ),
      isTrue,
    );

    var nonBg = 0;
    for (var i = 3; i < rgba!.lengthInBytes; i += 4) {
      if (rgba.getUint8(i) > 8) nonBg++;
    }
    expect(nonBg, greaterThan(500));

    final out = _artifactOut;
    if (out != null) {
      final png = await shot.toByteData(format: ui.ImageByteFormat.png);
      File(out).parent.createSync(recursive: true);
      File(out).writeAsBytesSync(png!.buffer.asUint8List());
    }
    shot.dispose();
  });
}
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/visual/lpc/lpc_layer_cache.dart';
import 'package:idle_party/models/hero.dart';
import 'package:idle_party/visual/body_family.dart';
import 'package:idle_party/visual/character_visual_pose.dart';
import 'package:idle_party/visual/hero_anim_state.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_catalog.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_flags.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_painter.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_tier.dart';
import 'package:idle_party/visual/rig/hero_rig_painter.dart';

import 'lpc_warrior_tier_harness.dart';

String get _artifactDir => lpcArtifactDir;

Future<ui.Image> _loadPng(String path) async {
  final bytes = await File(path).readAsBytes();
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  codec.dispose();
  return frame.image;
}

Future<Map<String, ui.Image>> _idleLpcImages() async {
  final out = <String, ui.Image>{};
  for (final tier in LpcWarriorGearTier.values) {
    for (var i = 0; i < LpcWarriorCatalog.frameCount('idle'); i++) {
      final path = LpcWarriorCatalog.framePath(
        tier: tier,
        stem: 'idle',
        frameIndex: i,
      );
      out[path] = await _loadPng(path);
    }
  }
  return out;
}

ui.Image _renderLpcDoll({
  required PartyHero hero,
  required Map<String, ui.Image> images,
  double span = 128,
}) {
  final pose = CharacterVisualPose.resolve(
    hero: hero,
    anim: const HeroAnimPose(kind: HeroAnimKind.idle, frame: 0),
    owned: true,
  );
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final center = ui.Offset(span / 2, span / 2);
  final ok = LpcWarriorPainter.paint(
    canvas,
    center,
    span,
    pose: pose,
    images: images,
    hero: hero,
  );
  expect(ok, isTrue, reason: 'LPC idle frame for $hero');
  final picture = recorder.endRecording();
  final image = picture.toImageSync(span.round(), span.round());
  picture.dispose();
  return image;
}

ui.Image _renderRigDoll({
  required PartyHero hero,
  required ui.Image body,
  required Map<String, ui.Image> overlays,
  double span = 128,
}) {
  final pose = CharacterVisualPose.resolve(
    hero: hero,
    anim: const HeroAnimPose(kind: HeroAnimKind.idle, frame: 0),
    owned: true,
  );
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final imgs = Map<String, ui.Image>.of(overlays);
  final idle = pose.bodyIdleAsset;
  if (idle != null) imgs[idle] = body;
  HeroRigPainter.paintOwned(
    canvas,
    ui.Offset(span / 2, span / 2),
    span,
    body: body,
    images: imgs,
    pose: pose,
    heroId: hero.id,
  );
  final picture = recorder.endRecording();
  final image = picture.toImageSync(span.round(), span.round());
  picture.dispose();
  return image;
}

Future<int> _rgbaDiff(ui.Image a, ui.Image b) async {
  expect(a.width, b.width);
  expect(a.height, b.height);
  final ra = await a.toByteData(format: ui.ImageByteFormat.rawRgba);
  final rb = await b.toByteData(format: ui.ImageByteFormat.rawRgba);
  var d = 0;
  for (var i = 0; i < ra!.lengthInBytes; i += 4) {
    if (ra.getUint8(i) != rb!.getUint8(i) ||
        ra.getUint8(i + 1) != rb.getUint8(i + 1) ||
        ra.getUint8(i + 2) != rb.getUint8(i + 2) ||
        ra.getUint8(i + 3) != rb.getUint8(i + 3)) {
      d++;
    }
  }
  return d;
}

Future<void> _savePng(ui.Image img, String path) async {
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  final file = File(path);
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(png!.buffer.asUint8List());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(LpcWarriorPaperdollFlags.resetForTest);
  // These tests cover the tier composites; the per-slot bake has its own.
  setUp(() => LpcLayerCache.enabled = false);
  tearDown(() => LpcLayerCache.enabled = true);

  test('LPC doll tiers differ (flag on, painter)', () async {
    LpcWarriorPaperdollFlags.setDebugSessionForTest(true);
    final images = await _idleLpcImages();
    final rendered = <LpcWarriorGearTier, ui.Image>{};
    for (final tier in LpcWarriorGearTier.values) {
      final hero = lpcTierTank(tier);
      rendered[tier] = _renderLpcDoll(hero: hero, images: images);
      await _savePng(
        rendered[tier]!,
        '$_artifactDir/lpc_doll_${LpcWarriorGearTierResolver.folder(tier)}_widget.png',
      );
    }

    expect(
      await _rgbaDiff(rendered[LpcWarriorGearTier.none]!, rendered[LpcWarriorGearTier.low]!),
      greaterThan(500),
    );
    expect(
      await _rgbaDiff(rendered[LpcWarriorGearTier.low]!, rendered[LpcWarriorGearTier.high]!),
      greaterThan(500),
    );
    expect(
      await _rgbaDiff(rendered[LpcWarriorGearTier.none]!, rendered[LpcWarriorGearTier.high]!),
      greaterThan(500),
    );

    for (final img in rendered.values) {
      img.dispose();
    }
    for (final img in images.values) {
      img.dispose();
    }
  });

  test('LPC vs rig differ (flag off)', () async {
    final hero = lpcTierTank(LpcWarriorGearTier.high);
    final images = await _idleLpcImages();
    LpcWarriorPaperdollFlags.setDebugSessionForTest(true);
    final lpc = _renderLpcDoll(hero: hero, images: images);

    final bodyPath = BodyFamilyCatalog.assetFor(hero, HeroAnimKind.idle);
    final body = await _loadPng(bodyPath);
    final pose = CharacterVisualPose.resolve(
      hero: hero,
      anim: const HeroAnimPose(kind: HeroAnimKind.idle, frame: 0),
      owned: true,
    );
    final overlays = <String, ui.Image>{};
    for (final layer in pose.layers) {
      final asset = layer.ownedAsset;
      if (asset == null) continue;
      overlays[asset] = await _loadPng(asset);
    }
    LpcWarriorPaperdollFlags.setDebugSessionForTest(false);
    final rig = _renderRigDoll(hero: hero, body: body, overlays: overlays);

    expect(await _rgbaDiff(lpc, rig), greaterThan(500));

    lpc.dispose();
    rig.dispose();
    body.dispose();
    for (final img in images.values) {
      img.dispose();
    }
    for (final img in overlays.values) {
      img.dispose();
    }
  });

  // Hub GEAR `HeroDollSprite` path: `lpc_warrior_scene_artifacts_test.dart`.
}
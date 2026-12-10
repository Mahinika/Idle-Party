import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/models/hero.dart';
import 'package:idle_party/visual/body_family.dart';
import 'package:idle_party/visual/character_visual_pose.dart';
import 'package:idle_party/visual/hero_anim_state.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_catalog.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_flags.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_draw.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_painter.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_tier.dart';
import 'package:idle_party/visual/rig/hero_rig_painter.dart';

import 'lpc_warrior_tier_harness.dart';

bool pillowAvailableForArtifacts() {
  final r = Process.runSync(
    'python3',
    <String>['-c', 'from PIL import Image'],
  );
  return r.exitCode == 0;
}

String get artifactDir => lpcArtifactDir;
String get rectsPath => '$artifactDir/lpc_capture_rects.json';
const pixelRatio = 2.0;
const fightW = 360.0;
const fightH = 480.0;
const hubW = 360.0;
const hubH = 720.0;
const fightSpan = 112.0;
const hubDollSpan = 96.0;

Future<ui.Image> loadPng(String path) async {
  final bytes = await File(path).readAsBytes();
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  codec.dispose();
  return frame.image;
}

Future<Map<String, ui.Image>> idleLpcImages() async {
  final out = <String, ui.Image>{};
  for (final tier in LpcWarriorGearTier.values) {
    for (var i = 0; i < LpcWarriorCatalog.frameCount('idle'); i++) {
      final path = LpcWarriorCatalog.framePath(
        tier: tier,
        stem: 'idle',
        frameIndex: i,
      );
      out[path] = await loadPng(path);
    }
  }
  return out;
}

Future<void> savePngFile(ui.Image image, String path) async {
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path).parent.createSync(recursive: true);
  File(path).writeAsBytesSync(png!.buffer.asUint8List());
}

void writeRects(Map<String, dynamic> rects) {
  File(rectsPath).writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(rects),
  );
}

ui.Image renderFightFrame({
  required PartyHero hero,
  required Map<String, ui.Image> images,
  required bool lpc,
  ui.Image? body,
  Map<String, ui.Image> rigOverlays = const {},
}) {
  final w = (fightW * pixelRatio).round();
  final h = (fightH * pixelRatio).round();
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(
    ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    ui.Paint()..color = const ui.Color(0xFF5A4A38),
  );
  final center = ui.Offset(w / 2, h * 0.55);
  final span = fightSpan * pixelRatio;
  if (lpc) {
    final pose = CharacterVisualPose.resolve(
      hero: hero,
      anim: const HeroAnimPose(kind: HeroAnimKind.idle, frame: 0),
      owned: true,
    );
    LpcWarriorPainter.paint(
      canvas,
      center,
      span,
      pose: pose,
      images: images,
      hero: hero,
    );
  } else if (body != null) {
    final pose = CharacterVisualPose.resolve(
      hero: hero,
      anim: const HeroAnimPose(kind: HeroAnimKind.idle, frame: 0),
      owned: true,
    );
    final imgs = Map<String, ui.Image>.of(rigOverlays);
    final idle = pose.bodyIdleAsset;
    if (idle != null) imgs[idle] = body;
    HeroRigPainter.paintOwned(
      canvas,
      center,
      span,
      body: body,
      images: imgs,
      pose: pose,
      heroId: hero.id,
    );
  }
  final picture = recorder.endRecording();
  final image = picture.toImageSync(w, h);
  picture.dispose();
  return image;
}

ui.Image renderHubDoll({
  required PartyHero hero,
  required Map<String, ui.Image> images,
}) {
  final w = (hubW * pixelRatio).round();
  final h = (hubH * pixelRatio).round();
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(
    ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    ui.Paint()..color = const ui.Color(0xFF1E1824),
  );
  final dollCenter = ui.Offset(w / 2, h * 0.38);
  final span = hubDollSpan * pixelRatio;
  final pose = CharacterVisualPose.resolve(
    hero: hero,
    anim: const HeroAnimPose(kind: HeroAnimKind.idle, frame: 0),
    owned: true,
  );
  LpcWarriorPainter.paint(
    canvas,
    dollCenter,
    span,
    pose: pose,
    images: images,
    hero: hero,
  );
  final picture = recorder.endRecording();
  final image = picture.toImageSync(w, h);
  picture.dispose();
  return image;
}

Map<String, double> tankRect(double centerX, double centerY, double span) {
  final half = span / 2;
  return {
    'left': centerX - half,
    'top': centerY - half,
    'width': span,
    'height': span,
  };
}

/// Writes hub/fight PNGs, rects, and runs postprocess; fails if diff < 500.
Future<void> generateLpcArtifactsAndVerify() async {
  if (!pillowAvailableForArtifacts()) return;
  LpcWarriorPaperdollFlags.setDebugSessionForTest(true);
  final lpcImages = await idleLpcImages();
  final rects = <String, dynamic>{};

  for (final tier in LpcWarriorGearTier.values) {
    final slug = LpcWarriorGearTierResolver.folder(tier);
    final hero = lpcTierTank(tier);
  final hub = renderHubDoll(hero: hero, images: lpcImages);
    await savePngFile(hub, '$artifactDir/lpc_${slug}_hub.png');
    hub.dispose();
    final hw = hubW * pixelRatio;
    final hh = hubH * pixelRatio;
    final hubDraw = LpcWarriorDraw.drawSpan(hubDollSpan) * pixelRatio;
    rects['lpc_${slug}_hub_doll'] = tankRect(
      hw / 2,
      hh * 0.38,
      hubDraw,
    );

    final fight = renderFightFrame(hero: hero, images: lpcImages, lpc: true);
    await savePngFile(fight, '$artifactDir/lpc_${slug}_fight.png');
    fight.dispose();
    final fw = fightW * pixelRatio;
    final fh = fightH * pixelRatio;
    final fightDraw = LpcWarriorDraw.drawSpan(fightSpan) * pixelRatio;
    rects['lpc_${slug}_fight_tank'] = tankRect(
      fw / 2,
      fh * 0.55,
      fightDraw,
    );
  }

  final hero = lpcTierTank(LpcWarriorGearTier.high);
  final bodyPath = BodyFamilyCatalog.assetFor(hero, HeroAnimKind.idle);
  final body = await loadPng(bodyPath);
  final pose = CharacterVisualPose.resolve(
    hero: hero,
    anim: const HeroAnimPose(kind: HeroAnimKind.idle, frame: 0),
    owned: true,
  );
  final rigOverlays = <String, ui.Image>{};
  for (final layer in pose.layers) {
    final asset = layer.ownedAsset;
    if (asset == null) continue;
    rigOverlays[asset] = await loadPng(asset);
  }
  LpcWarriorPaperdollFlags.setDebugSessionForTest(false);
  final off = renderFightFrame(
    hero: hero,
    images: const {},
    lpc: false,
    body: body,
    rigOverlays: rigOverlays,
  );
  await savePngFile(off, '$artifactDir/lpc_flag_off_fight.png');
  off.dispose();
  final fw = fightW * pixelRatio;
  final fh = fightH * pixelRatio;
  final fightDraw = LpcWarriorDraw.drawSpan(fightSpan) * pixelRatio;
  rects['lpc_flag_off_fight_tank'] = tankRect(
    fw / 2,
    fh * 0.55,
    fightDraw,
  );

  writeRects(rects);

  final result = Process.runSync(
    'python3',
    ['tool/lpc_warrior/postprocess_artifacts.py'],
    workingDirectory: Directory.current.path,
    environment: {'LPC_ARTIFACT_DIR': artifactDir},
  );
  expect(result.stderr, isEmpty, reason: result.stderr);
  expect(result.exitCode, 0, reason: result.stdout);
  expect(File('$artifactDir/lpc_pixel_diff_report.txt').existsSync(), isTrue);

  for (final img in lpcImages.values) {
    img.dispose();
  }
  body.dispose();
  for (final img in rigOverlays.values) {
    img.dispose();
  }
}
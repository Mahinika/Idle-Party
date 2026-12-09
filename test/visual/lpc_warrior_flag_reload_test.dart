import 'dart:io';
import 'dart:ui' as ui;

import 'package:idle_party/visual/lpc/lpc_layer_cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/ui/decoded_image_cache.dart';
import 'package:idle_party/visual/body_family.dart';
import 'package:idle_party/visual/character_visual_pose.dart';
import 'package:idle_party/visual/hero_anim_state.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_body_art.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_catalog.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_draw.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_flags.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_painter.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_tier.dart';

import 'lpc_warrior_tier_harness.dart';

Future<ui.Image> _loadPng(String path) async {
  final bytes = await File(path).readAsBytes();
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  codec.dispose();
  return frame.image;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(LpcWarriorPaperdollFlags.resetForTest);
  // These tests cover the tier composites; the per-slot bake has its own.
  setUp(() => LpcLayerCache.enabled = false);
  tearDown(() => LpcLayerCache.enabled = true);

  test('merge LPC paths after flag on (fight image map)', () async {
    LpcWarriorPaperdollFlags.setDebugSessionForTest(false);
    final tank = lpcTierTank(LpcWarriorGearTier.high);
    final rigOnly = <String, ui.Image>{
      BodyFamilyCatalog.assetFor(tank, HeroAnimKind.idle): await _loadPng(
        BodyFamilyCatalog.assetFor(tank, HeroAnimKind.idle),
      ),
    };
    expect(
      LpcWarriorBodyArt.pathsMissingFrom(rigOnly, [tank]),
      isNotEmpty,
    );

    LpcWarriorPaperdollFlags.setDebugSessionForTest(true);
    final merged = Map<String, ui.Image>.from(rigOnly);
    final added = await LpcWarriorBodyArt.loadMissingInto(
      merged,
      [tank],
      load: (path, {targetWidth = 128}) =>
          DecodedImageCache.load(path, targetWidth: targetWidth),
    );
    expect(added, greaterThan(0));

    final idlePath = LpcWarriorCatalog.framePath(
      tier: LpcWarriorGearTier.high,
      stem: 'idle',
      frameIndex: 0,
    );
    expect(merged.containsKey(idlePath), isTrue);

    final pose = CharacterVisualPose.resolve(
      hero: tank,
      anim: const HeroAnimPose(kind: HeroAnimKind.idle, frame: 0),
      owned: true,
    );
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final ok = LpcWarriorPainter.paint(
      canvas,
      const ui.Offset(140, 140),
      120,
      pose: pose,
      images: merged,
      hero: tank,
    );
    expect(ok, isTrue);
    recorder.endRecording().dispose();
    for (final img in merged.values) {
      img.dispose();
    }
  });

  test('LPC draw span matches rig skeleton footprint', () {
    const layout = 120.0;
    expect(LpcWarriorDraw.drawSpan(layout), greaterThan(layout * 1.5));
    expect(LpcWarriorDraw.drawSpan(layout) / layout, closeTo(2.0, 0.35));
  });

  test('LPC flag toggle notifies hub/fight listeners', () {
    var ticks = 0;
    void onFlag() => ticks++;
    LpcWarriorPaperdollFlags.listenable.addListener(onFlag);
    addTearDown(
      () => LpcWarriorPaperdollFlags.listenable.removeListener(onFlag),
    );
    LpcWarriorPaperdollFlags.setDebugSessionForTest(true);
    LpcWarriorPaperdollFlags.setDebugSessionForTest(false);
    expect(ticks, 2);
  });
}
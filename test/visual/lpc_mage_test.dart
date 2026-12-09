import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/models/hero.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/models/loot.dart';
import 'package:idle_party/visual/body_family.dart';
import 'package:idle_party/visual/character_visual_pose.dart';
import 'package:idle_party/visual/hero_anim_state.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_anim.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_catalog.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_flags.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_painter.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_tier.dart';

Future<ui.Image> _loadPng(String path) async {
  final codec = await ui.instantiateImageCodec(File(path).readAsBytesSync());
  final frame = await codec.getNextFrame();
  codec.dispose();
  return frame.image;
}

PartyHero _mage({bool robed = false}) {
  final hero = PartyHero.starting(
    name: 'M',
    specId: HeroSpecId.fire,
    stats: PartyHero.startingStatsForSpec(HeroSpecId.fire),
  );
  if (!robed) return hero;
  return hero.copyWith(
    equipped: {
      EquipmentSlot.chest: const EquipmentItem(
        id: 'm_robe',
        name: 'Ember Robe',
        slot: EquipmentSlot.chest,
        rarity: LootRarity.epic,
        armorType: ArmorType.cloth,
        itemLevel: 60,
      ),
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(LpcWarriorPaperdollFlags.resetForTest);

  test('LPC mage frames ship in AssetManifest', () async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final keys = manifest.listAssets().toSet();
    final paths = LpcWarriorCatalog.allAssetPaths(family: BodyFamily.mage);
    expect(paths.length, 132);
    for (final path in paths) {
      expect(keys, contains(path), reason: path);
    }
  });

  test('every LPC mage frame has a credit row', () {
    final csv = File('assets/credits/lpc_credits.csv').readAsStringSync();
    for (final path in LpcWarriorCatalog.allAssetPaths(family: BodyFamily.mage)) {
      expect(csv, contains('$path,'), reason: path);
    }
  });

  test('only warrior and mage use LPC frames', () {
    expect(LpcWarriorCatalog.supports(BodyFamily.warrior), isTrue);
    expect(LpcWarriorCatalog.supports(BodyFamily.mage), isTrue);
    expect(LpcWarriorCatalog.supports(BodyFamily.rogue), isFalse);
    expect(LpcWarriorCatalog.supports(BodyFamily.healer), isFalse);
    expect(BodyFamilyCatalog.familyFor(_mage()), BodyFamily.mage);
  });

  test('mage attack uses all 7 spellcast frames', () {
    const pose = HeroAnimPose(
      kind: HeroAnimKind.cast,
      frame: 0,
      progress: 0.99,
    );
    final stem = LpcWarriorAnim.stem(pose: pose);
    expect(stem, 'attack');
    expect(
      LpcWarriorAnim.frameIndex(pose, stem, family: BodyFamily.mage),
      6,
    );
    expect(LpcWarriorAnim.frameIndex(pose, stem), 5);
  });

  test('LPC mage paints its own frames per tier', () async {
    LpcWarriorPaperdollFlags.setDebugSessionForTest(true);
    final images = <String, ui.Image>{};
    for (final tier in LpcWarriorGearTier.values) {
      for (final p in LpcWarriorCatalog.pathsForIdleTier(
        tier,
        family: BodyFamily.mage,
      )) {
        images[p] = await _loadPng(p);
      }
    }
    Future<List<int>> paint(PartyHero hero) async {
      final pose = CharacterVisualPose.resolve(
        hero: hero,
        anim: const HeroAnimPose(kind: HeroAnimKind.idle, frame: 0),
        owned: true,
      );
      final recorder = ui.PictureRecorder();
      final ok = LpcWarriorPainter.paint(
        ui.Canvas(recorder),
        const ui.Offset(64, 70),
        60,
        pose: pose,
        images: images,
        hero: hero,
      );
      expect(ok, isTrue);
      final img = recorder.endRecording().toImageSync(128, 128);
      final bytes = await img.toByteData();
      img.dispose();
      return bytes!.buffer.asUint8List();
    }

    final none = await paint(_mage());
    final high = await paint(_mage(robed: true));
    expect(LpcWarriorGearTierResolver.forHero(_mage(robed: true)),
        LpcWarriorGearTier.high);
    var diff = 0;
    for (var i = 0; i < none.length; i += 4) {
      if (none[i + 3] != high[i + 3] || none[i] != high[i]) diff++;
    }
    expect(diff, greaterThan(300));
  });
}

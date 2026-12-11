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
import 'package:idle_party/visual/lpc/lpc_fight_anim.dart';
import 'package:idle_party/visual/lpc/lpc_mage_cast_grip.dart';
import 'package:idle_party/visual/lpc/lpc_fight_painter.dart';
import 'package:idle_party/visual/lpc/lpc_frame_catalog.dart';
import 'package:idle_party/visual/lpc/lpc_gear_tier.dart';
import 'package:idle_party/visual/lpc/lpc_layer_cache.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_flags.dart';

const _allowedLicence = {'OGA-BY 3.0', 'CC-BY 4.0', 'CC-BY 3.0', 'CC0 1.0'};

Future<ui.Image> _loadPng(String path) async {
  final codec = await ui.instantiateImageCodec(File(path).readAsBytesSync());
  final frame = await codec.getNextFrame();
  codec.dispose();
  return frame.image;
}

Future<Map<String, ui.Image>> _allMageImages() async {
  final out = <String, ui.Image>{};
  for (final path in LpcFrameCatalog.allAssetPaths(family: BodyFamily.mage)) {
    out[path] = await _loadPng(path);
  }
  return out;
}

PartyHero _mageSpec(HeroSpecId spec, {bool robed = false}) {
  final hero = PartyHero.starting(
    name: spec.name,
    specId: spec,
    stats: PartyHero.startingStatsForSpec(spec),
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

ui.Image _renderMage({
  required PartyHero hero,
  required HeroAnimPose anim,
  required Map<String, ui.Image> images,
  bool dodging = false,
  bool parrying = false,
}) {
  final pose = CharacterVisualPose.resolve(
    hero: hero,
    anim: anim,
    owned: true,
  );
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final ok = LpcFightPainter.paint(
    canvas,
    const ui.Offset(128, 140),
    120,
    pose: pose,
    images: images,
    hero: hero,
    dodging: dodging,
    parrying: parrying,
  );
  expect(ok, isTrue, reason: 'LPC mage composite should paint');
  final picture = recorder.endRecording();
  final image = picture.toImageSync(256, 256);
  picture.dispose();
  return image;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    LpcWarriorPaperdollFlags.resetForTest();
    LpcLayerCache.resetForTest();
  });

  // Tier composites only (rogue/healer layer bake is separate).
  setUp(() => LpcLayerCache.enabled = false);
  tearDown(() => LpcLayerCache.enabled = true);

  test('LPC mage frames ship in AssetManifest', () async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final keys = manifest.listAssets().toSet();
    final paths = LpcFrameCatalog.allAssetPaths(family: BodyFamily.mage);
    expect(paths.length, 132);
    for (final path in paths) {
      expect(keys, contains(path), reason: path);
    }
  });

  test('LPC mage frames are real PNG files (no symlinks)', () {
    final frames = Directory('assets/custom/char/mage/lpc/frames');
    final pngs = frames
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.png'))
        .toList();
    expect(pngs.length, 132);
    expect(
      pngs.where((f) => FileSystemEntity.isLinkSync(f.path)).length,
      0,
    );
    for (final f in pngs) {
      expect(f.readAsBytesSync().length, greaterThan(100), reason: f.path);
    }
  });

  test('shipped mage frames match the Dart frame catalog', () {
    final result = Process.runSync(
      'python3',
      ['tool/lpc_mage/verify_shipped_frames.py'],
      workingDirectory: Directory.current.path,
    );
    expect(result.stderr, isEmpty, reason: result.stderr);
    expect(result.exitCode, 0, reason: result.stdout);
  });

  test('every LPC mage frame has a credit row with allowed licence', () {
    final csv = File('assets/credits/lpc_credits.csv').readAsStringSync();
    final listed = <String>{};
    for (final line in csv.split('\n')) {
      if (!line.startsWith('assets/custom/char/mage/lpc/frames/')) continue;
      final row = _parseCsvLine(line);
      listed.add(row[0]);
      final lic = row[3];
      for (final part in lic.split(';')) {
        final p = part.trim();
        if (p.isEmpty) continue;
        expect(_allowedLicence.contains(p), isTrue, reason: p);
      }
    }
    for (final path in LpcFrameCatalog.allAssetPaths(family: BodyFamily.mage)) {
      expect(csv, contains('$path,'), reason: path);
      expect(listed, contains(path), reason: path);
    }
  });

  test('only warrior and mage ship LPC tier frames', () {
    expect(LpcFrameCatalog.hasTierFrames(BodyFamily.warrior), isTrue);
    expect(LpcFrameCatalog.hasTierFrames(BodyFamily.mage), isTrue);
    expect(LpcFrameCatalog.hasTierFrames(BodyFamily.rogue), isFalse);
    expect(LpcFrameCatalog.hasTierFrames(BodyFamily.healer), isFalse);
  });

  test('every spec on the mage body uses LPC tier frames in fights', () {
    final mageSpecs = <HeroSpecId>[];
    for (final spec in HeroSpecId.values) {
      final hero = _mageSpec(spec);
      if (BodyFamilyCatalog.familyFor(hero) != BodyFamily.mage) continue;
      mageSpecs.add(spec);
      expect(LpcFrameCatalog.supportsHero(hero), isTrue, reason: spec.name);
      expect(LpcFrameCatalog.drawsHeroInFight(hero), isTrue, reason: spec.name);
    }
    expect(mageSpecs, contains(HeroSpecId.fire));
    expect(mageSpecs, contains(HeroSpecId.affliction));
    expect(mageSpecs, contains(HeroSpecId.elemental));
    expect(mageSpecs, contains(HeroSpecId.balance));
    expect(mageSpecs, isNot(contains(HeroSpecId.shadow)));
    expect(mageSpecs, isNot(contains(HeroSpecId.enhancement)));
    expect(mageSpecs.length, 8);
  });

  test('mage Ball cast holds the staff beside the hood', () async {
    Future<List<int>> rgba(String name) async {
      final image = await _loadPng(
        'assets/custom/char/mage/lpc/frames/$name',
      );
      final data = await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      image.dispose();
      return data!.buffer.asUint8List();
    }

    bool gold(List<int> bytes, int x, int y) {
      final i = (y * 128 + x) * 4;
      final r = bytes[i];
      final g = bytes[i + 1];
      final b = bytes[i + 2];
      final a = bytes[i + 3];
      return a > 180 && r > 175 && r > b + 100 && g > 80 && b < 150;
    }

    bool woodTip(List<int> bytes, int x, int y) {
      final i = (y * 128 + x) * 4;
      return bytes[i] == 0x6B &&
          bytes[i + 1] == 0x3C &&
          bytes[i + 2] == 0x1B &&
          bytes[i + 3] > 180;
    }

    final high = await rgba('high_attack_5.png');
    final low = await rgba('low_attack_5.png');
    final idle = await rgba('high_idle_0.png');
    var highRight = 0;
    var highHood = 0;
    var idleReady = 0;
    var lowRight = 0;
    var lowHood = 0;
    for (var y = 48; y < 72; y++) {
      for (var x = 0; x < 128; x++) {
        if (gold(high, x, y)) {
          if (x >= 78) highRight++;
          if (x >= 48 && x <= 70) highHood++;
        }
        if (gold(idle, x, y) && x >= 70 && x <= 76) idleReady++;
        if (woodTip(low, x, y)) {
          if (x >= 76) lowRight++;
          if (x >= 50 && x <= 70) lowHood++;
        }
      }
    }
    expect(highRight, greaterThan(10), reason: 'staff in the raised hand');
    expect(highHood, 0, reason: 'staff crosses the hood');
    expect(idleReady, greaterThan(8), reason: 'ready pose staff moved');
    expect(lowRight, greaterThan(4));
    expect(lowHood, 0);
  });

  test('mage fireball picture leaves the staff hand', () {
    expect(LpcMageCastGrip.mageBody(HeroSpecId.fire), isTrue);
    expect(LpcMageCastGrip.mageBody(HeroSpecId.affliction), isTrue);
    expect(LpcMageCastGrip.mageBody(HeroSpecId.elemental), isTrue);
    expect(LpcMageCastGrip.mageBody(HeroSpecId.balance), isTrue);
    expect(LpcMageCastGrip.mageBody(HeroSpecId.shadow), isFalse);
    expect(LpcMageCastGrip.mageBody(HeroSpecId.discipline), isFalse);
    expect(LpcMageCastGrip.mageBody(HeroSpecId.arms), isFalse);

    final left = LpcMageCastGrip.fireLead(vx: -6, vy: 0, distTiles: 0);
    expect(left.dx, lessThan(0), reason: 'bolt stays on the weapon side');
    expect(left.dy, lessThan(0));
    expect(left.trailScale, lessThan(1));
    final away = LpcMageCastGrip.fireLead(vx: -6, vy: 0, distTiles: 2);
    expect(away.dx, 0);
    expect(away.trailScale, 1);
    final right = LpcMageCastGrip.fireLead(vx: 6, vy: -1, distTiles: 0);
    expect(right.dx, greaterThan(0));
  });

  test('mage attack uses all 7 spellcast frames', () {
    const pose = HeroAnimPose(
      kind: HeroAnimKind.cast,
      frame: 0,
      progress: 0.99,
    );
    final stem = LpcFightAnim.stem(pose: pose);
    expect(stem, 'cast');
    expect(LpcFrameCatalog.hasCastClip(BodyFamily.mage), isTrue);
    expect(
      LpcFightAnim.frameIndex(pose, stem, family: BodyFamily.mage),
      6,
    );
  });

  test('LPC mage paints per tier with visible pixel difference', () async {
    LpcWarriorPaperdollFlags.setDebugSessionForTest(true);
    final images = await _allMageImages();
    final none = _renderMage(
      hero: _mageSpec(HeroSpecId.fire),
      anim: const HeroAnimPose(kind: HeroAnimKind.idle, frame: 0),
      images: images,
    );
    final high = _renderMage(
      hero: _mageSpec(HeroSpecId.fire, robed: true),
      anim: const HeroAnimPose(kind: HeroAnimKind.idle, frame: 0),
      images: images,
    );
    expect(
      LpcGearTierResolver.forHero(_mageSpec(HeroSpecId.fire, robed: true)),
      LpcGearTier.high,
    );
    final a = await none.toByteData(format: ui.ImageByteFormat.rawRgba);
    final b = await high.toByteData(format: ui.ImageByteFormat.rawRgba);
    var diff = 0;
    for (var i = 0; i < a!.lengthInBytes; i += 4) {
      if (a.getUint8(i) != b!.getUint8(i) ||
          a.getUint8(i + 1) != b.getUint8(i + 1) ||
          a.getUint8(i + 2) != b.getUint8(i + 2) ||
          a.getUint8(i + 3) != b.getUint8(i + 3)) {
        diff++;
      }
    }
    expect(diff, greaterThan(300));
    none.dispose();
    high.dispose();
    for (final img in images.values) {
      img.dispose();
    }
  });

  test('LPC fight painter falls back when mage frames are missing', () {
    final hero = _mageSpec(HeroSpecId.arcane);
    final pose = CharacterVisualPose.resolve(
      hero: hero,
      anim: const HeroAnimPose(kind: HeroAnimKind.idle, frame: 0),
      owned: true,
    );
    final recorder = ui.PictureRecorder();
    final ok = LpcFightPainter.paint(
      ui.Canvas(recorder),
      ui.Offset.zero,
      64,
      pose: pose,
      images: const {},
      hero: hero,
    );
    expect(ok, isFalse);
    recorder.endRecording().dispose();
  });

  for (final stem in [
    'idle',
    'walk',
    'attack',
    'block',
    'dodge',
    'hurt',
    'death',
  ]) {
    test('mage $stem stem paints through LpcFightPainter', () async {
      LpcWarriorPaperdollFlags.setDebugSessionForTest(true);
      final images = await _allMageImages();
      final kind = switch (stem) {
        'walk' => HeroAnimKind.walk,
        'attack' => HeroAnimKind.cast,
        'block' => HeroAnimKind.idle,
        'dodge' => HeroAnimKind.walk,
        'hurt' => HeroAnimKind.hit,
        'death' => HeroAnimKind.death,
        _ => HeroAnimKind.idle,
      };
      final anim = HeroAnimPose(
        kind: kind,
        frame: 0,
        progress: 0.5,
        blocking: stem == 'block',
      );
      final shot = _renderMage(
        hero: _mageSpec(HeroSpecId.fire),
        anim: anim,
        images: images,
        dodging: stem == 'dodge',
      );
      final data = await shot.toByteData(format: ui.ImageByteFormat.rawRgba);
      var visible = 0;
      for (var i = 3; i < data!.lengthInBytes; i += 4) {
        if (data.getUint8(i) > 0) visible++;
      }
      expect(visible, greaterThan(200));
      shot.dispose();
      for (final img in images.values) {
        img.dispose();
      }
    });
  }
}

List<String> _parseCsvLine(String line) {
  final out = <String>[];
  var cur = StringBuffer();
  var inQuote = false;
  for (var i = 0; i < line.length; i++) {
    final ch = line[i];
    if (ch == '"') {
      inQuote = !inQuote;
      continue;
    }
    if (ch == ',' && !inQuote) {
      out.add(cur.toString());
      cur = StringBuffer();
      continue;
    }
    cur.write(ch);
  }
  out.add(cur.toString());
  return out;
}
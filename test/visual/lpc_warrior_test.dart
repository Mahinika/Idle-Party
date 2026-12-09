import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/visual/lpc/lpc_layer_cache.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/models/hero.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/models/loot.dart';
import 'package:idle_party/visual/character_visual_pose.dart';
import 'package:idle_party/visual/hero_anim_state.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_catalog.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_flags.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_painter.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_tier.dart';

const _allowedLicence = {'OGA-BY 3.0', 'CC-BY 4.0', 'CC-BY 3.0', 'CC0 1.0'};

Future<ui.Image> _loadPng(String path) async {
  final bytes = await File(path).readAsBytes();
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  codec.dispose();
  return frame.image;
}

Future<Map<String, ui.Image>> _allLpcImages() async {
  final out = <String, ui.Image>{};
  for (final path in LpcWarriorCatalog.allAssetPaths()) {
    final disk = path.replaceFirst('assets/', 'assets/');
    if (!File(disk).existsSync()) continue;
    out[path] = await _loadPng(disk);
  }
  return out;
}

PartyHero _warrior({Map<EquipmentSlot, EquipmentItem>? equipped}) {
  final hero = PartyHero.starting(
    name: 'W',
    specId: HeroSpecId.protection,
    stats: PartyHero.startingStatsForSpec(HeroSpecId.protection),
  );
  if (equipped == null || equipped.isEmpty) return hero;
  return hero.copyWith(equipped: equipped);
}

ui.Image _renderWarrior({
  required PartyHero hero,
  required HeroAnimPose anim,
  required Map<String, ui.Image> images,
}) {
  final pose = CharacterVisualPose.resolve(
    hero: hero,
    anim: anim,
    owned: true,
  );
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final ok = LpcWarriorPainter.paint(
    canvas,
    const ui.Offset(128, 140),
    120,
    pose: pose,
    images: images,
    hero: hero,
  );
  expect(ok, isTrue, reason: 'LPC composite frame should paint');
  final picture = recorder.endRecording();
  final image = picture.toImageSync(256, 256);
  picture.dispose();
  return image;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(LpcWarriorPaperdollFlags.resetForTest);
  // These tests cover the tier composites; the per-slot bake has its own.
  setUp(() => LpcLayerCache.enabled = false);
  tearDown(() => LpcLayerCache.enabled = true);

  test('LPC warrior frames ship in AssetManifest', () async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final keys = manifest.listAssets().toSet();
    final paths = LpcWarriorCatalog.allAssetPaths();
    expect(paths.length, 129);
    for (final path in paths) {
      expect(keys, contains(path), reason: path);
    }
    final canon = await rootBundle.load(
      'assets/custom/char/warrior/lpc/frames/high_block_1.png',
    );
    final alias = await rootBundle.load(
      'assets/custom/char/warrior/lpc/frames/high_block_3.png',
    );
    expect(canon.buffer.asUint8List(), alias.buffer.asUint8List());
  });

  // Real files, not git symlinks: a Windows checkout writes a symlink as a
  // small text file, and the engine then fails to decode the frame.
  test('LPC frames are real files (no symlinks)', () {
    final frames = Directory('assets/custom/char/warrior/lpc/frames');
    final pngs = frames
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.png'))
        .toList();
    expect(pngs.length, 129);
    final links = pngs.where((f) => FileSystemEntity.isLinkSync(f.path)).length;
    expect(links, 0);
    for (final f in pngs) {
      expect(f.readAsBytesSync().length, greaterThan(100), reason: f.path);
    }
  });

  test('LPC credits omit bigbeargames', () {
    final parts = File('assets/credits/lpc_parts_credits.csv').readAsStringSync();
    final frames = File('assets/credits/lpc_credits.csv').readAsStringSync();
    for (final csv in [parts, frames]) {
      expect(csv.toLowerCase(), isNot(contains('bigbear')));
      expect(csv.toLowerCase(), isNot(contains('napsio')));
      expect(csv.toLowerCase(), isNot(contains('lpc-roman-armor')));
      expect(csv.toLowerCase(), isNot(contains('lpc-expanded-armour')));
    }
    expect(parts, isNot(contains('lpc-clothing-updates')));
  });

  test('LPC part credits list shipped layers', () {
    final csv = File('assets/credits/lpc_parts_credits.csv');
    expect(csv.existsSync(), isTrue);
    final lines = csv.readAsLinesSync().where((l) => l.trim().isNotEmpty);
    expect(lines.first, startsWith('part,'));
    expect(lines.length, greaterThan(10));
  });

  test('LPC credits list every shipped frame with allowed licence', () {
    final csv = File('assets/credits/lpc_credits.csv');
    expect(csv.existsSync(), isTrue);
    final lines = csv
        .readAsLinesSync()
        .map((line) => _parseCsvLine(line))
        .toList();
    expect(lines.first[0], 'file_path');
    final listed = <String>{};
    for (var i = 1; i < lines.length; i++) {
      final row = lines[i];
      listed.add(row[0]);
      final lic = row[3];
      for (final part in lic.split(';')) {
        final p = part.trim();
        if (p.isEmpty) continue;
        expect(_allowedLicence.contains(p), isTrue, reason: p);
      }
      expect(row[2].trim().isNotEmpty, isTrue, reason: 'authors for ${row[0]}');
    }
    final frames = Directory('assets/custom/char/warrior/lpc/frames')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.png'));
    for (final file in frames) {
      final rel =
          'assets/custom/char/warrior/lpc/frames/${file.uri.pathSegments.last}';
      expect(listed.contains(rel), isTrue, reason: rel);
    }
  });

  test('LPC debug flag does not change save json', () {
    final state = GameLogic.createInitialState();
    final off = jsonEncode(state.toJson());
    LpcWarriorPaperdollFlags.setDebugSessionForTest(true);
    final on = jsonEncode(state.toJson());
    expect(on, off);
  });

  test('LPC tier frames paint with visible pixel difference', () async {
    LpcWarriorPaperdollFlags.setDebugSessionForTest(true);
    final images = await _allLpcImages();
    final none = _renderWarrior(
      hero: _warrior(),
      anim: const HeroAnimPose(kind: HeroAnimKind.idle, frame: 0),
      images: images,
    );
    final high = _renderWarrior(
      hero: _warrior(
        equipped: {
          EquipmentSlot.chest: const EquipmentItem(
            id: 'h',
            name: 'Plate',
            slot: EquipmentSlot.chest,
            rarity: LootRarity.epic,
            armorType: ArmorType.plate,
            itemLevel: 60,
          ),
        },
      ),
      anim: const HeroAnimPose(kind: HeroAnimKind.idle, frame: 0),
      images: images,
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
    expect(diff, greaterThan(500));
    none.dispose();
    high.dispose();
  });

  test('LPC painter falls back when frame is missing', () {
    final hero = _warrior();
    final pose = CharacterVisualPose.resolve(
      hero: hero,
      anim: const HeroAnimPose(kind: HeroAnimKind.idle, frame: 0),
      owned: true,
    );
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final ok = LpcWarriorPainter.paint(
      canvas,
      ui.Offset.zero,
      64,
      pose: pose,
      images: const {},
      hero: hero,
    );
    expect(ok, isFalse);
    recorder.endRecording().dispose();
  });

  for (final entry in <(LpcWarriorGearTier, String, PartyHero Function())>[
    (
      LpcWarriorGearTier.none,
      'tier_none',
      () => _warrior(),
    ),
    (
      LpcWarriorGearTier.low,
      'tier_low',
      () => _warrior(
        equipped: {
          EquipmentSlot.chest: const EquipmentItem(
            id: 'l',
            name: 'Leather',
            slot: EquipmentSlot.chest,
            rarity: LootRarity.uncommon,
            armorType: ArmorType.leather,
            itemLevel: 1,
          ),
        },
      ),
    ),
    (
      LpcWarriorGearTier.high,
      'tier_high',
      () => _warrior(
        equipped: {
          EquipmentSlot.chest: const EquipmentItem(
            id: 'h',
            name: 'Plate',
            slot: EquipmentSlot.chest,
            rarity: LootRarity.epic,
            armorType: ArmorType.plate,
            itemLevel: 60,
          ),
        },
      ),
    ),
  ]) {
    final tag = entry.$2;
  final heroFn = entry.$3;
    for (final anim in [
      (const HeroAnimPose(kind: HeroAnimKind.idle, frame: 0), 'idle'),
      (const HeroAnimPose(kind: HeroAnimKind.attack, frame: 1, progress: 0.6), 'slash'),
      (const HeroAnimPose(
        kind: HeroAnimKind.idle,
        frame: 0,
        blocking: true,
        progress: 0.4,
      ), 'block'),
      (const HeroAnimPose(kind: HeroAnimKind.attack, frame: 0, progress: 0.5), 'parry'),
    ]) {
      test('LPC golden $tag ${anim.$2}', () async {
        LpcWarriorPaperdollFlags.setDebugSessionForTest(true);
        final images = await _allLpcImages();
        final shot = _renderWarrior(
          hero: heroFn(),
          anim: anim.$1,
          images: images,
        );
        await expectLater(
          shot,
          matchesGoldenFile('goldens/widgets/lpc_warrior_${tag}_${anim.$2}.png'),
        );
        shot.dispose();
      }, tags: ['golden']);
    }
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
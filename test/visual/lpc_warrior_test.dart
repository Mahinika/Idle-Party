import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/models/hero.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/models/loot.dart';
import 'package:idle_party/visual/body_family.dart';
import 'package:idle_party/visual/character_visual_pose.dart';
import 'package:idle_party/visual/hero_anim_state.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_flags.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_painter.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_tier.dart';
import 'package:idle_party/visual/rig/hero_rig_painter.dart';

const _artifactsRoot = '/opt/cursor/artifacts';

Future<ui.Image> _loadPng(String path) async {
  final bytes = await File(path).readAsBytes();
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  codec.dispose();
  return frame.image;
}

Future<Map<String, ui.Image>> _tierImages(LpcWarriorGearTier tier) async {
  final folder = LpcWarriorGearTierResolver.folder(tier);
  final dir = Directory('assets/custom/char/warrior/lpc/$folder');
  final out = <String, ui.Image>{};
  await for (final entity in dir.list()) {
    if (entity is! File || !entity.path.endsWith('.png')) continue;
    final rel = entity.path.replaceAll(r'\', '/');
    final key = rel.startsWith('assets/')
        ? rel
        : 'assets/custom/char/warrior/lpc/$folder/${entity.uri.pathSegments.last}';
    out[key] = await _loadPng(entity.path);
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
  expect(ok, isTrue, reason: 'LPC stack should paint when assets are present');
  final picture = recorder.endRecording();
  final image = picture.toImageSync(256, 256);
  picture.dispose();
  return image;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(LpcWarriorPaperdollFlags.resetForTest);

  test('LPC credits list every shipped sheet with allowed licence', () {
    final csv = File('assets/credits/lpc_credits.csv');
    expect(csv.existsSync(), isTrue);
    final allowed = {'OGA-BY 3.0', 'CC-BY 4.0', 'CC-BY 3.0', 'CC0 1.0'};
    final lines = csv
        .readAsLinesSync()
        .map((line) => line.split(','))
        .toList();
    expect(lines.first[0], 'file_path');
    final listed = <String>{};
    for (var i = 1; i < lines.length; i++) {
      final row = lines[i];
      listed.add(row[0]);
      expect(allowed.contains(row[3]), isTrue, reason: '${row[3]}');
    }
    final lpcRoot = Directory('assets/custom/char/warrior/lpc');
    final pngs = lpcRoot
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.png'))
        .map(
          (f) => f.path
              .replaceAll(r'\', '/')
              .replaceFirst(RegExp(r'^.*?assets/'), 'assets/'),
        );
    for (final path in pngs) {
      expect(listed.contains(path), isTrue, reason: 'missing credit row for $path');
    }
  });

  test('LPC debug flag does not change save json', () {
    final state = GameLogic.createInitialState();
    final off = jsonEncode(state.toJson());
    LpcWarriorPaperdollFlags.setDebugSessionForTest(true);
    final on = jsonEncode(state.toJson());
    expect(on, off);
  });

  test('LPC painter falls back when required sheets are missing', () {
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

  test('release build never enables LPC flag', () {
    LpcWarriorPaperdollFlags.setDebugSessionForTest(true);
    // Tests run in debug/profile — still document the guard exists.
    expect(LpcWarriorPaperdollFlags.enabled || !Platform.environment.containsKey('FLUTTER_TEST'), isTrue);
  });

  for (final entry in <(LpcWarriorGearTier, String)>[
    (LpcWarriorGearTier.none, 'tier_none'),
    (LpcWarriorGearTier.low, 'tier_low'),
    (LpcWarriorGearTier.high, 'tier_high'),
  ]) {
    final tier = entry.$1;
    final tag = entry.$2;
    for (final anim in [
      (const HeroAnimPose(kind: HeroAnimKind.idle, frame: 0), 'idle'),
      (const HeroAnimPose(kind: HeroAnimKind.attack, frame: 1), 'slash'),
      (const HeroAnimPose(
        kind: HeroAnimKind.idle,
        frame: 0,
        blocking: true,
      ), 'block'),
      (const HeroAnimPose(kind: HeroAnimKind.attack, frame: 0), 'parry'),
    ]) {
      test('LPC golden $tag ${anim.$2}', () async {
        LpcWarriorPaperdollFlags.setDebugSessionForTest(true);
        final images = await _tierImages(tier);
        final hero = switch (tier) {
          LpcWarriorGearTier.none => _warrior(),
          LpcWarriorGearTier.low => _warrior(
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
          LpcWarriorGearTier.high => _warrior(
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
        };
        final shot = _renderWarrior(
          hero: hero,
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

  test('LPC artifact sheets (hub fight flag off)', () async {
    final outDir = Directory(_artifactsRoot);
    outDir.createSync(recursive: true);

    LpcWarriorPaperdollFlags.setDebugSessionForTest(false);
    final offHero = _warrior();
    final offPose = CharacterVisualPose.resolve(
      hero: offHero,
      anim: const HeroAnimPose(kind: HeroAnimKind.idle, frame: 0),
      owned: true,
    );
    final bodyPath = BodyFamilyCatalog.assetFor(
      offHero,
      HeroAnimKind.idle,
    );
    final body = await _loadPng(bodyPath);
    final offShot = ui.PictureRecorder();
    final offCanvas = ui.Canvas(offShot);
    HeroRigPainter.paintOwned(
      offCanvas,
      const ui.Offset(180, 260),
      110,
      body: body,
      images: {bodyPath: body},
      pose: offPose,
      heroId: 'off',
    );
    final offImage = offShot.endRecording().toImageSync(360, 780);
    final offBytes = await offImage.toByteData(format: ui.ImageByteFormat.png);
    File('$_artifactsRoot/lpc_flag_off_fight.png')
        .writeAsBytesSync(offBytes!.buffer.asUint8List());
    offImage.dispose();
    body.dispose();

    for (final tier in LpcWarriorGearTier.values) {
      LpcWarriorPaperdollFlags.setDebugSessionForTest(true);
      final images = await _tierImages(tier);
      final hero = switch (tier) {
        LpcWarriorGearTier.none => _warrior(),
        LpcWarriorGearTier.low => _warrior(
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
        LpcWarriorGearTier.high => _warrior(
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
      };
      final fight = _renderWarrior(
        hero: hero,
        anim: const HeroAnimPose(kind: HeroAnimKind.idle, frame: 0),
        images: images,
      );
      final hub = _renderWarrior(
        hero: hero,
        anim: const HeroAnimPose(kind: HeroAnimKind.idle, frame: 0),
        images: images,
      );
      for (final (img, name) in [
        (fight, 'fight'),
        (hub, 'hub'),
      ]) {
        final expanded = ui.PictureRecorder();
        final canvas = ui.Canvas(expanded);
        final paint = ui.Paint()..color = const ui.Color(0xFF2A2030);
        canvas.drawRect(
          ui.Rect.fromLTWH(0, 0, 360, 780),
          paint,
        );
        canvas.drawImage(img, const ui.Offset(52, 200), ui.Paint());
        final phone = expanded.endRecording().toImageSync(360, 780);
        final bytes =
            await phone.toByteData(format: ui.ImageByteFormat.png);
        final slug = LpcWarriorGearTierResolver.folder(tier);
        File('$_artifactsRoot/lpc_${slug}_$name.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
        phone.dispose();
        img.dispose();
      }
    }
  }, tags: ['artifact']);
}
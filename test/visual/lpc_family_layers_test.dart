import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/models/hero.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/models/loot.dart';
import 'package:idle_party/visual/body_family.dart';
import 'package:idle_party/visual/character_visual_pose.dart';
import 'package:idle_party/visual/hero_anim_state.dart';
import 'package:idle_party/visual/lpc/lpc_gear_layers.dart';
import 'package:idle_party/visual/lpc/lpc_layer_cache.dart';
import 'package:idle_party/visual/lpc/lpc_layer_manifest.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_catalog.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_flags.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_painter.dart';

var _n = 0;

PartyHero _hero(
  HeroSpecId spec, [
  Map<EquipmentSlot, EquipmentItem> gear = const {},
]) {
  final hero = PartyHero.starting(
    name: '${spec.name}${_n++}',
    specId: spec,
    stats: PartyHero.startingStatsForSpec(spec),
  );
  return gear.isEmpty ? hero : hero.copyWith(equipped: gear);
}

EquipmentItem _armor(
  EquipmentSlot slot,
  ArmorType type, [
  LootRarity rarity = LootRarity.common,
]) => EquipmentItem(
  id: '${slot.name}_${type.name}_${rarity.name}',
  name: 'Test',
  slot: slot,
  rarity: rarity,
  armorType: type,
  itemLevel: 10,
);

EquipmentItem _weapon(
  WeaponType type, {
  EquipmentSlot slot = EquipmentSlot.weapon,
  LootRarity rarity = LootRarity.common,
}) => EquipmentItem(
  id: '${slot.name}_${type.name}_${rarity.name}',
  name: 'Test',
  slot: slot,
  rarity: rarity,
  weaponType: type,
  itemLevel: 10,
);

const _healerSpec = HeroSpecId.holyPriest;

LpcLayerManifest _manifest(BodyFamily f) => LpcLayerManifest.parse(
  File(LpcLayerManifest.assetPathFor(f)).readAsStringSync(),
);

Future<Uint8List> _paint(PartyHero hero, HeroAnimKind kind, double p) async {
  final pose = CharacterVisualPose.resolve(
    hero: hero,
    anim: HeroAnimPose(kind: kind, frame: 0, progress: p),
    owned: true,
  );
  final recorder = ui.PictureRecorder();
  final ok = LpcWarriorPainter.paint(
    ui.Canvas(recorder),
    const ui.Offset(64, 70),
    60,
    pose: pose,
    images: const {},
    hero: hero,
  );
  expect(ok, isTrue, reason: 'baked ${hero.specId.name} sheet should paint');
  final img = recorder.endRecording().toImageSync(128, 128);
  final data = await img.toByteData();
  img.dispose();
  return data!.buffer.asUint8List();
}

int _diff(Uint8List a, Uint8List b) {
  var n = 0;
  for (var i = 0; i < a.length; i += 4) {
    if (a[i + 3] != b[i + 3] || a[i] != b[i]) n++;
  }
  return n;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    LpcLayerCache.resetForTest();
    LpcLayerCache.bakeInline = true;
    LpcLayerCache.loadAsset = (path) async =>
        ByteData.sublistView(File(path).readAsBytesSync());
  });
  tearDown(() {
    LpcLayerCache.resetForTest();
    LpcWarriorPaperdollFlags.resetForTest();
  });

  test('healer heroes resolve to the healer LPC family', () {
    expect(BodyFamilyCatalog.familyFor(_hero(_healerSpec)), BodyFamily.healer);
    expect(LpcGearLayers.supports(BodyFamily.healer), isTrue);
    expect(LpcWarriorCatalog.drawsFamily(BodyFamily.healer), isTrue);
    expect(LpcWarriorCatalog.supports(BodyFamily.healer), isFalse);
    expect(LpcWarriorCatalog.drawsFamily(BodyFamily.mage), isTrue);
    expect(LpcGearLayers.supports(BodyFamily.mage), isFalse);
  });

  group('healer', () {
    test('every mapped variant exists in the manifest', () {
      final known = _manifest(BodyFamily.healer).variants;
      final heroes = <PartyHero>[_hero(_healerSpec)];
      for (final type in ArmorType.values) {
        for (final rarity in LootRarity.values) {
          for (final w in WeaponType.values) {
            heroes.add(
              _hero(_healerSpec, {
                for (final slot in [
                  EquipmentSlot.head,
                  EquipmentSlot.shoulder,
                  EquipmentSlot.chest,
                  EquipmentSlot.legs,
                  EquipmentSlot.boots,
                  EquipmentSlot.wrist,
                  EquipmentSlot.waist,
                  EquipmentSlot.neck,
                  EquipmentSlot.cloak,
                ])
                  slot: _armor(slot, type, rarity),
                EquipmentSlot.weapon: _weapon(w, rarity: rarity),
                EquipmentSlot.offHand: EquipmentItem(
                  id: 'shield_${rarity.name}',
                  name: 'Shield',
                  slot: EquipmentSlot.offHand,
                  rarity: rarity,
                  offHandKind: OffHandKind.shield,
                  itemLevel: 10,
                ),
              }),
            );
          }
        }
      }
      for (final h in heroes) {
        for (final v in LpcGearLayers.variantsFor(h)) {
          expect(known, contains(v), reason: '${BodyFamily.healer.name}: $v');
        }
      }
    });

    test('every strip exists and has a credit row', () {
      final m = _manifest(BodyFamily.healer);
      final csv = File('assets/credits/lpc_credits.csv').readAsStringSync();
      for (final p in m.parts) {
        final path = LpcLayerManifest.pathIn(BodyFamily.healer, p);
        expect(File(path).existsSync(), isTrue, reason: path);
        expect(csv, contains(path), reason: 'credit row for $path');
        expect(p.present.length, m.frameCount, reason: p.id);
      }
      for (final stem in [
        'idle',
        'walk',
        'attack',
        'block',
        'parry',
        'dodge',
        'hurt',
        'death',
      ]) {
        expect(m.stems, contains(stem));
      }
    });

    test('bakes, paints and changes with gear', () async {
      LpcWarriorPaperdollFlags.setDebugSessionForTest(true);
      final bare = _hero(_healerSpec);
      final geared = _hero(_healerSpec, {
        EquipmentSlot.head: _armor(EquipmentSlot.head, ArmorType.cloth),
        EquipmentSlot.chest: _armor(EquipmentSlot.chest, ArmorType.leather),
        EquipmentSlot.cloak: _armor(EquipmentSlot.cloak, ArmorType.cloth),
      });
      expect(await LpcLayerCache.ensure(bare), isNotNull);
      expect(await LpcLayerCache.ensure(geared), isNotNull);
      final a = await _paint(bare, HeroAnimKind.idle, 0);
      final b = await _paint(geared, HeroAnimKind.idle, 0);
      expect(_diff(a, b), greaterThan(200));
    });
  });

  test('a healer with a mace swings, with a staff casts', () {
    final m = _manifest(BodyFamily.healer);
    final mace = LpcGearLayers.variantsFor(
      _hero(_healerSpec, {EquipmentSlot.weapon: _weapon(WeaponType.mace)}),
    );
    final staff = LpcGearLayers.variantsFor(
      _hero(_healerSpec, {EquipmentSlot.weapon: _weapon(WeaponType.staff)}),
    );
    expect(mace, contains('mace_iron'));
    expect(staff, contains('staff_wood'));
    expect(m.resolveStem('attack', mace), 'attack_melee');
    expect(m.resolveStem('attack', staff), 'attack');
    expect(m.stems['cast'], m.stems['attack']);
  });

  test('LPC heroes stay off without the debug flag', () {
    expect(LpcWarriorPaperdollFlags.enabled, isFalse);
  });
}
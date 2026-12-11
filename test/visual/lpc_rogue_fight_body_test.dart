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
import 'package:idle_party/visual/lpc/lpc_fight_body_art.dart';
import 'package:idle_party/visual/lpc/lpc_frame_catalog.dart';
import 'package:idle_party/visual/lpc/lpc_gear_layers.dart';
import 'package:idle_party/visual/lpc/lpc_layer_cache.dart';
import 'package:idle_party/visual/lpc/lpc_layer_manifest.dart';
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

const _rogueSpec = HeroSpecId.assassination;

LpcLayerManifest _manifest() => LpcLayerManifest.parse(
  File(LpcLayerManifest.assetPathFor(BodyFamily.rogue)).readAsStringSync(),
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
  expect(ok, isTrue, reason: 'baked rogue sheet should paint');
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

  test('rogue-family specs use the rogue LPC body', () {
    for (final spec in [
      HeroSpecId.combat,
      HeroSpecId.assassination,
      HeroSpecId.marksmanship,
      HeroSpecId.enhancement,
      HeroSpecId.feral,
    ]) {
      expect(
        BodyFamilyCatalog.familyFor(_hero(spec)),
        BodyFamily.rogue,
        reason: spec.name,
      );
    }
    expect(LpcGearLayers.supports(BodyFamily.rogue), isTrue);
    expect(LpcFrameCatalog.drawsHeroInFight(_hero(_rogueSpec)), isTrue);
    expect(LpcFrameCatalog.hasTierFrames(BodyFamily.rogue), isFalse);
    expect(
      LpcFightBodyArt.partyNeedsLpc([_hero(_rogueSpec)]),
      isTrue,
    );
  });

  test('every mapped variant exists in the rogue manifest', () {
    final known = _manifest().variants;
    final heroes = <PartyHero>[_hero(_rogueSpec)];
    for (final type in ArmorType.values) {
      for (final rarity in LootRarity.values) {
        for (final w in WeaponType.values) {
          heroes.add(
            _hero(_rogueSpec, {
              for (final slot in [
                EquipmentSlot.head,
                EquipmentSlot.shoulder,
                EquipmentSlot.chest,
                EquipmentSlot.legs,
                EquipmentSlot.boots,
                EquipmentSlot.wrist,
                EquipmentSlot.waist,
                EquipmentSlot.cloak,
              ])
                slot: _armor(slot, type, rarity),
              EquipmentSlot.weapon: _weapon(w, rarity: rarity),
            }),
          );
        }
      }
    }
    for (final h in heroes) {
      for (final v in LpcGearLayers.variantsFor(h)) {
        expect(known, contains(v), reason: v);
      }
    }
  });

  test('every rogue strip exists and has a credit row', () {
    final m = _manifest();
    final csv = File('assets/credits/lpc_credits.csv').readAsStringSync();
    for (final p in m.parts) {
      final path = LpcLayerManifest.pathIn(BodyFamily.rogue, p);
      expect(File(path).existsSync(), isTrue, reason: path);
      expect(csv, contains(path), reason: 'credit row for $path');
      expect(p.present.length, m.frameCount, reason: p.id);
    }
    for (final stem in [
      'idle',
      'walk',
      'attack',
      'attack_ranged',
      'block',
      'parry',
      'dodge',
      'hurt',
      'death',
    ]) {
      expect(m.stems, contains(stem));
    }
  });

  test('bakes, paints, and changes with gear', () async {
    LpcWarriorPaperdollFlags.setDebugSessionForTest(true);
    final bare = _hero(_rogueSpec);
    final geared = _hero(_rogueSpec, {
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

  test('a bow shoots and a dagger slashes', () {
    final m = _manifest();
    final bow = LpcGearLayers.variantsFor(
      _hero(_rogueSpec, {EquipmentSlot.weapon: _weapon(WeaponType.bow)}),
    );
    final rangedOnly = LpcGearLayers.variantsFor(
      _hero(_rogueSpec, {
        EquipmentSlot.ranged: _weapon(
          WeaponType.crossbow,
          slot: EquipmentSlot.ranged,
        ),
      }),
    );
    final dagger = LpcGearLayers.variantsFor(
      _hero(_rogueSpec, {EquipmentSlot.weapon: _weapon(WeaponType.dagger)}),
    );
    expect(bow, containsAll(['bow', 'quiver']));
    expect(rangedOnly, contains('bow'));
    expect(dagger, contains('dagger_iron'));
    expect(m.resolveStem('attack', bow), 'attack_ranged');
    expect(m.resolveStem('attack', dagger), 'attack');
    expect(m.stems['attack_ranged']!.length, greaterThan(6));
  });

  test('off-hand fist sits on the other hand, above the sleeves', () {
    final dagger = LpcGearLayers.variantsFor(
      _hero(_rogueSpec, {
        EquipmentSlot.weapon: _weapon(WeaponType.dagger),
        EquipmentSlot.wrist: _armor(EquipmentSlot.wrist, ArmorType.leather),
      }),
    );
    expect(dagger, contains('dagger_iron'));
    expect(dagger, contains('off_hand'));
    expect(dagger, contains('bracers_leather'));
    final hand = _manifest().parts.where((p) => p.variant == 'off_hand').single;
    // Left of centre: the dagger layer owns the right hand.
    expect(hand.x + hand.w, lessThan(64));
    // Above bracers (70) and the cape front (85) so the sleeve cannot cover it.
    expect(hand.z, greaterThan(90));
    expect(hand.kind, 'body');
    expect(hand.present.where((v) => v).length, greaterThan(40));
  });

  test('the bow shot plays different frames than a dagger slash', () async {
    LpcWarriorPaperdollFlags.setDebugSessionForTest(true);
    final archer = _hero(_rogueSpec, {
      EquipmentSlot.weapon: _weapon(WeaponType.bow),
    });
    final stabber = _hero(_rogueSpec, {
      EquipmentSlot.weapon: _weapon(WeaponType.dagger),
    });
    await LpcLayerCache.ensure(archer);
    await LpcLayerCache.ensure(stabber);
    final a = await _paint(archer, HeroAnimKind.attack, 0.5);
    final b = await _paint(stabber, HeroAnimKind.attack, 0.5);
    expect(_diff(a, b), greaterThan(100));
  });
}
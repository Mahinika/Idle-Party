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
import 'package:idle_party/visual/lpc/lpc_warrior_flags.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_painter.dart';

PartyHero _warrior([
  Map<EquipmentSlot, EquipmentItem> gear = const {},
  String name = 'W',
]) {
  final hero = PartyHero.starting(
    name: name,
    specId: HeroSpecId.protection,
    stats: PartyHero.startingStatsForSpec(HeroSpecId.protection),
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

const _sword = EquipmentItem(
  id: 'sword',
  name: 'Sword',
  slot: EquipmentSlot.weapon,
  rarity: LootRarity.common,
  weaponType: WeaponType.sword,
  itemLevel: 10,
);

const _shield = EquipmentItem(
  id: 'shield',
  name: 'Shield',
  slot: EquipmentSlot.offHand,
  rarity: LootRarity.rare,
  offHandKind: OffHandKind.shield,
  itemLevel: 10,
);

Future<Uint8List> _paint(PartyHero hero, HeroAnimKind kind) async {
  final pose = CharacterVisualPose.resolve(
    hero: hero,
    anim: HeroAnimPose(kind: kind, frame: 0),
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
  expect(ok, isTrue, reason: 'baked sheet should paint without tier frames');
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

  test('every mapped variant exists in the layer manifest', () {
    final manifest = LpcLayerManifest.parse(
      File(LpcLayerManifest.assetPathFor(BodyFamily.warrior))
          .readAsStringSync(),
    );
    final known = manifest.variants;
    final heroes = <PartyHero>[_warrior()];
    for (final type in ArmorType.values) {
      for (final rarity in LootRarity.values) {
        heroes.add(
          _warrior({
            for (final slot in [
              EquipmentSlot.head,
              EquipmentSlot.shoulder,
              EquipmentSlot.chest,
              EquipmentSlot.legs,
              EquipmentSlot.boots,
              EquipmentSlot.wrist,
              EquipmentSlot.cloak,
            ])
              slot: _armor(slot, type, rarity),
            EquipmentSlot.weapon: _sword,
            EquipmentSlot.offHand: _shield,
          }),
        );
      }
    }
    for (final h in heroes) {
      for (final v in LpcGearLayers.variantsFor(h)) {
        expect(known, contains(v), reason: v);
      }
    }
  });

  test('every layer strip has a credit row', () {
    final csv = File('assets/credits/lpc_credits.csv').readAsStringSync();
    final dir = Directory(LpcLayerManifest.rootFor(BodyFamily.warrior));
    final strips = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.png'))
        .toList();
    expect(strips, isNotEmpty);
    for (final f in strips) {
      final rel =
          '${LpcLayerManifest.rootFor(BodyFamily.warrior)}/${f.uri.pathSegments.last}';
      expect(csv, contains('$rel,'), reason: rel);
    }
  });

  test('each armor slot changes the worn layers on its own', () {
    final base = LpcGearLayers.variantsFor(_warrior());
    for (final slot in [
      EquipmentSlot.head,
      EquipmentSlot.shoulder,
      EquipmentSlot.chest,
      EquipmentSlot.legs,
      EquipmentSlot.boots,
      EquipmentSlot.wrist,
      EquipmentSlot.cloak,
    ]) {
      final worn = LpcGearLayers.variantsFor(
        _warrior({slot: _armor(slot, ArmorType.plate)}),
      );
      expect(worn, isNot(equals(base)), reason: slot.name);
    }
    final armed = LpcGearLayers.variantsFor(
      _warrior({EquipmentSlot.weapon: _sword}),
    );
    expect(armed, contains('sword_iron'));
    expect(LpcGearLayers.armed(armed), isTrue);
    expect(LpcGearLayers.armed(base), isFalse);
  });

  test('material picks a different helm shape', () {
    String helm(ArmorType t) => LpcGearLayers.variantsFor(
      _warrior({EquipmentSlot.head: _armor(EquipmentSlot.head, t)}),
    ).firstWhere((v) => v.startsWith('helm_'));
    expect(
      {for (final t in ArmorType.values) helm(t)},
      hasLength(ArmorType.values.length),
    );
  });

  test('painter draws the baked look and it follows the gear', () async {
    LpcWarriorPaperdollFlags.setDebugSessionForTest(true);
    final bare = _warrior(const {}, 'Bare');
    final geared = _warrior({
      EquipmentSlot.head: _armor(EquipmentSlot.head, ArmorType.plate),
      EquipmentSlot.chest: _armor(EquipmentSlot.chest, ArmorType.plate),
      EquipmentSlot.weapon: _sword,
      EquipmentSlot.offHand: _shield,
    }, 'Geared');
    expect(bare.id, isNot(geared.id));
    expect(await LpcLayerCache.ensure(bare), isNotNull);
    expect(await LpcLayerCache.ensure(geared), isNotNull);
    expect(LpcLayerCache.isBaked(bare), isTrue);
    final a = await _paint(bare, HeroAnimKind.idle);
    final b = await _paint(geared, HeroAnimKind.idle);
    expect(_diff(a, b), greaterThan(300));

    // Same hero id, new helm: the cached sheet is stale until rebaked.
    final reHelm = geared.copyWith(
      equipped: {
        ...geared.equipped,
        EquipmentSlot.head: _armor(EquipmentSlot.head, ArmorType.cloth),
      },
    );
    expect(LpcLayerCache.isBaked(reHelm), isFalse);
    await LpcLayerCache.ensure(reHelm);
    final c = await _paint(reHelm, HeroAnimKind.idle);
    expect(_diff(b, c), greaterThan(50));
  });
}

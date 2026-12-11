import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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
  LootRarity rarity = LootRarity.common,
}) => EquipmentItem(
  id: 'weapon_${type.name}_${rarity.name}',
  name: 'Test',
  slot: EquipmentSlot.weapon,
  rarity: rarity,
  weaponType: type,
  itemLevel: 10,
);

const _family = BodyFamily.healer;
const _defaultSpec = HeroSpecId.holyPriest;

/// Every spec that wears the healer body in fights (see BodyFamilyCatalog).
const _healerBodySpecs = <HeroSpecId>[
  HeroSpecId.holyPriest,
  HeroSpecId.discipline,
  HeroSpecId.shadow,
  HeroSpecId.holyPaladin,
  HeroSpecId.restorationShaman,
  HeroSpecId.restorationDruid,
];

LpcLayerManifest _manifest() => LpcLayerManifest.parse(
  File(LpcLayerManifest.assetPathFor(_family)).readAsStringSync(),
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

Future<Uint8List> _strip(LpcLayerPart part) async {
  final bytes = File(LpcLayerManifest.pathIn(_family, part)).readAsBytesSync();
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  final data = await frame.image.toByteData(
    format: ui.ImageByteFormat.rawStraightRgba,
  );
  codec.dispose();
  frame.image.dispose();
  return data!.buffer.asUint8List();
}

Uint8List _blit(LpcLayerPart part, Uint8List strip, int fi) {
  final can = Uint8List(128 * 128 * 4);
  if (!part.present[fi]) return can;
  final stride = part.w * part.present.length;
  for (var cy = 0; cy < part.h; cy++) {
    final y = part.y + cy;
    if (y < 0 || y >= 128) continue;
    for (var cx = 0; cx < part.w; cx++) {
      final x = part.x + cx;
      if (x < 0 || x >= 128) continue;
      final si = (cy * stride + fi * part.w + cx) * 4;
      if (strip[si + 3] == 0) continue;
      final di = (y * 128 + x) * 4;
      can[di] = strip[si];
      can[di + 1] = strip[si + 1];
      can[di + 2] = strip[si + 2];
      can[di + 3] = strip[si + 3];
    }
  }
  return can;
}

bool _healerSkin(int r, int g, int b, int a) {
  if (a < 180) return false;
  return (r == 206 && g == 160 && b == 115) ||
      (r == 163 && g == 110 && b == 70) ||
      (r == 222 && g == 185 && b == 142) ||
      (r == 121 && g == 80 && b == 44);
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

  test('healer LPC layers ship in AssetManifest', () async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final keys = manifest.listAssets().toSet();
    final dir = Directory(LpcLayerManifest.rootFor(_family));
    final strips = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.png'))
        .toList();
    expect(strips, isNotEmpty);
    for (final f in strips) {
      final rel =
          '${LpcLayerManifest.rootFor(_family)}/${f.uri.pathSegments.last}';
      expect(keys, contains(rel), reason: rel);
    }
    expect(keys, contains(LpcLayerManifest.assetPathFor(_family)));
  });

  test('healer body specs map to the healer fight family', () {
    for (final spec in _healerBodySpecs) {
      expect(
        BodyFamilyCatalog.familyFor(_hero(spec)),
        _family,
        reason: spec.name,
      );
    }
    expect(LpcGearLayers.supports(_family), isTrue);
    expect(LpcFrameCatalog.drawsFamily(_family), isTrue);
    expect(LpcFrameCatalog.hasTierFrames(_family), isFalse);
    expect(LpcFrameCatalog.supportsHero(_hero(_defaultSpec)), isFalse);
    expect(LpcFrameCatalog.drawsHeroInFight(_hero(_defaultSpec)), isTrue);
  });

  test('partyNeedsLpc is true when a healer-body hero is active', () {
    expect(
      LpcFightBodyArt.partyNeedsLpc([_hero(HeroSpecId.discipline)]),
      isTrue,
    );
  });

  test('every mapped variant exists in the manifest', () {
    final known = _manifest().variants;
    final heroes = <PartyHero>[_hero(_defaultSpec)];
    for (final type in ArmorType.values) {
      for (final rarity in LootRarity.values) {
        for (final w in WeaponType.values) {
          heroes.add(
            _hero(_defaultSpec, {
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
        expect(known, contains(v), reason: v);
      }
    }
  });

  test('every strip exists and has a credit row', () {
    final m = _manifest();
    final csv = File('assets/credits/lpc_credits.csv').readAsStringSync();
    for (final p in m.parts) {
      final path = LpcLayerManifest.pathIn(_family, p);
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
      'cast',
      'attack_melee',
    ]) {
      expect(m.stems, contains(stem));
    }
    expect(m.frameCount, 50);
  });

  test('a healer with a mace swings, with a staff casts', () {
    final m = _manifest();
    final mace = LpcGearLayers.variantsFor(
      _hero(_defaultSpec, {EquipmentSlot.weapon: _weapon(WeaponType.mace)}),
    );
    final staff = LpcGearLayers.variantsFor(
      _hero(_defaultSpec, {EquipmentSlot.weapon: _weapon(WeaponType.staff)}),
    );
    expect(mace, contains('mace_iron'));
    expect(staff, contains('staff_wood'));
    expect(m.resolveStem('attack', mace), 'attack_melee');
    expect(m.resolveStem('attack', staff), 'attack');
    expect(m.stems['cast'], m.stems['attack']);
  });

  test('bakes, paints and changes with gear', () async {
    LpcWarriorPaperdollFlags.setDebugSessionForTest(true);
    final bare = _hero(_defaultSpec);
    final geared = _hero(_defaultSpec, {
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

  test('mace melee and staff cast look different mid-swing', () async {
    LpcWarriorPaperdollFlags.setDebugSessionForTest(true);
    final maceHero = _hero(_defaultSpec, {
      EquipmentSlot.weapon: _weapon(WeaponType.mace),
    });
    final staffHero = _hero(_defaultSpec, {
      EquipmentSlot.weapon: _weapon(WeaponType.staff),
    });
    await LpcLayerCache.ensure(maceHero);
    await LpcLayerCache.ensure(staffHero);
    final mace = await _paint(maceHero, HeroAnimKind.attack, 0.5);
    final staff = await _paint(staffHero, HeroAnimKind.cast, 0.5);
    expect(_diff(mace, staff), greaterThan(100));
  });

  test('mace cast grip crosses the raised fist', () async {
    final m = _manifest();
    final cast = m.stems['cast']!;
    final raised = cast[4];
    final idle = m.stems['idle']!.first;
    final melee = m.stems['attack_melee']![2];
    final body = m.parts.firstWhere((p) => p.id == 'body.0');
    final mace = m.parts.firstWhere((p) => p.id == 'mace_gold.1');
    final bodyPx = await _strip(body);
    final macePx = await _strip(mace);

    int nearHand(int fi) {
      final hand = _blit(body, bodyPx, fi);
      final weapon = _blit(mace, macePx, fi);
      var n = 0;
      for (var y = 0; y < 128; y++) {
        for (var x = 0; x < 128; x++) {
          final wi = (y * 128 + x) * 4;
          if (weapon[wi + 3] < 200) continue;
          var hit = false;
          for (var oy = -1; oy <= 1 && !hit; oy++) {
            for (var ox = -1; ox <= 1 && !hit; ox++) {
              final nx = x + ox;
              final ny = y + oy;
              if (nx <= 78 || nx >= 128 || ny < 0 || ny >= 128) continue;
              final bi = (ny * 128 + nx) * 4;
              if (_healerSkin(
                hand[bi],
                hand[bi + 1],
                hand[bi + 2],
                hand[bi + 3],
              )) {
                hit = true;
              }
            }
          }
          if (hit) n++;
        }
      }
      return n;
    }

    expect(nearHand(raised), greaterThan(40));
    expect(nearHand(idle), 0, reason: 'ready mace stays at the hip');
    expect(nearHand(melee), 0, reason: 'the swing is not the cast grip');
    final seated = _blit(mace, macePx, raised);
    var top = 128;
    for (var y = 0; y < 128; y++) {
      for (var x = 0; x < 128; x++) {
        if (seated[(y * 128 + x) * 4 + 3] > 200) {
          if (y < top) top = y;
        }
      }
    }
    expect(top, lessThan(70), reason: 'cast mace is up in the hand');
  });

  test('healer LPC off without debug flags in debug VM; always on in release', () {
    if (kReleaseMode) {
      expect(LpcWarriorPaperdollFlags.enabled, isTrue);
      expect(LpcWarriorPaperdollFlags.fightEnabled, isTrue);
      return;
    }
    expect(LpcWarriorPaperdollFlags.enabled, isFalse);
    expect(LpcWarriorPaperdollFlags.fightEnabled, isFalse);
  });
}

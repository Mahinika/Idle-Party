import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/models/hero.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/models/loot.dart';
import 'package:idle_party/ui/hero_doll_sprite.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_tier.dart';

/// Where LPC artifact tests write PNGs and the capture-rect log.
///
/// `LPC_ARTIFACT_DIR` overrides it; otherwise `build/lpc_artifacts` in the
/// repo, so the tests run on any machine and in CI.
String get lpcArtifactDir =>
    Platform.environment['LPC_ARTIFACT_DIR'] ??
    '${Directory.current.path}/build/lpc_artifacts';

/// Aegis protection tank with gear that resolves to each LPC visual tier.
PartyHero lpcTierTank(LpcWarriorGearTier tier) {
  var hero = PartyHero.starting(
    name: 'Aegis',
    specId: HeroSpecId.protection,
    stats: PartyHero.startingStatsForSpec(HeroSpecId.protection),
  );
  final equipped = switch (tier) {
    LpcWarriorGearTier.none => const <EquipmentSlot, EquipmentItem>{},
    LpcWarriorGearTier.low => {
        EquipmentSlot.chest: const EquipmentItem(
          id: 'l_chest',
          name: 'Scout Mail',
          slot: EquipmentSlot.chest,
          rarity: LootRarity.uncommon,
          armorType: ArmorType.leather,
          itemLevel: 12,
        ),
        EquipmentSlot.weapon: const EquipmentItem(
          id: 'l_sword',
          name: 'Iron Sword',
          slot: EquipmentSlot.weapon,
          rarity: LootRarity.common,
          weaponType: WeaponType.sword,
          itemLevel: 10,
        ),
        EquipmentSlot.offHand: const EquipmentItem(
          id: 'l_shield',
          name: 'Wooden Shield',
          slot: EquipmentSlot.offHand,
          rarity: LootRarity.common,
          offHandKind: OffHandKind.shield,
          itemLevel: 10,
        ),
      },
    LpcWarriorGearTier.high => {
        EquipmentSlot.chest: const EquipmentItem(
          id: 'h_chest',
          name: 'Warplate',
          slot: EquipmentSlot.chest,
          rarity: LootRarity.epic,
          armorType: ArmorType.plate,
          itemLevel: 60,
        ),
        EquipmentSlot.head: const EquipmentItem(
          id: 'h_helm',
          name: 'Barbuta',
          slot: EquipmentSlot.head,
          rarity: LootRarity.rare,
          armorType: ArmorType.plate,
          itemLevel: 55,
        ),
        EquipmentSlot.weapon: const EquipmentItem(
          id: 'h_sword',
          name: 'Steel Blade',
          slot: EquipmentSlot.weapon,
          rarity: LootRarity.rare,
          weaponType: WeaponType.sword,
          itemLevel: 58,
        ),
        EquipmentSlot.offHand: const EquipmentItem(
          id: 'h_shield',
          name: 'Heater',
          slot: EquipmentSlot.offHand,
          rarity: LootRarity.rare,
          offHandKind: OffHandKind.shield,
          itemLevel: 58,
        ),
      },
  };
  final tank = hero.copyWith(equipped: equipped);
  expect(LpcWarriorGearTierResolver.forHero(tank), tier);
  return tank;
}

Future<void> pumpUntilLpcDoll(WidgetTester tester) async {
  final baseline = HeroDollSprite.pendingLoads;
  await tester.pump(const Duration(milliseconds: 50));
  for (var pass = 0; pass < 60; pass++) {
    if (HeroDollSprite.pendingLoads <= baseline && pass > 5) break;
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 16)),
    );
  }
  await tester.pump(const Duration(milliseconds: 100));
}

Future<ui.Image> captureKey(WidgetTester tester, GlobalKey key) async {
  await tester.pump();
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  return boundary.toImage(pixelRatio: 2);
}

Future<int> rgbaDiff(ui.Image a, ui.Image b) async {
  expect(a.width, b.width);
  expect(a.height, b.height);
  final ra = await a.toByteData(format: ui.ImageByteFormat.rawRgba);
  final rb = await b.toByteData(format: ui.ImageByteFormat.rawRgba);
  var d = 0;
  for (var i = 0; i < ra!.lengthInBytes; i += 4) {
    if (ra.getUint8(i) != rb!.getUint8(i) ||
        ra.getUint8(i + 1) != rb.getUint8(i + 1) ||
        ra.getUint8(i + 2) != rb.getUint8(i + 2) ||
        ra.getUint8(i + 3) != rb.getUint8(i + 3)) {
      d++;
    }
  }
  return d;
}

Future<void> savePng(WidgetTester tester, ui.Image img, String path) async {
  await tester.pump();
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  final file = File(path);
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(png!.buffer.asUint8List());
}

/// Device pixels inside [fullShot], from [tester.getRect] logical coords.
Map<String, double> shotRelativeRect(
  Rect fullShot,
  Rect logical,
  double pixelRatio,
) {
  return {
    'left': (logical.left - fullShot.left) * pixelRatio,
    'top': (logical.top - fullShot.top) * pixelRatio,
    'width': logical.width * pixelRatio,
    'height': logical.height * pixelRatio,
  };
}

void appendCaptureRect(
  String name,
  Map<String, double> rect, {
  String? path,
}) {
  final file = File(path ?? '$lpcArtifactDir/lpc_capture_rects.json');
  Map<String, dynamic> data = {};
  if (file.existsSync()) {
    data = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  }
  data[name] = rect;
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(data));
}
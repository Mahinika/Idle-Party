import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/starter_gear.dart';
import 'package:idle_party/models/hero.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/models/loot.dart';
import 'package:idle_party/visual/hero_anim_state.dart';
import 'package:idle_party/visual/warrior_baked_look.dart';

void main() {
  PartyHero warrior({
    HeroSpecId specId = HeroSpecId.protection,
    Map<EquipmentSlot, EquipmentItem>? equipped,
  }) {
    return PartyHero.starting(
      name: 'TestWarrior',
      specId: specId,
      equipped: equipped ?? const {},
    );
  }

  EquipmentItem piece({
    required EquipmentSlot slot,
    LootRarity rarity = LootRarity.common,
    int itemLevel = 5,
    String id = 'test_piece',
  }) {
    return EquipmentItem(
      id: id,
      name: 'Test ${slot.name}',
      slot: slot,
      rarity: rarity,
      itemLevel: itemLevel,
    );
  }

  test('only HeroClassId.warrior uses the baked sheets', () {
    expect(WarriorBakedLook.applies(warrior()), isTrue);
    expect(WarriorBakedLook.applies(warrior(specId: HeroSpecId.arms)), isTrue);
    expect(WarriorBakedLook.applies(warrior(specId: HeroSpecId.fury)), isTrue);
    // Same body family, different class — keep the paper doll.
    expect(
      WarriorBakedLook.applies(warrior(specId: HeroSpecId.protPaladin)),
      isFalse,
    );
    expect(
      WarriorBakedLook.applies(warrior(specId: HeroSpecId.retribution)),
      isFalse,
    );
    expect(
      WarriorBakedLook.applies(warrior(specId: HeroSpecId.blood)),
      isFalse,
    );
    expect(
      WarriorBakedLook.applies(warrior(specId: HeroSpecId.guardian)),
      isFalse,
    );
    expect(WarriorBakedLook.applies(warrior(specId: HeroSpecId.fire)), isFalse);
  });

  test('starter warrior kit maps to the none look', () {
    final hero = PartyHero.starting(
      name: 'Aegis',
      specId: HeroSpecId.protection,
      equipped: StarterGear.forSpec(HeroSpecId.protection),
    );
    expect(WarriorBakedLook.resolve(hero), WarriorGearLook.none);
    // Mapping is visual only — starter stats stay on the hero.
    expect(hero.equipped[EquipmentSlot.weapon]?.rarity, LootRarity.common);
    expect(hero.equipped[EquipmentSlot.weapon]?.itemLevel, 5);
  });

  test('empty loadout and common low itemLevel stay none', () {
    expect(WarriorBakedLook.resolve(warrior()), WarriorGearLook.none);
    expect(
      WarriorBakedLook.resolve(
        warrior(
          equipped: {
            EquipmentSlot.chest: piece(
              slot: EquipmentSlot.chest,
              rarity: LootRarity.common,
              itemLevel: 5,
            ),
          },
        ),
      ),
      WarriorGearLook.none,
    );
  });

  test('uncommon or mid itemLevel maps to low', () {
    expect(
      WarriorBakedLook.resolve(
        warrior(
          equipped: {
            EquipmentSlot.chest: piece(
              slot: EquipmentSlot.chest,
              rarity: LootRarity.uncommon,
              itemLevel: 8,
            ),
          },
        ),
      ),
      WarriorGearLook.low,
    );
    expect(
      WarriorBakedLook.resolve(
        warrior(
          equipped: {
            EquipmentSlot.weapon: piece(
              slot: EquipmentSlot.weapon,
              rarity: LootRarity.rare,
              itemLevel: 12,
            ),
          },
        ),
      ),
      WarriorGearLook.low,
    );
    expect(
      WarriorBakedLook.resolve(
        warrior(
          equipped: {
            EquipmentSlot.chest: piece(
              slot: EquipmentSlot.chest,
              rarity: LootRarity.common,
              itemLevel: 15,
            ),
          },
        ),
      ),
      WarriorGearLook.low,
    );
  });

  test('epic, legendary, or itemLevel 40+ maps to high', () {
    expect(
      WarriorBakedLook.resolve(
        warrior(
          equipped: {
            EquipmentSlot.head: piece(
              slot: EquipmentSlot.head,
              rarity: LootRarity.epic,
              itemLevel: 20,
            ),
          },
        ),
      ),
      WarriorGearLook.high,
    );
    expect(
      WarriorBakedLook.resolve(
        warrior(
          equipped: {
            EquipmentSlot.weapon: piece(
              slot: EquipmentSlot.weapon,
              rarity: LootRarity.legendary,
              itemLevel: 10,
            ),
          },
        ),
      ),
      WarriorGearLook.high,
    );
    expect(
      WarriorBakedLook.resolve(
        warrior(
          equipped: {
            EquipmentSlot.chest: piece(
              slot: EquipmentSlot.chest,
              rarity: LootRarity.common,
              itemLevel: 40,
            ),
          },
        ),
      ),
      WarriorGearLook.high,
    );
  });

  test('jewelry does not pick the body look', () {
    expect(
      WarriorBakedLook.resolve(
        warrior(
          equipped: {
            EquipmentSlot.ring: piece(
              slot: EquipmentSlot.ring,
              rarity: LootRarity.legendary,
              itemLevel: 80,
              id: 'ring_leg',
            ),
            EquipmentSlot.neck: piece(
              slot: EquipmentSlot.neck,
              rarity: LootRarity.epic,
              itemLevel: 80,
              id: 'neck_epic',
            ),
            EquipmentSlot.chest: piece(
              slot: EquipmentSlot.chest,
              rarity: LootRarity.common,
              itemLevel: 5,
            ),
          },
        ),
      ),
      WarriorGearLook.none,
    );
  });

  test('strongest visible piece wins', () {
    expect(
      WarriorBakedLook.resolve(
        warrior(
          equipped: {
            EquipmentSlot.chest: piece(
              slot: EquipmentSlot.chest,
              rarity: LootRarity.common,
              itemLevel: 5,
              id: 'chest',
            ),
            EquipmentSlot.weapon: piece(
              slot: EquipmentSlot.weapon,
              rarity: LootRarity.epic,
              itemLevel: 22,
              id: 'sword',
            ),
          },
        ),
      ),
      WarriorGearLook.high,
    );
  });

  test('pose mapping covers the 11 baked frames', () {
    String frame(
      HeroAnimKind kind, {
      int frame = 0,
      double progress = 0,
      bool blocking = false,
      String? ability,
    }) {
      return WarriorBakedLook.frameFor(
        HeroAnimPose(
          kind: kind,
          frame: frame,
          progress: progress,
          blocking: blocking,
          abilityName: ability,
        ),
      );
    }

    expect(frame(HeroAnimKind.idle), WarriorBakedPose.idle);
    expect(frame(HeroAnimKind.idle, blocking: true), WarriorBakedPose.block);
    expect(frame(HeroAnimKind.walk, frame: 0), WarriorBakedPose.walk1);
    expect(frame(HeroAnimKind.walk, frame: 1), WarriorBakedPose.walk2);
    expect(frame(HeroAnimKind.attack, progress: 0.2), WarriorBakedPose.windup);
    expect(frame(HeroAnimKind.attack, progress: 0.45), WarriorBakedPose.swing);
    expect(frame(HeroAnimKind.cast, progress: 0.8), WarriorBakedPose.swing);
    expect(frame(HeroAnimKind.hit), WarriorBakedPose.hit);
    expect(frame(HeroAnimKind.idle, ability: 'hit'), WarriorBakedPose.hit);
    expect(frame(HeroAnimKind.death), WarriorBakedPose.death);
    expect(frame(HeroAnimKind.victory), WarriorBakedPose.victory);
    expect(
      frame(HeroAnimKind.idle, ability: 'shieldBlock'),
      WarriorBakedPose.block,
    );
    expect(
      frame(HeroAnimKind.attack, ability: 'charge', progress: 0.2),
      WarriorBakedPose.windup,
    );
    expect(frame(HeroAnimKind.idle, ability: 'dodge'), WarriorBakedPose.dodge);
    expect(frame(HeroAnimKind.idle, ability: 'parry'), WarriorBakedPose.parry);
  });

  test('baked cells are 96x168, transparent, and inked', () async {
    const ink = 0xFF201612; // (32, 22, 18)
    const poses = WarriorBakedPose.order;
    expect(WarriorBakedLook.allAssetPaths, hasLength(3 * poses.length));

    for (final look in WarriorGearLook.values) {
      for (final pose in poses) {
        final path = WarriorBakedLook.assetPath(look, pose);
        final file = File(path);
        expect(file.existsSync(), isTrue, reason: path);
        final bytes = await file.readAsBytes();
        final codec = await ui.instantiateImageCodec(Uint8List.fromList(bytes));
        final frame = await codec.getNextFrame();
        final image = frame.image;
        expect(image.width, WarriorBakedLook.cellW, reason: path);
        expect(image.height, WarriorBakedLook.cellH, reason: path);
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        expect(data, isNotNull, reason: path);
        final px = data!.buffer.asUint8List();
        var transparent = 0;
        var inked = 0;
        var opaque = 0;
        var lastOpaqueRow = -1;
        for (var y = 0; y < image.height; y++) {
          for (var x = 0; x < image.width; x++) {
            final i = (y * image.width + x) * 4;
            final a = px[i + 3];
            if (a == 0) {
              transparent++;
              continue;
            }
            opaque++;
            lastOpaqueRow = y;
            final argb =
                (a << 24) | (px[i] << 16) | (px[i + 1] << 8) | px[i + 2];
            if (argb == ink) inked++;
          }
        }
        expect(transparent, greaterThan(0), reason: '$path has no alpha');
        expect(opaque, greaterThan(400), reason: '$path is empty');
        expect(inked, greaterThan(20), reason: '$path missing ink outline');
        expect(
          lastOpaqueRow,
          WarriorBakedLook.baselineY - 1,
          reason: '$path feet should sit on baseline 164 (last opaque 163)',
        );
        image.dispose();
      }
    }
  });
}

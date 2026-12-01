@Tags(['artifact'])
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/menu_router.dart';
import 'package:idle_party/models/hero.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/models/loot.dart';
import 'package:idle_party/ui/hero_doll_sprite.dart';
import 'package:idle_party/ui/shell/home/home_shell.dart';
import 'package:idle_party/ui/spatial_dungeon_view.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_flags.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_tier.dart';

import '../shell_golden_harness.dart';
import '../support/role_icons_fight_harness.dart';

const _out = '/opt/cursor/artifacts';
const _goldenRoot = 'goldens/lpc_scenes';

PartyHero _tierTank(LpcWarriorGearTier tier) {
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
  return hero.copyWith(equipped: equipped);
}

Future<GameState> _fightStateWithTier(LpcWarriorGearTier tier) async {
  final base = await roleIconsArtifactFightState();
  final tank = _tierTank(tier);
  final roster = [
    for (final h in base.heroRoster)
      if (h.specId == HeroSpecId.protection) tank else h,
  ];
  return base.copyWith(heroRoster: roster);
}

Future<void> _pumpUntilDolls(WidgetTester tester) async {
  final baseline = HeroDollSprite.pendingLoads;
  await pumpGoldenFrames(tester, ms: 100);
  final sw = Stopwatch()..start();
  var idle = 0;
  while (sw.elapsedMilliseconds < 15000) {
    if (HeroDollSprite.pendingLoads <= baseline) {
      idle++;
      if (idle >= 3) break;
    } else {
      idle = 0;
    }
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 16)),
    );
  }
  await pumpGoldenFrames(tester, ms: 200);
}

Future<GameDirector> _fightDirector(
  LpcWarriorGearTier tier, {
  required bool lpc,
}) async {
  return withShellGoldenWeek(() async {
  LpcWarriorPaperdollFlags.setDebugSessionForTest(lpc);
  final director = GameDirector.preview(
    initialState: await _fightStateWithTier(tier),
  );
    await director.boot();
    director.dismissOfflineSummary();
    director.clearToast();
    return director;
  });
}

Future<GameDirector> _hubDirector(
  LpcWarriorGearTier tier, {
  required bool lpc,
}) async {
  return withShellGoldenWeek(() async {
    LpcWarriorPaperdollFlags.setDebugSessionForTest(lpc);
    final fight = await _fightStateWithTier(tier);
    final hub = fight.copyWith(
      inDungeon: false,
      homePanelFull: false,
      seenTips: const [
        'first_run',
        'discord_thanks',
        'hub_enter',
        'godhand',
        'farm_push',
        'kit_abilities',
        'bag',
        'forge',
        'sanctuary',
      ],
      metaDepth: fight.metaDepth.copyWith(
        reviewPrompted: true,
        notifyPrompted: true,
      ),
    );
    final director = GameDirector.preview(initialState: hub);
    await director.boot();
    director.dismissOfflineSummary();
    director.clearToast();
    return director;
  });
}

Future<void> _copyToArtifacts(String fileName) async {
  final src = File('test/visual/$_goldenRoot/$fileName.png');
  expect(src.existsSync(), isTrue, reason: 'golden $fileName should exist');
  expect(src.lengthSync(), greaterThan(8000));
  Directory(_out).createSync(recursive: true);
  await src.copy('$_out/$fileName.png');
}

Future<void> _captureHomeShell(
  WidgetTester tester,
  GameDirector director, {
  required GlobalKey key,
  required String goldenName,
  required bool fight,
}) async {
  final router = MenuRouter();
  addTearDown(router.dispose);
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: shellGoldenScaffold(
        HomeShell(
          director: director,
          router: router,
          onLeave: () {},
        ),
      ),
    ),
  );
  director.clearToast();
  if (fight) {
    await waitForFightChrome(tester, director);
    expect(find.byType(SpatialDungeonView), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 800));
  } else {
    await pumpGoldenFrames(tester, ms: 400);
    await _pumpUntilDolls(tester);
    expect(find.byType(SpatialDungeonView), findsNothing);
  }
  director.clearToast();
  await tester.pump(const Duration(milliseconds: 100));
  expect(tester.takeException(), isNull);
  await expectLater(
    find.byKey(key),
    matchesGoldenFile('$_goldenRoot/$goldenName.png'),
  );
  await _copyToArtifacts(goldenName);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(ensureShellGoldenFonts);
  tearDown(LpcWarriorPaperdollFlags.resetForTest);

  for (final tier in LpcWarriorGearTier.values) {
    final slug = LpcWarriorGearTierResolver.folder(tier);

    testWidgets('LPC hub artifact $slug', (tester) async {
      bindA56View(tester);
      final key = GlobalKey(debugLabel: 'lpc-hub-$slug');
      final director = await _hubDirector(tier, lpc: true);
      addTearDown(director.dispose);
      await _captureHomeShell(
        tester,
        director,
        key: key,
        goldenName: 'lpc_${slug}_hub',
        fight: false,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('LPC fight artifact $slug', (tester) async {
      bindA56View(tester);
      final key = GlobalKey(debugLabel: 'lpc-fight-$slug');
      final director = await _fightDirector(tier, lpc: true);
      addTearDown(director.dispose);
      await _captureHomeShell(
        tester,
        director,
        key: key,
        goldenName: 'lpc_${slug}_fight',
        fight: true,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('LPC fight artifact flag off', (tester) async {
    bindA56View(tester);
    final key = GlobalKey(debugLabel: 'lpc-flag-off');
    final director = await _fightDirector(LpcWarriorGearTier.none, lpc: false);
    addTearDown(director.dispose);
    await _captureHomeShell(
      tester,
      director,
      key: key,
      goldenName: 'lpc_flag_off_fight',
      fight: true,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
@Tags(['artifact'])
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/menu_router.dart';
import 'package:idle_party/models/hero.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/models/loot.dart';
import 'package:idle_party/ui/hero_doll_sprite.dart';
import 'package:idle_party/ui/shell/menu_surface.dart';
import 'package:idle_party/ui/spatial_dungeon_view.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_flags.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_tier.dart';

import '../shell_golden_harness.dart';
import '../support/role_icons_fight_harness.dart';

const _out = '/opt/cursor/artifacts';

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
  while (sw.elapsedMilliseconds < 20000) {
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

Future<ui.Image> _captureBoundary(
  WidgetTester tester,
  GlobalKey key, {
  required bool waitForDolls,
}) async {
  if (waitForDolls) {
    await settleGoldenImages(tester);
    await _pumpUntilDolls(tester);
  } else {
    await pumpGoldenFrames(tester, ms: 80);
  }
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 2));
  return image!;
}

Future<void> _writeShot(
  WidgetTester tester,
  GlobalKey key,
  String fileName, {
  bool waitForDolls = true,
}) async {
  final img = await _captureBoundary(tester, key, waitForDolls: waitForDolls);
  final png = await tester.runAsync(
    () => img.toByteData(format: ui.ImageByteFormat.png),
  );
  final file = File('$_out/$fileName.png');
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(png!.buffer.asUint8List());
  img.dispose();
  expect(file.lengthSync(), greaterThan(8000));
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

/// Same tile positions for every tier so tank crops pixel-diff by armour only.
void _pinLpcArtifactFightFrame(GameDirector director) {
  final world = director.spatial;
  if (world == null) return;
  world.combatPace = 0;
  for (final e in world.enemies) {
    e.hp = 0;
    e.dormant = true;
    e.vx = 0;
    e.vy = 0;
  }
  world.floaters.clear();
  world.bursts.clear();
  const pin = <String, (double x, double y)>{
    'Aegis': (51.5, 6.0),
    'Vale': (50.75, 6.15),
    'Blaze': (52.2, 5.95),
    'Fang': (52.6, 6.05),
    'Storm': (51.9, 6.25),
  };
  for (final h in world.heroes) {
    if (h.isPet) continue;
    final p = pin[h.name];
    if (p != null) {
      h.x = p.$1;
      h.y = p.$2;
    }
    h.vx = 0;
    h.vy = 0;
    h.hitFlash = 0;
  }
}

Future<GameDirector> _hubDirector(LpcWarriorGearTier tier) async {
  return withShellGoldenWeek(() async {
    LpcWarriorPaperdollFlags.setDebugSessionForTest(true);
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

Future<void> _captureHub(
  WidgetTester tester,
  GameDirector director,
  GlobalKey key,
  String baseName,
) async {
  final router = MenuRouter();
  addTearDown(router.dispose);
  router.open(MenuRoute.gear);
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: shellGoldenScaffold(
        SizedBox(
          height: 720,
          child: Stack(
            children: [
              MenuSurface(
                director: director,
                router: router,
                home: true,
              ),
            ],
          ),
        ),
      ),
    ),
  );
  director.clearToast();
  await pumpGoldenFrames(tester, ms: 300);
  expect(find.byType(HeroDollSprite), findsWidgets);
  expect(tester.takeException(), isNull);
  await _writeShot(tester, key, baseName);
}

Future<void> _captureFight(
  WidgetTester tester,
  GameDirector director,
  GlobalKey key,
  String baseName,
) async {
  final router = MenuRouter();
  addTearDown(router.dispose);
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: shellGoldenScaffold(
        SizedBox(
          height: 480,
          width: 360,
          child: SpatialDungeonView(
            director: director,
            cameraTopInset: 12,
            cameraBottomInset: 72,
          ),
        ),
      ),
    ),
  );
  director.clearToast();
  await waitForFightChrome(tester, director);
  stageFightHitProof(director);
  _pinLpcArtifactFightFrame(director);
  expect(find.byType(SpatialDungeonView), findsOneWidget);
  await pumpGoldenFrames(tester, ms: 400);
  director.clearToast();
  expect(tester.takeException(), isNull);
  await _writeShot(tester, key, baseName, waitForDolls: false);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(ensureShellGoldenFonts);
  tearDown(LpcWarriorPaperdollFlags.resetForTest);

  testWidgets(
    'LPC hub artifacts (gear dolls)',
    (tester) async {
      bindA56View(tester);
      Directory(_out).createSync(recursive: true);
      for (final tier in LpcWarriorGearTier.values) {
        final slug = LpcWarriorGearTierResolver.folder(tier);
        final hubDir = await _hubDirector(tier);
        await _captureHub(
          tester,
          hubDir,
          GlobalKey(debugLabel: 'hub-$slug'),
          'lpc_${slug}_hub',
        );
        hubDir.dispose();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      }
    },
    timeout: const Timeout(Duration(minutes: 12)),
  );

  testWidgets(
    'LPC fight artifacts + pixel-diff self-check',
    (tester) async {
      bindA56View(tester);
      Directory(_out).createSync(recursive: true);

      for (final tier in LpcWarriorGearTier.values) {
        final slug = LpcWarriorGearTierResolver.folder(tier);
        final fightDir = await _fightDirector(tier, lpc: true);
        await _captureFight(
          tester,
          fightDir,
          GlobalKey(debugLabel: 'fight-$slug'),
          'lpc_${slug}_fight',
        );
        fightDir.dispose();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      }

      final offDir = await _fightDirector(LpcWarriorGearTier.high, lpc: false);
      await _captureFight(
        tester,
        offDir,
        GlobalKey(debugLabel: 'off-fight'),
        'lpc_flag_off_fight',
      );
      offDir.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));

      final result = Process.runSync(
        'python3',
        ['tool/lpc_warrior/postprocess_artifacts.py'],
        workingDirectory: '/agent/repos/Idle-Party',
      );
      expect(result.stderr, isEmpty, reason: result.stderr);
      expect(result.exitCode, 0, reason: result.stdout);
      expect(File('$_out/lpc_pixel_diff_report.txt').existsSync(), isTrue);
    },
    timeout: const Timeout(Duration(minutes: 25)),
  );
}
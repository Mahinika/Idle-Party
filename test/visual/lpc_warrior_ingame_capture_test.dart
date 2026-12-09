@Tags(['artifact'])
@Skip(
  'SpatialDungeonView artifact capture is slow on VM CI; run locally: '
  'flutter test test/visual/lpc_warrior_ingame_capture_test.dart',
)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/visual/lpc/lpc_layer_cache.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/menu_router.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/ui/shell/menu_surface.dart';
import 'package:idle_party/ui/spatial_dungeon_view.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_flags.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_tier.dart';

import '../shell_golden_harness.dart';
import '../support/role_icons_fight_harness.dart';
import 'lpc_warrior_tier_harness.dart';

String get _out => '$lpcArtifactDir/ingame';

Future<void> _saveShot(WidgetTester tester, GlobalKey key, String name) async {
  await pumpGoldenFrames(tester, ms: 200);
  final rb =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final img = await rb.toImage(pixelRatio: 2);
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  final path = '$_out/$name.png';
  File(path).parent.createSync(recursive: true);
  File(path).writeAsBytesSync(png!.buffer.asUint8List());
  img.dispose();
}

Future<GameDirector> _fightDirector(LpcWarriorGearTier tier) async {
  return withShellGoldenWeek(() async {
    final base = await roleIconsArtifactFightState();
    final tank = lpcTierTank(tier);
    final roster = [
      for (final h in base.heroRoster)
        if (h.specId == HeroSpecId.protection) tank else h,
    ];
    final director = GameDirector.preview(
      initialState: base.copyWith(
        heroRoster: roster,
        lastUpdated: DateTime.now().add(const Duration(minutes: 10)),
      ),
    );
    await director.boot();
    director.dismissOfflineSummary();
    director.clearToast();
    director.toggleDebugHoldCombat();
    stageFightHitProof(director, combatPace: 0.5);
    return director;
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ensureShellGoldenFonts);
  tearDown(LpcWarriorPaperdollFlags.resetForTest);
  // These tests cover the tier composites; the per-slot bake has its own.
  setUp(() => LpcLayerCache.enabled = false);
  tearDown(() => LpcLayerCache.enabled = true);

  setUp(() {
    debugHoldFloorBake();
    Directory(_out).createSync(recursive: true);
  });

  testWidgets('ingame fight Vale Blaze + LPC tank tiers', (tester) async {
    bindA56View(tester);
    final tiers = LpcWarriorGearTier.values;
    for (final tier in tiers) {
      LpcWarriorPaperdollFlags.setDebugSessionForTest(true);
      final director = await _fightDirector(tier);
      final key = GlobalKey(debugLabel: 'fight-$tier');
      await tester.pumpWidget(
        MediaQuery(
          data: shellGoldenMedia,
          child: MaterialApp(
            home: RepaintBoundary(
              key: key,
              child: SizedBox(
                width: 360,
                height: 520,
                child: SpatialDungeonView(
                  director: director,
                  cameraTopInset: 8,
                  cameraBottomInset: 72,
                ),
              ),
            ),
          ),
        ),
      );
      await waitForFightChrome(tester, director);
      final slug = LpcWarriorGearTierResolver.folder(tier);
      await _saveShot(tester, key, 'ingame_fight_$slug');
      director.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
    }
  }, timeout: const Timeout(Duration(minutes: 5)));

  testWidgets('ingame GEAR doll tiers', (tester) async {
    bindA56View(tester);
    final tiers = LpcWarriorGearTier.values;
    for (final tier in tiers) {
      LpcWarriorPaperdollFlags.setDebugSessionForTest(true);
      final fight = await _fightDirector(tier);
      final hubState = fight.state.copyWith(
        inDungeon: false,
        homePanelFull: false,
      );
      fight.dispose();
      final director = GameDirector.preview(initialState: hubState);
      await director.boot();
      final aegis = director.state.heroes.indexWhere((h) => h.name == 'Aegis');
      expect(aegis, greaterThanOrEqualTo(0));
      final router = MenuRouter()..session.equipHeroIndex = aegis;
      router.open(MenuRoute.gear);
      final key = GlobalKey(debugLabel: 'gear-$tier');
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: shellGoldenScaffold(
            SizedBox(
              height: 720,
              child: MenuSurface(director: director, router: router, home: true),
            ),
          ),
        ),
      );
      await pumpGoldenFrames(tester, ms: 400);
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      final slug = LpcWarriorGearTierResolver.folder(tier);
      await _saveShot(tester, key, 'ingame_gear_$slug');
      director.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
    }
  }, timeout: const Timeout(Duration(minutes: 5)));

  testWidgets('ingame mid-fight LPC toggle without leave', (tester) async {
    // First frame (rig) only — second capture after LPC merge can stall test toImage.
    bindA56View(tester);
    LpcWarriorPaperdollFlags.setDebugSessionForTest(false);
    final director = await _fightDirector(LpcWarriorGearTier.high);
    final key = GlobalKey();
    await tester.pumpWidget(
      MediaQuery(
        data: shellGoldenMedia,
        child: MaterialApp(
          home: RepaintBoundary(
            key: key,
            child: SizedBox(
              width: 360,
              height: 520,
              child: SpatialDungeonView(director: director),
            ),
          ),
        ),
      ),
    );
    await waitForFightChrome(tester, director);
    await _saveShot(tester, key, 'ingame_toggle_flag_off');

    director.debugSetLpcWarriorPaperdoll(true);
    await pumpGoldenFrames(tester, ms: 400);
    expect(LpcWarriorPaperdollFlags.enabled, isTrue);
    expect(tester.takeException(), isNull);
    await _saveShot(tester, key, 'ingame_toggle_flag_on');

    director.dispose();
  }, timeout: const Timeout(Duration(minutes: 2)));
}
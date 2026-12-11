@Tags(['artifact'])
@Skip(
  'Manual A56 PR assets only — run tool/capture_fight_clutter_boss_scale.sh',
)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/dungeon_generator.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/home_layout.dart';
import 'package:idle_party/core/meta_systems.dart';
import 'package:idle_party/models/dungeon_room.dart';
import 'package:idle_party/models/enemy.dart';
import 'package:idle_party/models/vfx_quality.dart';
import 'package:idle_party/spatial/spatial_combat.dart';
import 'package:idle_party/ui/spatial_dungeon_view.dart';

import '../../tool/store_listing/export_showcase_save_test.dart';
import '../shell_golden_harness.dart';

Future<void> _bootFightQuiet(GameDirector director) async {
  await director.boot();
  director.dismissOfflineSummary();
  director.clearToast();
}

GameState _freezeFightClock(GameState state) => state.copyWith(
  lastUpdated: DateTime.now().add(const Duration(minutes: 10)),
);

String get _outDir =>
    Platform.environment['FIGHT_CLUTTER_OUT'] ??
    '/cursor/stores/bc-c6caef14-ddab-4a9b-908e-742cff0f6eef/media/fight-clutter-a56';

String get _snapshot =>
    Platform.environment['SCALE_SNAPSHOT'] ?? 'after';

Future<void> _saveShot(WidgetTester tester, GlobalKey key, String fileName) async {
  await pumpGoldenFrames(tester, ms: 200);
  final rb =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final img = await rb.toImage(pixelRatio: 3.0);
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  final dir = Directory(_outDir);
  dir.createSync(recursive: true);
  final path = '${dir.path}/$fileName';
  File(path).writeAsBytesSync(png!.buffer.asUint8List());
  img.dispose();
  // ignore: avoid_print
  print('wrote $path');
}

GameState _hellFightState(RoomType roomType) {
  final base = showcaseCombatState(
    dungeonId: 'hell',
    floorNumber: 12,
    roomType: roomType,
    enemyCount: roomType == RoomType.boss ? 1 : 8,
  );
  return shellGoldenWithoutTutorial(
    base.copyWith(
      homeLayout: HomeLayout.home,
      homePanelFull: true,
      vfxQuality: VfxQuality.full,
      combatNumbersDensity: base.combatNumbersDensity,
      dungeonViewCols: 16,
      seenChangelogVersion: MetaSystems.currentVersion,
      metaDepth: base.metaDepth.copyWith(reviewPrompted: true),
      seenTips: const [
        'first_run',
        'hub_enter',
        'godhand',
        'farm_push',
        'kit_abilities',
        'bag',
        'forge',
        'sanctuary',
      ],
    ),
  );
}

Future<GameDirector> _hellDirector(RoomType roomType) {
  return withShellGoldenWeek(() async {
    final director = GameDirector.preview(
      initialState: _freezeFightClock(_hellFightState(roomType)),
    );
    await _bootFightQuiet(director);
    director.toggleDebugHoldCombat();
    _frameFocalEnemy(director, roomType == RoomType.boss);
    return director;
  });
}

void _frameFocalEnemy(GameDirector director, bool boss) {
  final world = director.spatial;
  if (world == null) return;
  world.floaters.clear();
  world.bursts.clear();
  SpatialActor? focal;
  for (final e in world.enemies) {
    if (e.dormant || e.hp <= 0) continue;
    if (boss && e.role == EnemyRole.boss) focal = e;
    if (!boss && e.role == EnemyRole.elite) focal = e;
  }
  for (final e in world.enemies) {
    if (e.dormant) continue;
    if (boss && e.role != EnemyRole.boss) e.hp = 0;
    if (!boss && e.role == EnemyRole.boss) e.hp = 0;
  }
  focal ??= world.enemies.cast<SpatialActor?>().firstWhere(
    (e) => e != null && !e.dormant && e.hp > 0,
    orElse: () => null,
  );
  if (focal == null) return;
  focal
    ..hp = focal.maxHp
    ..hitFlash = 0
    ..attackFlash = 0;
  var heroes = world.heroes.where((h) => !h.isPet && h.hp > 0).toList();
  if (heroes.isEmpty) return;
  for (var i = 0; i < heroes.length; i++) {
    final h = heroes[i];
    h
      ..x = focal.x - 2.2 - i * 0.35
      ..y = focal.y + 0.4 + (i % 2) * 0.25
      ..hitFlash = 0;
  }
}

Future<void> _captureFight(
  WidgetTester tester, {
  required RoomType roomType,
  required String kind,
}) async {
  debugHoldFloorBake();
  bindA56View(tester);
  final director = await _hellDirector(roomType);
  final key = GlobalKey(debugLabel: 'hell-$kind');
  await tester.pumpWidget(
    MediaQuery(
      data: shellGoldenMedia,
      child: MaterialApp(
        home: RepaintBoundary(
          key: key,
          child: SizedBox(
            width: 360,
            height: 780,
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
  director.clearToast();
  await _saveShot(tester, key, '$kind-$_snapshot.png');
  director.dispose();
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ensureShellGoldenFonts);
  setUp(() {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    debugReleaseFloorBake();
  });

  testWidgets('Hell Gate boss A56 scale $_snapshot', (tester) async {
    await _captureFight(tester, roomType: RoomType.boss, kind: 'boss');
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('Hell Gate elite A56 scale $_snapshot', (tester) async {
    await _captureFight(
      tester,
      roomType: RoomType.elite,
      kind: 'elite',
    );
  }, timeout: const Timeout(Duration(minutes: 3)));
}
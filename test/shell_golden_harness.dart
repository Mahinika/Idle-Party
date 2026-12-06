import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/home_layout.dart';
import 'package:idle_party/core/tutorial_progress.dart';
import 'package:idle_party/core/meta_systems.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/models/combat_numbers_density.dart';
import 'package:idle_party/models/vfx_quality.dart';
import 'package:idle_party/spatial/combat_floater_layout.dart';
import 'package:idle_party/spatial/spatial_combat.dart';
import 'package:idle_party/ui/meta/offline_welcome.dart';
import 'package:idle_party/ui/confirm_dialogs.dart';
import 'package:idle_party/ui/theme.dart';

import 'support/role_icons_fight_harness.dart';

/// Fixed clock for stable goldens.
final DateTime shellGoldenNow = DateTime.utc(2026, 8, 22, 14);

String get shellGoldenRoot =>
    const String.fromEnvironment('GOLDEN_ROOT', defaultValue: 'goldens/after');

Future<void> ensureShellGoldenFonts() async {
  await GameTheme.loadGlyphFallback();
  await GoogleFonts.pendingFonts([
    GoogleFonts.pressStart2p(fontSize: 12),
    GoogleFonts.vt323(fontSize: 17, fontWeight: FontWeight.w600),
    GoogleFonts.cinzel(fontSize: 18, fontWeight: FontWeight.w700),
    GoogleFonts.vt323TextTheme(ThemeData.dark().textTheme),
  ]);
}

void bindA56View(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Test APK viewport: 1080×2340 physical ≈ 411×891 dp (Samsung A56 playtest).
void bindA56PlaytestView(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 1080 / 411;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

MediaQueryData get a56PlaytestMedia => const MediaQueryData(
  size: Size(411, 891),
  textScaler: TextScaler.linear(1),
  padding: EdgeInsets.only(top: 24, bottom: 24),
);

MediaQueryData get shellGoldenMedia => const MediaQueryData(
  size: Size(360, 780),
  textScaler: TextScaler.linear(1),
  padding: EdgeInsets.only(top: 24, bottom: 24),
);

GameState _quietHubState() {
  final base = GameLogic.createInitialState(now: shellGoldenNow);
  final offerStart = DateTime.now().toUtc().millisecondsSinceEpoch - 3600000;
  return base.copyWith(
    bossVictories: 1,
    vfxQuality: VfxQuality.minimal,
    seenChangelogVersion: MetaSystems.currentVersion,
    metaDepth: base.metaDepth.copyWith(
      reviewPrompted: true,
      notifyOptIn: true,
      shopOfferStartedMs: offerStart,
      shopStarterClaimed: false,
    ),
  );
}

GameDirector hubGoldenDirector() =>
    GameDirector.preview(initialState: _quietHubState());

GameDirector shopGoldenDirector() => hubGoldenDirector();

GameDirector gearGoldenDirector() {
  final state = _quietHubState().copyWith(
    ascensionLevel: 5,
    highestDungeonCleared: 3,
  );
  return GameDirector.preview(initialState: state);
}

GameDirector scrollsGoldenDirector() => hubGoldenDirector();

GameDirector homeShellGoldenDirector() {
  final state = GameLogic.enterDungeon(
    _quietHubState().copyWith(
      homeLayout: HomeLayout.home,
      homePanelFull: false,
    ),
  );
  return GameDirector.preview(initialState: state);
}

GameDirector homeShellFullGoldenDirector() {
  final state = GameLogic.enterDungeon(
    _quietHubState().copyWith(homeLayout: HomeLayout.home, homePanelFull: true),
  );
  return GameDirector.preview(initialState: state);
}

Future<GameDirector> homeShellFullFightGoldenDirector() async {
  return withShellGoldenWeek(() async {
    final director = GameDirector.preview(
      initialState: _freezeFightClock(
        GameLogic.enterDungeon(
          _quietHubState().copyWith(
            homeLayout: HomeLayout.home,
            homePanelFull: true,
          ),
        ),
      ),
    );
    await _bootFightQuiet(director);
    return director;
  });
}

GameDirector goldSheetGoldenDirector() {
  return GameDirector.preview(
    initialState: _quietHubState().copyWith(
      ascensionLevel: 3,
      bossVictories: 2,
      highestDungeonCleared: 2,
      highestFloorCleared: 3,
      gold: 18000,
    ),
  );
}

GameDirector forgeInlineGoldenDirector() {
  final state = GameLogic.enterDungeon(
    _quietHubState().copyWith(
      homeLayout: HomeLayout.home,
      homePanelFull: false,
      gold: 12000,
      highestFloorCleared: 4,
      bossVictories: 2,
    ),
  );
  return GameDirector.preview(initialState: state);
}

GameDirector essenceSheetGoldenDirector() {
  return GameDirector.preview(
    initialState: _quietHubState().copyWith(
      ascensionLevel: 2,
      essence: 240,
      bossVictories: 2,
      highestFloorCleared: 4,
    ),
  );
}

GameDirector marketGoldenDirector() {
  final director = GameDirector.preview(
    initialState: _quietHubState().copyWith(
      ascensionLevel: 2,
      bossVictories: 2,
      highestFloorCleared: 4,
      gold: 25000,
    ),
  );
  director.ensureMarketListings();
  return director;
}

GameDirector questsGoldenDirector() {
  return GameDirector.preview(
    initialState: _quietHubState().copyWith(
      ascensionLevel: 1,
      bossVictories: 2,
      highestFloorCleared: 3,
    ),
  );
}

GameDirector settingsGoldenDirector() => hubGoldenDirector();

/// ISO week pinned so KEY sheet goldens do not drift with the calendar.
const String shellGoldenWeeklyKey = '2026-W46';

/// Last day of [shellGoldenWeeklyKey], the week the existing fight goldens
/// were generated. `boot` and `enterDungeon` roll the weekly contract from
/// the machine clock, so fight shots must pin that clock or they drift
/// every Monday.
final DateTime shellGoldenWeekNow = DateTime.utc(2026, 11, 15, 12);

/// Pins [GameLogic.debugNow] for fight golden setup, then restores it.
Future<T> withShellGoldenWeek<T>(Future<T> Function() body) async {
  final prior = GameLogic.debugNow;
  GameLogic.debugNow = shellGoldenWeekNow;
  try {
    return await body();
  } finally {
    GameLogic.debugNow = prior;
  }
}

/// Fight and sheet goldens are not tutorial shots — quiet the overlay.
GameState shellGoldenWithoutTutorial(GameState s) => s.copyWith(
  tutorialProgress: TutorialProgress.existingGame.copyWith(
    status: TutorialStatus.skipped,
    started: true,
    fastForwarded: true,
    settled: [...TutorialSteps.chain],
  ),
);

/// SPLIT FORGE/CAMP/MARKET tabs expose [Semantics] labels — prefer over
/// [find.text] so a 640px-tall view does not tap a covered label.
Future<void> tapSemanticsLabel(WidgetTester tester, Pattern label) async {
  final semanticsHandle = tester.ensureSemantics();
  tester.semantics.tap(find.semantics.byLabel(label));
  semanticsHandle.dispose();
}

Future<void> tapUpgradePanelTab(WidgetTester tester, String label) async {
  // HomeShell mutes SPLIT fight/panel taps briefly after dungeon entry.
  await tester.pump(const Duration(milliseconds: 400));
  // Short SPLIT viewports: fight ink can cover tab faces; semantics tap matches
  // TalkBack and still runs the tab's onTap.
  await tapSemanticsLabel(tester, label);
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

GameState endgamePartyGoldenState() {
  final base = _quietHubState().copyWith(
    ascensionLevel: 8,
    bossVictories: 10,
    highestFloorCleared: 24,
  );
  return base.copyWith(
    heroes: [
      for (final h in base.heroes) h.copyWith(level: GameLogic.maxHeroLevel),
    ],
    metaDepth: base.metaDepth.copyWith(
      gauntletBestFloor: 12,
      weeklyKey: shellGoldenWeeklyKey,
    ),
  );
}

GameDirector endgameHubGoldenDirector() =>
    GameDirector.preview(initialState: endgamePartyGoldenState());

GameDirector gauntletDialogGoldenDirector() => endgameHubGoldenDirector();

Future<void> showGauntletDialogGolden(
  WidgetTester tester,
  GameDirector director,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => confirmGauntletRun(context, director),
          child: const Text('open gauntlet'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open gauntlet'));
  await pumpGoldenFrames(tester);
}

Future<void> showRiftDialogGolden(
  WidgetTester tester,
  GameDirector director,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => confirmRiftRun(context, director),
          child: const Text('open rift'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open rift'));
  await pumpGoldenFrames(tester);
}

Future<void> showGreaterRiftDialogGolden(
  WidgetTester tester,
  GameDirector director,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => confirmGreaterRiftRun(context, director),
          child: const Text('open gr'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open gr'));
  await pumpGoldenFrames(tester);
}

/// Boot reads the machine clock. A fixture stamped at [shellGoldenNow] would
/// look months away and open Welcome Back over the cave. A clock a few
/// minutes ahead makes that gap negative, so catch-up is a no-op.
GameState _freezeFightClock(GameState state) => state.copyWith(
  lastUpdated: DateTime.now().add(const Duration(minutes: 10)),
);

Future<void> _bootFightQuiet(GameDirector director) async {
  await director.boot();
  director.dismissOfflineSummary();
  director.clearToast();
}

Future<GameDirector> homeShellFightGoldenDirector() async {
  return withShellGoldenWeek(() async {
    final director = GameDirector.preview(
      initialState: _freezeFightClock(
        GameLogic.enterDungeon(
          _quietHubState().copyWith(
            homeLayout: HomeLayout.home,
            homePanelFull: false,
          ),
        ),
      ),
    );
    await _bootFightQuiet(director);
    return director;
  });
}

/// Five heroes on the home fight seam — README fight thumbnail.
Future<GameDirector> homeShellFiveHeroFightGoldenDirector() async {
  final state = await roleIconsArtifactFightState();
  final director = GameDirector.preview(initialState: state);
  await _bootFightQuiet(director);
  return director;
}

Future<GameDirector> fightGoldenDirector() async {
  return withShellGoldenWeek(() async {
    final base = GameLogic.createInitialState(now: shellGoldenNow);
    final director = GameDirector.preview(
      initialState: _freezeFightClock(
        base.copyWith(
          highestFloorCleared: 1,
          bossVictories: 1,
          vfxQuality: VfxQuality.minimal,
          seenChangelogVersion: MetaSystems.currentVersion,
          metaDepth: base.metaDepth.copyWith(
            lifetimeFloorClears: 1,
            reviewPrompted: true,
          ),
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
      ),
    );
    await _bootFightQuiet(director);
    director.enterDungeon();
    return director;
  });
}

/// Fixed floor plus a melee hit, a dead foe, and a gold floater.
/// Welcome Back stays on its own golden.
Future<GameDirector> fightHitGoldenDirector({
  VfxQuality vfx = VfxQuality.full,
  CombatNumbersDensity combatNumbersDensity = CombatNumbersDensity.fewer,
  int combatPace = 1,
}) async {
  return withShellGoldenWeek(() async {
    final prior = GameLogic.random;
    GameLogic.random = Random(7);
    try {
      var base = GameLogic.createInitialState(now: shellGoldenNow);
      final roster = [
        for (final h in base.heroRoster)
          if (h.specId == HeroSpecId.fire) h.copyWith(name: 'Blaze') else h,
      ];
      base = base.copyWith(heroRoster: roster);
      final quiet = shellGoldenWithoutTutorial(
        base.copyWith(
          homeLayout: HomeLayout.home,
          homePanelFull: true,
          vfxQuality: vfx,
          combatNumbersDensity: combatNumbersDensity,
          combatPace: combatPace,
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
      // A settings skip stays off. A plain skip reopens on boot, which
      // would paint the watch card over the combat-number shot.
      final director = GameDirector.preview(
        initialState: _freezeFightClock(
          quiet.copyWith(
            tutorialProgress: quiet.tutorialProgress.copyWith(
              skippedViaSettings: true,
            ),
          ),
        ),
      );
      await _bootFightQuiet(director);
      SpatialCombat.combatNumbersDensity = combatNumbersDensity;
      director.enterDungeon();
      return director;
    } finally {
      GameLogic.random = prior;
    }
  });
}

SpatialActor? _spatialHero(SpatialWorld world, String name) {
  for (final h in world.heroes) {
    if (!h.isPet && h.name == name && h.hp > 0) return h;
  }
  return null;
}

/// Busy fight floaters for goldens — must run after fight chrome is ready.
void stageFightHitProof(GameDirector director, {double combatPace = 1}) {
  final world = director.spatial;
  if (world == null) return;
  SpatialCombat.combatNumbersDensity = director.state.combatNumbersDensity;
  world.combatPace = combatPace;
  if (combatPace >= 2 && director.state.combatPace < 2) {
    director.debugSetCombatPace(2);
  }
  world.floaters.clear();
  world.bursts.clear();

  final aegis = _spatialHero(world, 'Aegis');
  final vale = _spatialHero(world, 'Vale');
  final blaze = _spatialHero(world, 'Blaze');
  final anchor = aegis ?? world.heroes.firstWhere((h) => !h.isPet);
  anchor.hitFlash = 0.12;

  SpatialActor? foe;
  for (final e in world.enemies) {
    if (e.hp > 0 && !e.dormant) {
      foe = e;
      break;
    }
  }
  foe ??= world.enemies.isEmpty ? null : world.enemies.first;
  if (foe == null) return;

  foe
    ..hp = 0
    ..x = anchor.x + 0.85
    ..y = anchor.y + 0.1;

  world.bursts.add(
    SpatialBurst(x: foe.x, y: foe.y, life: 3, argb: 0xFFFFC14A, radius: 0.8),
  );

  const hold = 4.0;
  if (vale != null) {
    SpatialCombat.spawnFloater(
      world,
      x: vale.x,
      y: vale.y,
      text: '+14',
      argb: SpatialCombat.floaterHeal,
      life: hold,
      priority: 2,
      onActor: anchor,
      creditActor: vale,
    );
    SpatialCombat.spawnFloater(
      world,
      x: vale.x,
      y: vale.y,
      text: '+9',
      argb: SpatialCombat.floaterHeal,
      life: hold,
      priority: 2,
      onActor: blaze ?? anchor,
      creditActor: vale,
    );
  }

  SpatialCombat.spawnFloater(
    world,
    x: foe.x,
    y: foe.y,
    text: '18',
    argb: SpatialCombat.floaterDamage,
    life: hold,
    priority: 1,
    onActor: foe,
    creditActor: aegis ?? anchor,
  );
  SpatialCombat.spawnFloater(
    world,
    x: anchor.x,
    y: anchor.y,
    text: '11',
    argb: SpatialCombat.floaterDamage,
    life: hold,
    priority: 1,
    onActor: anchor,
  );

  if (blaze != null) {
    SpatialCombat.spawnFloater(
      world,
      x: foe.x,
      y: foe.y,
      text: '42',
      argb: SpatialCombat.floaterDamage,
      life: hold,
      priority: 2,
      onActor: foe,
      creditActor: blaze,
    );
    world.combatElapsed += CombatFloaterLayout.mergeWindowSec + 0.05;
    SpatialCombat.spawnFloater(
      world,
      x: foe.x,
      y: foe.y,
      text: '12',
      argb: SpatialCombat.floaterDamage,
      life: hold,
      priority: 1,
      onActor: foe,
      creditActor: blaze,
    );
    SpatialCombat.spawnFloater(
      world,
      x: blaze.x,
      y: blaze.y,
      text: 'DODGE',
      argb: 0xFF90E0A0,
      life: hold,
      priority: 2,
      onActor: blaze,
    );
  }

  SpatialCombat.spawnFloater(
    world,
    x: foe.x,
    y: foe.y,
    text: '+3g',
    argb: 0xFFFFE08A,
    life: hold,
    priority: 1,
    onActor: foe,
  );

  for (final f in world.floaters) {
    f.spawnAt = world.combatElapsed;
  }
  director.setUiPaused(true);
  director.bumpCombatPaintFrame();
}

/// High max-HP enemy: `8` is under the 2% Fewer cap, `28` clears it.
void stageFewerHpCapProof(GameDirector director) {
  final world = director.spatial;
  if (world == null) return;
  SpatialCombat.combatNumbersDensity = director.state.combatNumbersDensity;
  world.floaters.clear();
  world.bursts.clear();

  final hero = _spatialHero(world, 'Aegis') ??
      world.heroes.firstWhere((h) => !h.isPet);
  SpatialActor? foe;
  for (final e in world.enemies) {
    if (!e.dormant) {
      foe = e;
      break;
    }
  }
  foe ??= world.enemies.first;
  foe
    ..maxHp = 1000
    ..hp = 800
    ..x = hero.x + 0.85
    ..y = hero.y;

  const hold = 4.0;
  SpatialCombat.spawnFloater(
    world,
    x: foe.x,
    y: foe.y,
    text: '8',
    argb: SpatialCombat.floaterDamage,
    life: hold,
    priority: 0,
    onActor: foe,
    creditActor: hero,
  );
  // Past the merge window so 8 and 28 stay separate and Fewer can hide 8.
  world.combatElapsed += CombatFloaterLayout.mergeWindowSec + 0.01;
  SpatialCombat.spawnFloater(
    world,
    x: foe.x,
    y: foe.y,
    text: '28',
    argb: SpatialCombat.floaterDamage,
    life: hold,
    priority: 0,
    onActor: foe,
    creditActor: hero,
  );

  for (final f in world.floaters) {
    f.spawnAt = world.combatElapsed;
  }
  director.setUiPaused(true);
  director.bumpCombatPaintFrame();
}

/// Sets the docked fight ticker line used in ticker shell goldens.
void stageFightTickerLine(GameDirector director) {
  director.showToast('Aegis unlocked Charge · Equipped Spark Cloth', life: 30);
}

OfflineProgressResult welcomeBackGoldenSummary(GameState state) {
  return OfflineProgressResult(
    state: state.copyWith(bossVictories: 1),
    secondsApplied: 3600,
    goldGained: 1280,
    essenceGained: 2,
    roomsCleared: 6,
    highestFloorDelta: 1,
    bossDelta: 0,
    secondsAway: 3600,
  );
}

Future<void> pumpGoldenFrames(WidgetTester tester, {int ms = 400}) async {
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

/// Decode every image on screen (Image widgets and box decoration images)
/// before a golden. Without it a shot shows the art or not depending on
/// whether an earlier test in the isolate already warmed the cache.
Future<void> settleGoldenImages(WidgetTester tester) async {
  for (var pass = 0; pass < 3; pass++) {
    final providers = <(ImageProvider, Element)>[];
    for (final e in find.byType(Image).evaluate()) {
      providers.add(((e.widget as Image).image, e));
    }
    for (final e in find.byType(DecoratedBox).evaluate()) {
      final deco = (e.widget as DecoratedBox).decoration;
      if (deco is BoxDecoration && deco.image != null) {
        providers.add((deco.image!.image, e));
      }
    }
    for (final e in find.byType(Container).evaluate()) {
      final deco = (e.widget as Container).decoration;
      if (deco is BoxDecoration && deco.image != null) {
        providers.add((deco.image!.image, e));
      }
    }
    await tester.runAsync(() async {
      for (final (provider, element) in providers) {
        await precacheImage(provider, element);
      }
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// A56 hub/shell shots need [Scaffold] so hub chrome [InkWell]s have Material.
Widget shellGoldenScaffold(Widget body) {
  return shellGoldenScaffoldAtTextScale(1.0, body);
}

Widget shellGoldenScaffoldAtTextScale(double textScale, Widget body) {
  return MediaQuery(
    data: shellGoldenMedia.copyWith(
      textScaler: TextScaler.linear(textScale),
    ),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(backgroundColor: GameTheme.ink, body: body),
    ),
  );
}

Future<void> waitForFightChrome(
  WidgetTester tester,
  GameDirector director,
) async {
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    if (director.dungeonTilesReady) {
      break;
    }
  }
  director.clearToast();
  await tester.pump(const Duration(milliseconds: 1600));
  await tester.pump();
}

Future<void> showWelcomeBackGolden(
  WidgetTester tester,
  GameDirector director,
) async {
  director.uiFeedback.presentOffline(welcomeBackGoldenSummary(director.state));
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showOfflineProgressDialog(context, director),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await pumpGoldenFrames(tester);
}

Future<void> expectShellGolden(
  WidgetTester tester,
  Finder finder,
  String name,
) {
  return expectLater(finder, matchesGoldenFile('$shellGoldenRoot/$name'));
}

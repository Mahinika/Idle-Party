import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/audio_assets.dart';
import 'package:idle_party/core/equipment_factory.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/home_layout.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/models/enemy.dart';
import 'package:idle_party/models/loot.dart';
import 'package:idle_party/models/dungeon_mode.dart';
import 'package:idle_party/models/dungeon_room.dart';
import 'package:idle_party/spatial/loot_glow_hold.dart';
import 'package:idle_party/spatial/spatial_combat.dart';
import 'package:idle_party/ui/loot_glow_layer.dart';
import 'package:idle_party/ui/dungeon_bar_layout.dart';
import 'package:idle_party/ui/dungeon_camera.dart';
import 'package:idle_party/ui/game_theme.dart';
import 'package:idle_party/ui/spatial_dungeon_view.dart';

import 'shell_golden_harness.dart';

/// Fingerprints captured on af28af0c before the picture change.
/// Economy, ids, and the next RNG call must stay identical.
/// The away bag and its next RNG call were re-read on 2026-12-10 (cave
/// mission hooks no longer burn combat RNG on calendar rolls).
/// Gold, XP, floors, and kills did not move. The glow layer is not in that path.
const _scriptStash =
    'ring_legendary_9_55444|legendary|37,neck_rare_1_51711|rare|13';
const _scriptNext = 879554511;
const _liveStash =
    'cloak_common_1_21651|common|5,neck_common_1_87526|common|5,'
    'cloak_common_1_20189|common|5,weapon_common_1_19893|common|5,'
    'trinket_common_1_20709|common|5,boots_common_1_65646|common|5';
const _liveNext = 827218393;
const _awayStash =
    'start_cinder_wpn|common|5,start_wall_trinket|common|5,'
    'start_wall_hands|common|5,start_cinder_neck|common|5,'
    'start_cinder_trinket|common|5,start_ward_cloak|common|5,'
    'start_cinder_legs|common|5';
const _awayNext = 677837061;
const _legendaryId = 'ring_legendary_9_55444';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SpatialCombat.colorblindMode = false;
  });

  test('epic glow paints under the party and the name clears the HP bar', () {
    final src = File('lib/ui/dungeon_tile_painter.dart').readAsStringSync();
    final glow = src.indexOf('paintLingeringEpicGround(');
    final actors = src.indexOf('paintDungeonActors(');
    final chip = src.indexOf('paintLingeringEpicChip(');
    final floaters = src.indexOf('paintDungeonFloaters(');
    expect(glow, greaterThan(0));
    expect(actors, greaterThan(glow));
    expect(chip, greaterThan(actors));
    expect(floaters, greaterThan(chip));
    expect(src.contains('paintLingeringEpicIcon('), isFalse);
    expect(src.contains('paintLingeringEpicLoot('), isFalse);
    const tile = 22.0;
    const center = Offset(180, 400);
    final barTop = DungeonBarLayout.top(
      centerY: center.dy,
      tile: tile,
      scale: DungeonBarLayout.lootClearScale,
    );
    final bar = Rect.fromLTWH(
      center.dx - tile * 0.4,
      barTop,
      tile * 0.8,
      DungeonBarLayout.barHeight(tile),
    );
    final name = DungeonBarLayout.lootNameChipRect(
      centerX: center.dx,
      centerY: center.dy,
      tile: tile,
      width: tile * 2.4,
      height: tile * 0.7,
    );
    expect(name.overlaps(bar), isFalse);
    expect(name.bottom, lessThanOrEqualTo(bar.top));
    expect(bar.top - name.bottom, greaterThanOrEqualTo(tile * 0.5));
  });

  test('camera taus and type scale stay put', () {
    expect(dungeonCamFollowTau, 0.05);
    expect(dungeonCamRetargetTau, 0.09);
    expect(GameTheme.typeScaleMax, 1.45);
    expect(AudioAssets.lootIdFor(LootRarity.legendary), 'loot_legendary');
    expect(AudioAssets.lootIdFor(LootRarity.epic), 'loot_epic');
    expect(combatLootLabelArgb(LootRarity.legendary), 0xFFFF8C40);
    expect(combatLootLabelArgb(LootRarity.epic), 0xFFCC77FF);
    final plate = GameTheme.lootNamePlate.withValues(alpha: 1);
    expect(
      _chipContrast(const Color(0xFFCC77FF), plate),
      greaterThanOrEqualTo(4.5),
    );
    SpatialCombat.colorblindMode = true;
    addTearDown(() => SpatialCombat.colorblindMode = false);
    expect(combatLootLabelArgb(LootRarity.legendary), isNot(0xFFFF8C40));
    expect(
      _chipContrast(Color(combatLootLabelArgb(LootRarity.epic)), plate),
      greaterThanOrEqualTo(4.5),
    );
    SpatialCombat.colorblindMode = false;
  });

  test('save keys match the af28af0c fixture', () {
    final fixture = File(
      'test/fixtures/save_keys_af28af0c.txt',
    ).readAsStringSync().trim().split('\n');
    final initial = GameLogic.createInitialState(
      now: DateTime.utc(2026, 12, 1),
    );
    expect(_jsonKeyPaths(initial.toJson()), fixture);
    final scripted = _scriptLegendaryDeath();
    final credited = scripted.step.state.toJson();
    expect(
      credited.keys.toList()..sort(),
      initial.toJson().keys.toList()..sort(),
    );
    final paths = _jsonKeyPaths(credited);
    expect(paths, containsAll(fixture));
    for (final path in paths) {
      final leaf = path.split('.').last;
      expect(leaf, isNot('banked'));
      expect(leaf, isNot('visualLinger'));
      expect(leaf, isNot('groundLoot'));
    }
  });

  test('same seed: drops, gold, XP, and the next RNG call stay identical', () {
    final scripted = _scriptLegendaryDeath();
    final state = scripted.step.state;
    expect(scripted.step.kills, 1);
    expect(scripted.step.goldFromKills, 1);
    expect(state.gold - scripted.goldBefore, 0);
    expect(_xp(state) - scripted.xpBefore, 51);
    expect(state.essence, 0);
    expect(_stashSig(state), _scriptStash);
    expect(GameLogic.random.nextInt(1 << 30), _scriptNext);

    final live = _liveFightSignature();
    expect(live.gold, 4);
    expect(live.xp, 96);
    expect(live.stash, _liveStash);
    expect(live.next, _liveNext);

    final away = _awaySignature();
    expect(away.rooms, 1);
    expect(away.kills, 13);
    expect(away.wipe, isFalse);
    expect(away.gold, 47);
    expect(away.xp, 36);
    expect(away.stash, _awayStash);
    expect(away.next, _awayNext);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test(
    'legendary stays visible after pickup credit and is already in the bag',
    () {
      // Credit uses the same near-hero / vacuum conditions as main. On a boss
      // that pickup is the step the boss dies, because melee range is 2.2 and
      // vacuum range is 2.35. The picture starts only after that credit. On
      // af28af0c the loot is gone before the step returns.
      final scripted = _scriptLegendaryDeath();
      final step = scripted.step;
      final pictured = step.world.groundLoot.where(
        (loot) => loot.drop.equipment?.id == _legendaryId,
      );
      expect(pictured, hasLength(1));
      expect(pictured.single.banked, isTrue);
      expect(pictured.single.visualLinger, combatLootPictureSec);
      expect(_countId(step.state, _legendaryId), 1);
      expect(
        step.world.floaters.any((floater) => floater.text == 'BOSS DOWN'),
        isTrue,
      );
      expect(
        step.world.floaters.any(
          (floater) =>
              floater.text.contains('g') &&
                  floater.text.toLowerCase().contains('xp'),
        ),
        isTrue,
      );
      expect(
        step.world.floaters.any(
          (floater) => floater.text == 'Ring' && floater.argb == 0xFFFF8C40,
        ),
        isTrue,
      );
      expect(
        _gearSparkNear(step.world, scripted.lootX, scripted.lootY),
        isFalse,
      );
      expect(step.lootPickups, greaterThan(0));
    },
  );

  test('epic uses the same picture and uncommon still vacuums', () {
    final epic = _scriptGearDeath(LootRarity.epic);
    final epicLoot = epic.step.world.groundLoot.where(
      (loot) => loot.drop.equipment?.id == epic.gear.id,
    );
    expect(epicLoot, hasLength(1));
    expect(epicLoot.single.banked, isTrue);
    expect(_countId(epic.step.state, epic.gear.id), 1);
    expect(_gearSparkNear(epic.step.world, epic.lootX, epic.lootY), isFalse);

    final uncommon = _scriptGearDeath(LootRarity.uncommon);
    expect(
      uncommon.step.world.groundLoot.where(
        (loot) => loot.drop.equipment?.id == uncommon.gear.id,
      ),
      isEmpty,
    );
    expect(_countId(uncommon.step.state, uncommon.gear.id), 1);
  });

  test('AFK vacuums a legendary the same step', () {
    final afk = _scriptGearDeath(LootRarity.legendary, afk: true);
    expect(
      afk.step.world.groundLoot.where(
        (loot) => loot.drop.equipment?.id == afk.gear.id,
      ),
      isEmpty,
    );
    expect(afk.step.world.groundLoot.where(combatLootPictureVisible), isEmpty);
    expect(_countId(afk.step.state, afk.gear.id), 1);
  });

  test('the picture ends with one green spark and does not grant again', () {
    final scripted = _scriptLegendaryDeath();
    var world = scripted.step.world;
    var state = scripted.step.state;
    world.exitHoldSec = 8;
    final before = _countId(state, _legendaryId);
    var sawPicture = false;
    var sawSpark = false;
    for (var i = 0; i < 45; i++) {
      final pictured = world.groundLoot.any(
        (loot) => loot.drop.equipment?.id == _legendaryId && loot.banked,
      );
      if (i == 20) {
        expect(pictured, isTrue);
        expect(_gearSparkNear(world, scripted.lootX, scripted.lootY), isFalse);
      }
      if (pictured) sawPicture = true;
      final step = SpatialCombat.step(world, state, dt: 0.05);
      world = step.world;
      state = step.state;
      expect(step.lootPickups, 0);
      final still = world.groundLoot.any(
        (loot) => loot.drop.equipment?.id == _legendaryId,
      );
      if (sawPicture && !still) {
        expect(_gearSparkNear(world, scripted.lootX, scripted.lootY), isTrue);
        sawSpark = true;
        break;
      }
    }
    expect(sawSpark, isTrue);
    expect(_countId(state, _legendaryId), before);
  });

  test('save, load, and a new fight keep exactly one copy', () {
    final scripted = _scriptLegendaryDeath();
    expect(_countId(scripted.step.state, _legendaryId), 1);
    expect(
      scripted.step.world.groundLoot.where(
        (loot) => loot.drop.equipment?.id == _legendaryId,
      ),
      hasLength(1),
    );
    final loaded = GameLogic.stateFromJson(scripted.step.state.toJson());
    expect(_countId(loaded, _legendaryId), 1);
    var world = SpatialCombat.build(loaded);
    var state = loaded;
    expect(
      world.groundLoot.where((loot) => loot.drop.equipment?.id == _legendaryId),
      isEmpty,
    );
    for (var i = 0; i < 6; i++) {
      final step = SpatialCombat.step(world, state, dt: 0.05);
      world = step.world;
      state = step.state;
    }
    expect(_countId(state, _legendaryId), 1);
    expect(
      world.groundLoot.where((loot) => loot.drop.equipment?.id == _legendaryId),
      isEmpty,
    );
  });

  testWidgets('portrait shot shows a legendary glow around the party', (
    tester,
  ) async {
    final shot = await _shootPartyDrop(
      tester,
      rarity: LootRarity.legendary,
      golden: 'goldens/legendary_drop_on_ground_a56.png',
      artifact: 'legendary-drop-on-ground.png',
    );
    expect(
      shot.orange,
      greaterThan(800),
      reason: 'legendary pool must read as orange around the party',
    );
  });

  testWidgets('portrait shot shows an epic glow around the party', (
    tester,
  ) async {
    final shot = await _shootPartyDrop(
      tester,
      rarity: LootRarity.epic,
      golden: 'goldens/legendary_drop_epic_a56.png',
      artifact: 'legendary-drop-epic.png',
    );
    expect(
      shot.violet,
      greaterThan(800),
      reason: 'epic pool must read as purple around the party',
    );
  });

  test('glow layer does not change gold or loot credit', () {
    String sig(bool record) {
      LootGlowHold.record = record;
      LootGlowHold.clear();
      final scripted = _scriptLegendaryDeath();
      final world = scripted.step.world;
      world.awaitingExit = true;
      final exit = world.map.exitPoint;
      for (final hero in world.heroes) {
        if (hero.hp <= 0) continue;
        hero.x = exit.$1 + 0.5;
        hero.y = exit.$2 + 0.5;
      }
      final cleared = SpatialCombat.step(world, scripted.step.state, dt: 0.05);
      expect(cleared.roomCleared, isTrue);
      final done = GameLogic.completeCurrentRoom(
        cleared.state,
        goldGain: 0,
        skipLootRoll: true,
      );
      return '${done.gold}|${_countId(done, _legendaryId)}|${_stashSig(done)}';
    }

    addTearDown(() {
      LootGlowHold.record = true;
      LootGlowHold.clear();
    });
    final without = sig(false);
    final withLayer = sig(true);
    expect(withLayer, without);
  });

  test('a drop added as the floor ends glows its own full 1.5s', () {
    addTearDown(LootGlowHold.clear);
    LootGlowHold.record = true;
    LootGlowHold.clear();
    final scripted = _scriptLegendaryDeath();
    final world = scripted.step.world;
    final epic = GameLogic.createEquipment(
      slot: EquipmentSlot.ring,
      rarity: LootRarity.epic,
      battleNumber: 4,
    );
    final exit = world.map.exitPoint;
    for (final hero in world.heroes) {
      if (hero.hp <= 0) continue;
      hero
        ..x = exit.$1 + 0.5
        ..y = exit.$2 + 0.5;
    }
    world.groundLoot.add(
      GroundLoot(
        x: exit.$1 + 1.7,
        y: exit.$2 + 0.5,
        drop: LootDrop(
          name: 'g1',
          amount: 1,
          rarity: epic.rarity,
          equipment: epic,
        ),
      ),
    );
    final step = SpatialCombat.step(world, scripted.step.state, dt: 0.05);
    expect(step.roomCleared, isTrue);
    final late = LootGlowHold.pictures.where(
      (picture) => picture.key == epic.id,
    );
    expect(late, hasLength(1));
    expect(late.single.carried, isTrue);
    expect(late.single.remain, combatLootPictureSec);
    final ring = LootGlowHold.pictures.where(
      (picture) => picture.key == _legendaryId,
    );
    expect(ring, hasLength(1));
    expect(ring.single.carried, isTrue);
    expect(ring.single.remain, greaterThan(1.4));
    expect(_countId(step.state, epic.id), 1);
    expect(_countId(step.state, _legendaryId), 1);
  });

  testWidgets(
    'legendary glow is still up 24 frames after the town transition',
    (tester) async {
      debugHoldFloorBake();
      addTearDown(debugReleaseFloorBake);
      addTearDown(() {
        LootGlowHold.record = true;
        LootGlowHold.clear();
      });
      LootGlowHold.record = true;
      LootGlowHold.clear();
      await ensureShellGoldenFonts();
      bindA56View(tester);
      final director = _bossTownDirector();
      var closed = false;
      addTearDown(() {
        if (!closed) director.dispose();
      });
      final world = director.spatial!;
      for (final enemy in world.enemies) {
        enemy.hp = 0;
      }
      final exit = world.map.exitPoint;
      final exitX = exit.$1 + 0.5;
      final exitY = exit.$2 + 0.5;
      for (final hero in world.heroes) {
        if (hero.hp <= 0) continue;
        hero
          ..x = exitX
          ..y = exitY;
      }
      final legendary = GameLogic.createEquipment(
        slot: EquipmentSlot.ring,
        rarity: LootRarity.legendary,
        battleNumber: 40,
      );
      final epic = GameLogic.createEquipment(
        slot: EquipmentSlot.ring,
        rarity: LootRarity.epic,
        battleNumber: 20,
      );
      world.groundLoot
        ..clear()
        ..add(
          GroundLoot(
            x: exitX,
            y: exitY,
            age: 0.2,
            banked: true,
            visualLinger: combatLootPictureSec,
            drop: LootDrop(
              name: legendary.name,
              amount: 1,
              rarity: legendary.rarity,
              equipment: legendary,
            ),
          ),
        )
        ..add(
          GroundLoot(
            x: exitX + 2.2,
            y: exitY,
            drop: LootDrop(
              name: 'g1',
              amount: 1,
              rarity: epic.rarity,
              equipment: epic,
            ),
          ),
        );
      final key = GlobalKey();
      await tester.pumpWidget(
        MediaQuery(
          data: shellGoldenMedia,
          child: MaterialApp(
            home: RepaintBoundary(
              key: key,
              child: SizedBox(
                width: 360,
                height: 780,
                child: _TownGlowHarness(director: director),
              ),
            ),
          ),
        ),
      );
      await waitForFightChrome(tester, director);
      director.bumpCombatPaintFrame();
      await tester.pump();
      const beforeGolden = 'goldens/legendary_drop_town_before_a56.png';
      await expectLater(find.byKey(key), matchesGoldenFile(beforeGolden));
      final beforeBytes = File('test/$beforeGolden').readAsBytesSync();
      _saveArtifact('legendary-drop-town-before.png', beforeBytes);

      director.spatialTick();
      director.spatialTick();
      expect(
        director.state.inDungeon,
        isFalse,
        reason: 'boss push returns to town',
      );
      // 24 frames is past the ~14-frame cut on 4984f3b9, and past the 0.38s
      // a late drop used to get before the floor layer was torn down.
      for (var i = 0; i < 24; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      const afterGolden = 'goldens/legendary_drop_town_after_a56.png';
      await expectLater(find.byKey(key), matchesGoldenFile(afterGolden));
      final afterBytes = File('test/$afterGolden').readAsBytesSync();
      _saveArtifact('legendary-drop-town-after.png', afterBytes);
      final after = _decodePng(afterBytes);
      expect(after.width, 360);
      expect(after.height, 780);
      expect(
        after.orange,
        greaterThan(400),
        reason:
            'legendary glow must still be on screen after the town transition',
      );
      expect(
        after.violet,
        greaterThan(200),
        reason: 'a drop added as the floor ends still glows its full time',
      );
      final late = LootGlowHold.pictures.where(
        (picture) => picture.key == epic.id,
      );
      expect(late, isNotEmpty);
      expect(late.single.remain, greaterThan(1.0));
      await tester.pump(const Duration(milliseconds: 100));
      director.dispose();
      closed = true;
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('portrait shot of an away return with unchanged loot', (
    tester,
  ) async {
    await ensureShellGoldenFonts();
    bindA56View(tester);
    final away = _awaySignature();
    expect(away.gold, 47);
    expect(away.xp, 36);
    expect(away.stash, _awayStash);
    expect(away.rooms, 1);
    expect(away.kills, 13);
    final key = GlobalKey();
    await tester.pumpWidget(
      MediaQuery(
        data: shellGoldenMedia,
        child: MaterialApp(
          home: RepaintBoundary(
            key: key,
            child: const SizedBox(
              width: 360,
              height: 780,
              child: ColoredBox(
                color: Color(0xFF140D11),
                child: _AwayLootCard(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    const golden = 'goldens/legendary_drop_away_a56.png';
    await expectLater(find.byKey(key), matchesGoldenFile(golden));
    final bytes = File('test/$golden').readAsBytesSync();
    _saveArtifact('legendary-drop-away-unchanged.png', bytes);
    final shot = _decodePng(bytes);
    expect(shot.width, 360);
    expect(shot.height, 780);
    expect(bytes.length, greaterThan(1000));
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

GameDirector _bossTownDirector() {
  var state = GameLogic.enterDungeon(
    GameLogic.createInitialState(now: DateTime.utc(2026, 12, 1)),
    dungeonId: 'sandy',
  );
  state = state.copyWith(
    currentRoom: state.currentRoom.copyWith(type: RoomType.boss),
    dungeonMode: DungeonMode.push,
    homeLayout: HomeLayout.home,
  );
  final director = GameDirector.preview(initialState: state);
  director.debugHoldSave(state);
  director.debugRebuildFight();
  return director;
}

class _TownGlowHarness extends StatelessWidget {
  const _TownGlowHarness({required this.director});

  final GameDirector director;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: director,
      builder: (context, _) {
        final inCave = director.state.inDungeon && director.spatial != null;
        return Stack(
          fit: StackFit.expand,
          children: [
            if (inCave)
              SpatialDungeonView(
                director: director,
                cameraTopInset: 8,
                cameraBottomInset: 72,
              )
            else
              const ColoredBox(color: Color(0xFF241810)),
            const LootGlowLayer(),
          ],
        );
      },
    );
  }
}

class _AwayLootCard extends StatelessWidget {
  const _AwayLootCard();

  @override
  Widget build(BuildContext context) {
    final lines = _awayStash.split(',');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'AWAY RETURN',
            style: GameTheme.pixelCached(
              size: 16,
              color: GameTheme.rarityLegendary,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '12s in Sandy Caverns. Same gold, XP, floors, and kills as before the picture change.',
            style: GameTheme.readable(color: GameTheme.parchment),
          ),
          const SizedBox(height: 14),
          Text(
            'Combat gold +47g',
            style: GameTheme.section(color: GameTheme.torchHot),
          ),
          Text(
            'Party XP +36',
            style: GameTheme.section(color: GameTheme.torchHot),
          ),
          Text(
            '1 floor · 13 kills · no wipe',
            style: GameTheme.section(color: GameTheme.parchment),
          ),
          const SizedBox(height: 14),
          Text(
            'Bag',
            style: GameTheme.section(color: GameTheme.rarityLegendary),
          ),
          const SizedBox(height: 6),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                line,
                style: GameTheme.readable(color: GameTheme.parchment),
              ),
            ),
        ],
      ),
    );
  }
}

void _seed() {
  final rng = Random(20261201);
  GameLogic.random = rng;
  EquipmentFactory.random = rng;
}

int _xp(GameState state) =>
    state.heroes.fold<int>(0, (sum, hero) => sum + hero.xp);

String _stashSig(GameState state) => [
  for (final item in state.gearStash)
    '${item.id}|${item.rarity.name}|${item.effectiveItemLevel}',
].join(',');

int _countId(GameState state, String id) {
  var count = 0;
  for (final item in state.gearStash) {
    if (item.id == id) count++;
  }
  for (final hero in state.heroes) {
    for (final item in hero.equipped.values) {
      if (item.id == id) count++;
    }
  }
  for (final item in state.apexVault) {
    if (item.id == id) count++;
  }
  return count;
}

bool _gearSparkNear(SpatialWorld world, double x, double y) {
  for (final burst in world.bursts) {
    if (burst.kind != SpatialBurstKind.spark) continue;
    if (burst.argb != SpatialCombat.gearPickupSparkArgb) continue;
    final dx = burst.x - x;
    final dy = burst.y - y;
    if (dx * dx + dy * dy < 0.16) return true;
  }
  return false;
}

class _Script {
  const _Script({
    required this.step,
    required this.gear,
    required this.lootX,
    required this.lootY,
    required this.goldBefore,
    required this.xpBefore,
  });

  final SpatialStepResult step;
  final EquipmentItem gear;
  final double lootX;
  final double lootY;
  final int goldBefore;
  final int xpBefore;
}

_Script _scriptLegendaryDeath() => _scriptGearDeath(LootRarity.legendary);

_Script _scriptGearDeath(LootRarity rarity, {bool afk = false}) {
  _seed();
  var state = GameLogic.enterDungeon(
    GameLogic.createInitialState(now: DateTime.utc(2026, 12, 1)),
    dungeonId: 'sandy',
  );
  final enemies = state.enemies;
  state = state.copyWith(
    enemies: [
      enemies.first.copyWith(role: EnemyRole.boss, currentHp: 1),
      for (var i = 1; i < enemies.length; i++)
        enemies[i].copyWith(currentHp: 0),
    ],
  );
  final goldBefore = state.gold;
  final xpBefore = _xp(state);
  var world = SpatialCombat.build(state, afkAssist: afk);
  final gear = GameLogic.createEquipment(
    slot: EquipmentSlot.ring,
    rarity: rarity,
    battleNumber: rarity == LootRarity.legendary ? 9 : 4,
  );
  final boss = world.enemies.first
    ..hp = 1
    ..defense = 0
    ..dormant = false;
  for (final enemy in world.enemies) {
    if (!identical(enemy, boss)) enemy.hp = 0;
  }
  final hero = world.heroes.firstWhere((actor) => actor.hp > 0)
    ..x = boss.x
    ..y = boss.y
    ..fireCooldown = 0
    ..attack = 9999;
  final lootX = boss.x + 1.2;
  final lootY = boss.y;
  world.groundLoot
    ..clear()
    ..add(
      GroundLoot(
        x: lootX,
        y: lootY,
        drop: LootDrop(
          name: gear.name,
          amount: 1,
          rarity: gear.rarity,
          equipment: gear,
        ),
      ),
    );
  // Keep the compiler honest that the hero was placed.
  expect(hero.attack, 9999);
  final step = SpatialCombat.step(world, state, dt: 0.05);
  return _Script(
    step: step,
    gear: gear,
    lootX: lootX,
    lootY: lootY,
    goldBefore: goldBefore,
    xpBefore: xpBefore,
  );
}

class _LiveSig {
  const _LiveSig({
    required this.gold,
    required this.xp,
    required this.stash,
    required this.next,
  });

  final int gold;
  final int xp;
  final String stash;
  final int next;
}

_LiveSig _liveFightSignature() {
  _seed();
  var state = GameLogic.enterDungeon(
    GameLogic.createInitialState(now: DateTime.utc(2026, 12, 1)),
    dungeonId: 'sandy',
  );
  final gold0 = state.gold;
  final xp0 = _xp(state);
  var world = SpatialCombat.build(state);
  for (var i = 0; i < 1200; i++) {
    final step = SpatialCombat.step(world, state, dt: 1 / 60);
    world = step.world;
    state = step.state;
  }
  return _LiveSig(
    gold: state.gold - gold0,
    xp: _xp(state) - xp0,
    stash: _stashSig(state),
    next: GameLogic.random.nextInt(1 << 30),
  );
}

class _AwaySig {
  const _AwaySig({
    required this.rooms,
    required this.kills,
    required this.wipe,
    required this.gold,
    required this.xp,
    required this.stash,
    required this.next,
  });

  final int rooms;
  final int kills;
  final bool wipe;
  final int gold;
  final int xp;
  final String stash;
  final int next;
}

_AwaySig _awaySignature() {
  _seed();
  final away = GameLogic.enterDungeon(
    GameLogic.createInitialState(now: DateTime.utc(2026, 12, 1)),
    dungeonId: 'sandy',
  );
  final gold0 = away.gold;
  final xp0 = _xp(away);
  final sim = GameLogic.simulateSpatialOffline(away, 12);
  return _AwaySig(
    rooms: sim.roomsCleared,
    kills: sim.kills,
    wipe: sim.stoppedOnWipe,
    gold: sim.state.gold - gold0,
    xp: _xp(sim.state) - xp0,
    stash: _stashSig(sim.state),
    next: GameLogic.random.nextInt(1 << 30),
  );
}

List<String> _jsonKeyPaths(Map<String, dynamic> json) {
  final keys = <String>{};
  void walk(Object? node, String prefix) {
    if (node is Map) {
      node.forEach((key, value) {
        final path = '$prefix$key';
        keys.add(path);
        walk(value, '$path.');
      });
    } else if (node is List) {
      for (final value in node) {
        walk(value, prefix);
      }
    }
  }

  walk(json, '');
  final sorted = keys.toList()..sort();
  return sorted;
}

Future<_Shot> _shootPartyDrop(
  WidgetTester tester, {
  required LootRarity rarity,
  required String golden,
  required String artifact,
}) async {
  debugHoldFloorBake();
  addTearDown(debugReleaseFloorBake);
  await ensureShellGoldenFonts();
  bindA56View(tester);
  final director = await fightHitGoldenDirector();
  var directorLive = true;
  addTearDown(() {
    if (directorLive) director.dispose();
  });
  final key = GlobalKey();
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
  director.setUiPaused(true);
  final world = director.spatial!;
  var sx = 0.0;
  var sy = 0.0;
  var n = 0;
  SpatialActor? anchor;
  for (final hero in world.heroes) {
    if (hero.hp <= 0) continue;
    hero.hp = max(1, hero.effectiveMaxHp ~/ 2);
    sx += hero.x;
    sy += hero.y;
    n++;
    anchor ??= hero;
  }
  final gear = GameLogic.createEquipment(
    slot: EquipmentSlot.ring,
    rarity: rarity,
    battleNumber: rarity == LootRarity.legendary ? 40 : 20,
  );
  world.bursts.clear();
  world.floaters.add(
    SpatialFloater(
      x: anchor!.x,
      y: anchor.y - 0.35,
      text: '248',
      argb: 0xFFFFF6C8,
      life: 2,
      initialLife: 2,
      priority: 1,
      vy: 0,
    ),
  );
  world.groundLoot
    ..clear()
    ..add(
      GroundLoot(
        x: sx / n,
        y: sy / n,
        age: 0.4,
        banked: true,
        visualLinger: combatLootPictureSec,
        drop: LootDrop(
          name: gear.name,
          amount: 1,
          rarity: gear.rarity,
          equipment: gear,
        ),
      ),
    );
  director.bumpCombatPaintFrame();
  await tester.pump();
  await expectLater(find.byKey(key), matchesGoldenFile(golden));
  await tester.pump(const Duration(milliseconds: 100));
  final bytes = File('test/$golden').readAsBytesSync();
  _saveArtifact(artifact, bytes);
  final shot = _decodePng(bytes);
  expect(shot.width, 360);
  expect(shot.height, 780);
  director.dispose();
  directorLive = false;
  await tester.pumpWidget(const SizedBox.shrink());
  return shot;
}

class _Shot {
  const _Shot({
    required this.orange,
    required this.violet,
    required this.width,
    required this.height,
  });

  final int orange;
  final int violet;
  final int width;
  final int height;
}

/// Counts legendary-orange pixels in an 8-bit RGBA PNG. No image codec, so
/// the widget test does not wait on a frame callback.
_Shot _decodePng(Uint8List data) {
  var pos = 8;
  var width = 0;
  var height = 0;
  final idat = BytesBuilder(copy: false);
  while (pos + 8 <= data.length) {
    final length = data.buffer.asByteData().getUint32(data.offsetInBytes + pos);
    final type = String.fromCharCodes(data.sublist(pos + 4, pos + 8));
    final chunk = data.sublist(pos + 8, pos + 8 + length);
    if (type == 'IHDR') {
      final header = chunk.buffer.asByteData(chunk.offsetInBytes, chunk.length);
      width = header.getUint32(0);
      height = header.getUint32(4);
    } else if (type == 'IDAT') {
      idat.add(chunk);
    } else if (type == 'IEND') {
      break;
    }
    pos += 12 + length;
  }
  final raw = zlib.decode(idat.takeBytes());
  final stride = width * 4;
  final prev = List<int>.filled(stride, 0);
  final row = List<int>.filled(stride, 0);
  var i = 0;
  var orange = 0;
  var violet = 0;
  for (var y = 0; y < height; y++) {
    final filter = raw[i++];
    for (var x = 0; x < stride; x++) {
      row[x] = raw[i++];
    }
    for (var x = 0; x < stride; x++) {
      final left = x >= 4 ? row[x - 4] : 0;
      final up = prev[x];
      final upLeft = x >= 4 ? prev[x - 4] : 0;
      final add = switch (filter) {
        0 => 0,
        1 => left,
        2 => up,
        3 => (left + up) >> 1,
        _ => _paeth(left, up, upLeft),
      };
      row[x] = (row[x] + add) & 255;
    }
    for (var x = 0; x < width; x++) {
      final r = row[x * 4];
      final g = row[x * 4 + 1];
      final b = row[x * 4 + 2];
      final a = row[x * 4 + 3];
      if (a >= 80 && r > 200 && g >= 100 && g <= 165 && b < 90) orange++;
      if (a >= 80 && b > 180 && b > g + 40 && r > 120 && g < 190) violet++;
    }
    for (var x = 0; x < stride; x++) {
      prev[x] = row[x];
    }
  }
  return _Shot(orange: orange, violet: violet, width: width, height: height);
}

double _chipLin(double v) =>
    v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4).toDouble();

/// WCAG contrast of the epic name against the opaque chip plate.
double _chipContrast(Color fg, Color bg) {
  double lum(Color c) =>
      0.2126 * _chipLin(c.r) + 0.7152 * _chipLin(c.g) + 0.0722 * _chipLin(c.b);
  final hi = max(lum(fg), lum(bg));
  final lo = min(lum(fg), lum(bg));
  return (hi + 0.05) / (lo + 0.05);
}

int _paeth(int a, int b, int c) {
  final p = a + b - c;
  final pa = (p - a).abs();
  final pb = (p - b).abs();
  final pc = (p - c).abs();
  if (pa <= pb && pa <= pc) return a;
  if (pb <= pc) return b;
  return c;
}

void _saveArtifact(String name, Uint8List bytes) {
  final dir = Directory('/opt/cursor/artifacts');
  if (!dir.existsSync()) return;
  File('${dir.path}/$name').writeAsBytesSync(bytes);
}

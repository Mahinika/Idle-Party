import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/models/apex_craft.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/models/loot.dart';
import 'package:idle_party/models/meta_depth.dart';
import 'package:idle_party/ui/apex_forge_panel.dart';
import 'package:idle_party/ui/theme.dart';

void main() {
  testWidgets('FORGE sheet is hero then slot then one craft button', (
    tester,
  ) async {
    final director = GameDirector.preview(
      initialState: GameLogic.createInitialState().copyWith(bossVictories: 1),
    );
    addTearDown(director.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 700,
            child: SingleChildScrollView(
              child: ApexHubPanel(director: director),
            ),
          ),
        ),
      ),
    );

    expect(find.text('HERO'), findsOneWidget);
    expect(find.text('SLOT'), findsOneWidget);
    expect(find.text('RECIPE'), findsOneWidget);
    expect(find.text('FORGE R1'), findsOneWidget);
    expect(find.text('Max rank 3'), findsOneWidget);
    expect(find.text('Rank 4 unlocks at Rebirth 5'), findsOneWidget);
    expect(find.text('MAX RANK'), findsNothing);
    expect(find.text('PARTY GOALS'), findsNothing);
    expect(find.text('FARM TARGET'), findsNothing);
    expect(find.text('CHANGE GOAL'), findsNothing);
    expect(find.text('OWNED R0'), findsNothing);
  });

  testWidgets('MAX RANK shows only at this Rebirth cap', (tester) async {
    await _pumpCraft(tester, _craftState());
    expect(find.text('FORGE R1'), findsOneWidget);
    expect(find.text('MAX RANK'), findsNothing);

    await _pumpCraft(tester, _craftState(pieceRank: 3));
    expect(find.text('MAX RANK'), findsOneWidget);
    expect(find.text('UPGRADE → R4'), findsNothing);
    expect(find.text('Max rank 3'), findsOneWidget);
    expect(find.text('Rank 4 unlocks at Rebirth 5'), findsOneWidget);

    await _pumpCraft(tester, _craftState(al: 5, pieceRank: 3));
    expect(find.text('UPGRADE → R4'), findsOneWidget);
    expect(find.text('MAX RANK'), findsNothing);
    expect(find.text('Max rank 4'), findsOneWidget);
    expect(find.text('Rank 5 unlocks at Rebirth 10'), findsOneWidget);

    await _pumpCraft(tester, _craftState(al: 20, pieceRank: 7));
    expect(find.text('MAX RANK'), findsOneWidget);
    expect(find.text('Max rank 7'), findsOneWidget);
    expect(find.textContaining('unlocks at'), findsNothing);
  });

  testWidgets('rank hint fits a 360 phone at text scale 1.45', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = GameTheme.typeScaleMax;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await _pumpCraft(tester, _craftState(pieceRank: 3), bindView: false);
    expect(tester.takeException(), isNull);
    expect(find.text('Max rank 3'), findsOneWidget);
    expect(find.text('Rank 4 unlocks at Rebirth 5'), findsOneWidget);
    expect(find.text('MAX RANK'), findsOneWidget);
    expect(find.byType(FittedBox), findsNothing);
  });

  testWidgets('a fast second tap after FORGE does not upgrade (IP-074)', (
    tester,
  ) async {
    final mats = <String, int>{
      for (final mat in ApexCraft.materials)
        if (mat.id != ApexCraft.shardAnyId) mat.id: 999,
    };
    final state = _craftState().copyWith(craftMaterials: mats);
    final director = await _pumpCraft(tester, state, boot: true);
    await tester.ensureVisible(find.text('FORGE R1'));
    await tester.pump();
    await tester.tap(find.text('FORGE R1'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(director.toast, contains('Crafted'));
    expect(find.textContaining('UPGRADE → R2'), findsOneWidget);
    await tester.tap(find.textContaining('UPGRADE → R2'));
    await tester.pump();
    final pieceId = ApexCraft.pieceId(
      classId: HeroClassId.warrior,
      role: SpecRoleTag.tank,
      slot: EquipmentSlot.weapon,
    );
    expect(GameLogic.ownedApexPiece(director.state, pieceId)?.apexRank, 1);
    expect(director.toast, contains('Crafted'));

    // After the guard, the same button upgrades.
    await tester.pump(const Duration(milliseconds: 800));
    await tester.tap(find.textContaining('UPGRADE → R2'));
    await tester.pump();
    expect(GameLogic.ownedApexPiece(director.state, pieceId)?.apexRank, 2);
    director.dispose();
  });

  testWidgets('Apex in the bag is listed in VAULT and can equip (IP-075/076)', (
    tester,
  ) async {
    final piece = ApexCraft.buildItem(
      classId: HeroClassId.warrior,
      role: SpecRoleTag.tank,
      slot: EquipmentSlot.weapon,
      rank: 1,
      ascensionLevel: 0,
    );
    final base = _craftState();
    final state = base.copyWith(gearStash: [...base.gearStash, piece]);
    final director = await _pumpCraft(tester, state, boot: true);
    expect(find.text('VAULT (1)'), findsOneWidget);
    await tester.ensureVisible(find.text('SHOW').last);
    await tester.pump();
    await tester.tap(find.text('SHOW').last);
    await tester.pump();
    expect(find.text('In bag'), findsOneWidget);
    final equip = find.textContaining('Equip on');
    await tester.ensureVisible(equip);
    await tester.tap(equip);
    await tester.pump();
    expect(director.state.gearStash.any((g) => g.id == piece.id), isFalse);
    expect(director.state.apexVault.any((g) => g.id == piece.id), isFalse);
    expect(
      director.state.heroes.any(
        (h) => h.equipped.values.any((g) => g.id == piece.id),
      ),
      isTrue,
    );
    director.dispose();
  });

  test('NEXT RANK row reads legacy Armor and Sta like NOW (IP-236)', () {
    final fresh = ApexCraft.buildItem(
      classId: HeroClassId.warrior,
      role: SpecRoleTag.tank,
      slot: EquipmentSlot.chest,
      rank: 1,
      ascensionLevel: 0,
    );
    // An old save keeps the same totals in the legacy fields.
    final legacy = fresh.copyWith(
      armorBonus: 0,
      defenseBonus: fresh.armorBonus,
      staminaBonus: 0,
      vitalityBonus: fresh.staminaBonus,
    );
    expect(
      ApexHubPanel.statDeltaForTest(legacy, fresh),
      isNot(contains('Armor')),
    );
    expect(
      ApexHubPanel.statDeltaForTest(legacy, fresh),
      isNot(contains('Sta')),
    );
  });
}

GameState _craftState({int al = 0, int? pieceRank}) {
  final piece = pieceRank == null
      ? null
      : ApexCraft.buildItem(
          classId: HeroClassId.warrior,
          role: SpecRoleTag.tank,
          slot: EquipmentSlot.weapon,
          rank: pieceRank,
          ascensionLevel: al,
        );
  return GameLogic.createInitialState().copyWith(
    bossVictories: 1,
    ascensionLevel: al,
    apexVault: piece == null ? const <EquipmentItem>[] : [piece],
    metaDepth: const MetaDepthState(
      apexCraftClassId: 'warrior',
      apexCraftRoleTag: 'tank',
      apexCraftSlot: 'weapon',
    ),
  );
}

Future<GameDirector> _pumpCraft(
  WidgetTester tester,
  GameState state, {
  bool bindView = true,
  bool boot = false,
}) async {
  if (bindView) {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }
  final director = GameDirector.preview(initialState: state);
  if (boot) {
    await director.boot();
  } else {
    addTearDown(director.dispose);
  }
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 360,
          height: 640,
          child: SingleChildScrollView(child: ApexHubPanel(director: director)),
        ),
      ),
    ),
  );
  await tester.pump();
  return director;
}

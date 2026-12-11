import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/models/town_building.dart';
import 'package:idle_party/models/vfx_quality.dart';
import 'package:idle_party/ui/game_theme.dart';
import 'package:idle_party/ui/shell/home/town_ambient.dart';
import 'package:idle_party/ui/shell/home/town_life.dart';
import 'package:idle_party/ui/shell/home/town_scene.dart';

import 'shell_golden_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => ensureShellGoldenFonts());
  void expectPacked(Size size, {double textScale = 1, bool wantFolk = true}) {
    final layout = TownSceneLayout.pack(size, textScale: textScale);
    final hits = layout.hitTargets;
    expect(hits, hasLength(5));
    for (var i = 0; i < hits.length; i++) {
      final hit = hits[i];
      expect(
        hit.width,
        greaterThanOrEqualTo(GameTheme.minTouch),
        reason: '$size $hit',
      );
      expect(
        hit.height,
        greaterThanOrEqualTo(GameTheme.minTouch),
        reason: '$size $hit',
      );
      expect(hit.left, greaterThanOrEqualTo(-1), reason: '$hit');
      expect(hit.top, greaterThanOrEqualTo(-1), reason: '$hit');
      expect(hit.right, lessThanOrEqualTo(size.width + 1));
      expect(hit.bottom, lessThanOrEqualTo(size.height + 1));
      for (var j = i + 1; j < hits.length; j++) {
        expect(hit.overlaps(hits[j]), isFalse, reason: '$hit vs ${hits[j]}');
      }
    }
    expect(layout.well.overlaps(layout.guild), isFalse, reason: 'well/guild');
    expect(layout.well.overlaps(layout.vault), isFalse, reason: 'well/vault');
    for (final front in layout.front) {
      expect(layout.well.overlaps(front), isFalse, reason: 'well/front');
    }
    expect(layout.lane.overlaps(layout.guild), isFalse);
    expect(layout.lane.overlaps(layout.vault), isFalse);
    for (final front in layout.front) {
      expect(layout.lane.overlaps(front), isFalse, reason: 'lane/front');
    }
    final buildings = [layout.guild, layout.vault, ...layout.front];
    final labels = layout.labels;
    expect(labels, hasLength(5));
    for (var i = 0; i < labels.length; i++) {
      expect(labels[i].left, greaterThanOrEqualTo(-0.5));
      expect(labels[i].right, lessThanOrEqualTo(size.width + 0.5));
      expect(
        labels[i].overlaps(buildings[i]) ||
            buildings[i].contains(labels[i].center),
        isTrue,
        reason: 'label off the facade ${labels[i]} ${buildings[i]}',
      );
      expect(
        layout.lane.overlaps(labels[i]),
        isFalse,
        reason: 'label in the yard',
      );
      for (var j = i + 1; j < labels.length; j++) {
        expect(labels[i].overlaps(labels[j]), isFalse);
      }
    }
    expect(layout.party.overlaps(layout.lane), isFalse);
    for (final hit in hits) {
      expect(
        layout.party.overlaps(hit),
        isFalse,
        reason: 'party on a building',
      );
    }
    if (wantFolk) {
      expect(layout.folkScale, greaterThan(0), reason: '$size');
      expect(layout.lane.width, greaterThan(70));
    }
    expect(layout.trees, hasLength(2));
    for (final tree in layout.trees) {
      expect(
        tree.left,
        greaterThanOrEqualTo(0),
        reason: 'tree off the left $tree',
      );
      expect(
        tree.right,
        lessThanOrEqualTo(size.width + 0.5),
        reason: 'tree off the right $tree',
      );
    }
  }

  test('vault label stays inside viewport at 360 1.45', () {
    for (final size in [const Size(360, 640), const Size(360, 780)]) {
      final layout = TownSceneLayout.pack(
        size,
        textScale: GameTheme.typeScaleMax,
      );
      expect(layout.vaultLabel.left, greaterThanOrEqualTo(4));
      expect(layout.vaultLabel.right, lessThanOrEqualTo(size.width - 4));
      final painter = TextPainter(
        text: TextSpan(
          text: 'VAULT',
          style: GameTheme.hint(color: GameTheme.parchment),
        ),
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.linear(GameTheme.typeScaleMax),
        maxLines: 1,
      )..layout();
      expect(
        layout.vaultLabel.width,
        greaterThanOrEqualTo(painter.width + 8),
        reason: '$size vault plaque',
      );
      painter.dispose();
    }
  });

  test('A56 square keeps labels on the buildings and the yard clear', () {
    expectPacked(const Size(360, 480));
    expectPacked(const Size(360, 420), textScale: 1.45);
    expectPacked(const Size(360, 460), textScale: 2);
  });

  test('short and narrow squares still separate the taps', () {
    expectPacked(const Size(360, 340), wantFolk: true);
    expectPacked(const Size(360, 280), textScale: 2, wantFolk: false);
    expectPacked(const Size(320, 300), wantFolk: false);
  });

  test('yard props sit off labels at A56', () {
    final layout = TownSceneLayout.pack(const Size(360, 780));
    final props = townYardProps(layout, const Size(360, 780));
    expect(props, isNotEmpty);
    for (final prop in props) {
      expect(
        layout.labels.any((l) => prop.dst.overlaps(l.inflate(2))),
        isFalse,
        reason: '${prop.dst}',
      );
      for (final hit in layout.hitTargets) {
        expect(
          prop.dst.overlaps(hit.inflate(4)),
          isFalse,
          reason: 'prop on $hit',
        );
      }
    }
  });

  test('the smith walks all 6 frames, without a hop', () {
    final seen = <int>{};
    for (var ms = 0; ms < 1200; ms += 50) {
      final smith = townFolkFrames(ms / 4800, moving: true).first;
      expect(smith.person, 0);
      expect(smith.bob, 0);
      seen.add(smith.column);
    }
    expect(seen, {1, 2, 3, 4, 5, 6});
  });

  test('folk poses are deterministic and idle when motion is off', () {
    final still = townFolkFrames(0.4, moving: false);
    expect(still.every((f) => f.column == 0 && f.bob == 0), isTrue);
    final a = townFolkFrames(0, moving: true);
    final b = townFolkFrames(0.22, moving: true);
    expect(a.first.u, isNot(closeTo(b.first.u, 0.05)));
    // The smith has a 6-frame walk; the other walkers keep their 4 frames.
    expect(a.first.column, inInclusiveRange(1, TownFolkSheet.smithWalkFrames));
    expect(a[1].column, inInclusiveRange(1, 4));
    expect(
      townFolkFrames(0, moving: true).first.u,
      townFolkFrames(0, moving: true).first.u,
    );
    expect(
      townFolkMotionEnabled(
        quality: VfxQuality.minimal,
        disableAnimations: false,
      ),
      isFalse,
    );
    expect(
      townFolkMotionEnabled(quality: VfxQuality.full, disableAnimations: true),
      isFalse,
    );
    expect(
      townFolkMotionEnabled(quality: VfxQuality.lite, disableAnimations: false),
      isTrue,
    );
  });

  test('street decor stays off name chips, tap faces and the party row', () {
    for (final (size, scale) in const [
      (Size(360, 412), 1.0), // A56 town viewport
      (Size(360, 780), 1.0),
      (Size(360, 340), 1.0),
      (Size(360, 420), 1.45),
      (Size(320, 300), 1.0),
    ]) {
      final layout = TownSceneLayout.pack(size, textScale: scale);
      // Cozy props and the laundry line share one placement rule.
      for (final prop in [
        ...townCozyProps(layout, size),
        ...townYardProps(layout, size),
      ]) {
        expect(
          layout.labels.any((l) => prop.dst.overlaps(l.inflate(2))),
          isFalse,
          reason: '$size ${prop.dst} on a label',
        );
        for (final hit in layout.hitTargets) {
          expect(
            prop.dst.overlaps(hit.deflate(6)),
            isFalse,
            reason: '$size ${prop.dst} on tap face $hit',
          );
        }
        expect(prop.dst.bottom, lessThanOrEqualTo(layout.party.top + 1));
      }
    }
    final a56 = TownSceneLayout.pack(const Size(360, 412));
    final cozy = townCozyProps(a56, const Size(360, 412));
    expect(cozy.where((p) => p.src == TownCozyProps.lantern), hasLength(2));
    expect(cozy, hasLength(5));
    // The laundry line is still in the A56 yard.
    final laundry = townYardProps(a56, const Size(360, 412));
    expect(laundry.single.src, TownCozyProps.laundry);
  });

  test('plantings and the laundry line stay off the cobbles', () {
    for (final (size, scale) in const [
      (Size(360, 412), 1.0),
      (Size(360, 780), 1.0),
      (Size(360, 340), 1.0),
      (Size(360, 420), 1.45),
      (Size(320, 300), 1.0),
    ]) {
      final layout = TownSceneLayout.pack(size, textScale: scale);
      for (final street in layout.streets) {
        final cobbles = street.deflate(2);
        for (final p in layout.plantings) {
          expect(
            p.rect.overlaps(cobbles),
            isFalse,
            reason: '$size ${p.asset} ${p.rect}',
          );
        }
        for (final line in townYardProps(layout, size)) {
          expect(
            line.dst.overlaps(cobbles),
            isFalse,
            reason: '$size ${line.dst}',
          );
        }
      }
    }
    // A56: the line stands on the grass just above the street.
    const a56 = Size(360, 412);
    final layout = TownSceneLayout.pack(a56);
    final line = townYardProps(layout, a56).single.dst;
    expect(line.bottom, closeTo(layout.streets.first.top + 2, 1));
  });

  test('town decor stays off labels, tap faces, cobbles and the party row', () {
    for (final (size, scale) in const [
      (Size(360, 412), 1.0), // A56 town viewport
      (Size(360, 780), 1.0),
      (Size(360, 340), 1.0),
      (Size(360, 420), 1.45),
      (Size(320, 300), 1.0),
    ]) {
      final layout = TownSceneLayout.pack(size, textScale: scale);
      for (var tier = 0; tier < TownTier.paintedTiers; tier++) {
        for (final prop in townDecor(layout, size, tier)) {
          final at = '$size x$scale t$tier ${prop.src} ${prop.dst}';
          expect(
            layout.labels.any((l) => prop.dst.overlaps(l.inflate(2))),
            isFalse,
            reason: '$at on a label',
          );
          for (final hit in layout.hitTargets) {
            expect(
              prop.dst.overlaps(hit.deflate(6)),
              isFalse,
              reason: '$at on tap face $hit',
            );
          }
          expect(
            prop.dst.bottom,
            lessThanOrEqualTo(layout.party.top + 1),
            reason: '$at in the party row',
          );
          for (final street in [...layout.streets, ...layout.approaches]) {
            expect(
              prop.dst.overlaps(street),
              isFalse,
              reason: '$at on cobbles',
            );
          }
          expect(prop.dst.left, greaterThanOrEqualTo(0), reason: at);
          expect(prop.dst.right, lessThanOrEqualTo(size.width), reason: at);
        }
      }
      // Plantings are decor too: each one either fits the rule or is not
      // painted, and the packer slides them off the tap faces first.
      for (final p in layout.plantings) {
        if (!townDecorFits(p.rect, layout, size)) continue;
        for (final hit in layout.hitTargets) {
          expect(
            p.rect.overlaps(hit.deflate(6)),
            isFalse,
            reason: '$size ${p.rect}',
          );
        }
      }
    }
    const a56 = Size(360, 412);
    final layout = TownSceneLayout.pack(a56);
    final t0 = townDecor(layout, a56, 0).length;
    final t1 = townDecor(layout, a56, 1).length;
    final t2 = townDecor(layout, a56, 2).length;
    // Timber town is the sparsest, banner town the richest.
    expect(t0, greaterThanOrEqualTo(12));
    expect(t1, greaterThan(t0 + 8));
    expect(t2, greaterThan(t1 + 8));
  });

  test('townsfolk and big decor fill the town, more at each tier', () {
    const a56 = Size(360, 412);
    final layout = TownSceneLayout.pack(a56);
    List<Rect> cells(int tier, TownDecorSheet sheet) => [
      for (final m in townDecor(layout, a56, tier))
        if (m.sheet == sheet) m.src,
    ];
    final people = <Rect, int>{
      TownLanternKeeper.cell: 0,
      TownFolkCells.blacksmith: 0,
      TownFolkCells.guard: 0,
      TownFolkCells.vendor: 1,
      TownFolkCells.henKeeper: 1,
      TownFolkCells.washerwoman: 1,
      TownFolkCells.boy: 1,
      TownFolkCells.bard: 2,
      TownFolkCells.girl: 2,
    };
    for (var tier = 0; tier < TownTier.paintedTiers; tier++) {
      final folk = cells(tier, TownDecorSheet.folk);
      final keepers = cells(tier, TownDecorSheet.keeper);
      expect(keepers.contains(TownLanternKeeper.cell), tier >= 0);
      for (final MapEntry(key: cell, value: from) in people.entries) {
        if (cell == TownLanternKeeper.cell) continue;
        expect(folk.contains(cell), tier >= from, reason: 't$tier $cell');
      }
    }
    // Big pieces at the well's and lamps' scale, and more of them per tier.
    final big = [for (var t = 0; t < 3; t++) cells(t, TownDecorSheet.big)];
    expect(big[0].length, greaterThanOrEqualTo(4));
    expect(big[1].length, greaterThan(big[0].length));
    expect(big[2].length, greaterThan(big[1].length));
    expect(cells(2, TownDecorSheet.big), contains(TownBigDecorCells.pond));
    final folkCount = [
      for (var t = 0; t < 3; t++) cells(t, TownDecorSheet.folk).length,
    ];
    expect(folkCount[1], greaterThan(folkCount[0]));
    expect(folkCount[2], greaterThan(folkCount[1]));
  });

  test('big decor and townsfolk keep their spots and do not pile up', () {
    for (final (size, scale) in const [
      (Size(360, 412), 1.0),
      (Size(360, 780), 1.0),
      (Size(360, 340), 1.0),
      (Size(360, 420), 1.45),
      (Size(320, 300), 1.0),
    ]) {
      final layout = TownSceneLayout.pack(size, textScale: scale);
      Set<String> anchored(int tier) => {
        for (final m in townDecor(layout, size, tier))
          if (m.sheet != TownDecorSheet.small) '${m.src} ${m.dst}',
      };
      for (var tier = 0; tier + 1 < TownTier.paintedTiers; tier++) {
        // A growing town never moves a piece it already has.
        expect(
          anchored(tier + 1).containsAll(anchored(tier)),
          isTrue,
          reason: '$size x$scale t$tier',
        );
      }
      for (var tier = 0; tier < TownTier.paintedTiers; tier++) {
        final marks = townDecor(layout, size, tier);
        for (final m in marks) {
          if (m.sheet == TownDecorSheet.folk) {
            // Innkeeper density: 4 source px per logical px.
            expect(m.dst.width, m.src.width / TownFolkCells.density);
            expect(m.dst.height, m.src.height / TownFolkCells.density);
          }
          if (m.sheet == TownDecorSheet.keeper) {
            expect(m.dst.width, m.src.width / TownLanternKeeper.density);
            expect(m.dst.height, m.src.height / TownLanternKeeper.density);
          }
        }
        // Only riders (ducks on the pond, the bard on his bench) overlap.
        bool rider(Rect src) =>
            src == TownFolkCells.duck ||
            src == TownFolkCells.mallard ||
            src == TownFolkCells.bard;
        for (var i = 0; i < marks.length; i++) {
          for (var j = i + 1; j < marks.length; j++) {
            final a = marks[i];
            final b = marks[j];
            if (rider(a.src) || rider(b.src)) continue;
            expect(
              a.dst.overlaps(b.dst),
              isFalse,
              reason: '$size t$tier ${a.src}@${a.dst} vs ${b.src}@${b.dst}',
            );
          }
        }
        // A big piece replaces the lawn clump under it.
        for (final p in layout.plantings) {
          if (!townPlantingShown(p.rect, layout, size, tier)) continue;
          for (final m in marks.where((m) => m.sheet == TownDecorSheet.big)) {
            expect(m.dst.overlaps(p.rect.deflate(4)), isFalse);
          }
        }
      }
    }
  });

  test('decor rule rejects tap faces and name chips', () {
    const size = Size(360, 412);
    final layout = TownSceneLayout.pack(size);
    for (final hit in layout.hitTargets) {
      final onFace = Rect.fromCenter(center: hit.center, width: 8, height: 8);
      expect(townDecorFits(onFace, layout, size), isFalse, reason: '$hit');
    }
    for (final label in layout.labels) {
      final nearChip = Rect.fromLTWH(label.right + 1, label.top, 4, 4);
      expect(townDecorFits(nearChip, layout, size), isFalse, reason: '$label');
    }
  });

  test('light pools and foundation shadows follow the buildings', () {
    final layout = TownSceneLayout.pack(const Size(360, 412));
    final pools = townLightPools(layout, const Size(360, 412));
    // Forge, stall, inn, guild, and one per street lamp.
    expect(pools, hasLength(6));
    for (final pool in pools) {
      expect(pool.strength, inInclusiveRange(0.0, 1.0));
    }
    final shadows = townGroundShadows(layout);
    expect(shadows, hasLength(12));
    for (final (rect, alpha) in shadows) {
      expect(rect.left, rect.left.roundToDouble());
      expect(rect.top, rect.top.roundToDouble());
      expect(alpha, lessThan(0.5));
    }
  });

  test('chimney smoke rises, drifts and fades deterministically', () {
    const origin = Offset(100, 50);
    final a = townSmokePuff(origin, 0.1, 0);
    final b = townSmokePuff(origin, 0.6, 0);
    expect(b.center.dy, lessThan(a.center.dy));
    expect(b.center.dx, greaterThan(a.center.dx));
    expect(b.radius, greaterThan(a.radius));
    expect(b.alpha, lessThan(a.alpha));
    expect(townSmokePuff(origin, 0.6, 0), townSmokePuff(origin, 0.6, 0));
    final forge = const Rect.fromLTWH(10, 200, 108, 140.4);
    expect(
      townForgeChimney(forge, 0).dy,
      greaterThan(townForgeChimney(forge, 2).dy),
    );
  });

  testWidgets('minimal VFX draws no smoke; reduce motion holds a still frame', (
    tester,
  ) async {
    Future<void> pump(VfxQuality q, bool still) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: TownChimneySmoke(
          origin: const Offset(40, 40),
          quality: q,
          disableAnimations: still,
        ),
      ),
    );
    await pump(VfxQuality.minimal, false);
    expect(find.byKey(const ValueKey('town-smoke')), findsNothing);
    await pump(VfxQuality.lite, true);
    expect(find.byKey(const ValueKey('town-smoke')), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
    await pump(VfxQuality.full, false);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(const SizedBox());
  });
}

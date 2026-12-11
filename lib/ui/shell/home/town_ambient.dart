import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../assets/custom_assets.dart';
import '../../../models/vfx_quality.dart';
import '../../game_theme.dart';
import 'town_life.dart';
import 'town_scene.dart';

class TownYardProp {
  const TownYardProp({required this.src, required this.dst});

  final Rect src;
  final Rect dst;
}

/// Source rects in `cozy_props.png` (tool/art_src/town/cozy_props.png).
/// Each cell already carries a 2 px contact shadow under the prop.
abstract final class TownCozyProps {
  static const lantern = Rect.fromLTWH(0, 1, 17, 35);
  static const crates = Rect.fromLTWH(18, 17, 15, 19);
  static const planter = Rect.fromLTWH(34, 19, 14, 17);
  static const bench = Rect.fromLTWH(49, 26, 19, 10);

  /// Laundry line, the only cell of yard_props.png.
  static const laundry = Rect.fromLTWH(0, 0, 56, 26);

  /// Lamp head inside [lantern], as a fraction of the cell.
  static const lampAt = Offset(0.7, 0.28);
}

/// A building's opaque art inside its sprite canvas, as fractions.
/// Bottom is the foundation line; the rest of the canvas is margin.
class _Footprint {
  const _Footprint(this.left, this.right, this.bottom);

  final double left;
  final double right;
  final double bottom;

  static const forge = _Footprint(8 / 120, 112 / 120, 150 / 156);
  static const market = _Footprint(4 / 120, 116 / 120, 135 / 140);
  static const inn = _Footprint(11 / 120, 113 / 120, 153 / 160);
  static const guild = _Footprint(9 / 156, 147 / 156, 169 / 176);
  static const well = _Footprint(6 / 56, 50 / 56, 64 / 68);
  static const vault = _Footprint(4 / 88, 84 / 88, 99 / 104);
}

/// Cozy street props. They stay off every name chip, above the party row,
/// and out of each building's tap face (the hit box less its 6 px margin),
/// so they sit in the gaps and never read as a button.
List<TownYardProp> townCozyProps(TownSceneLayout layout, Size size) {
  if (layout.front.length < 3) return const [];
  final forge = layout.front[0];
  final market = layout.front[1];
  final street = layout.streets.isEmpty ? layout.lane : layout.streets.first;
  Rect at(Rect src, double left, double bottom) => Rect.fromLTWH(
    left.roundToDouble(),
    (bottom - src.height).roundToDouble(),
    src.width,
    src.height,
  );
  final base = street.top + 8;
  final props = <TownYardProp>[
    // Lamp posts in the gaps of the back row.
    TownYardProp(
      src: TownCozyProps.lantern,
      dst: at(
        TownCozyProps.lantern,
        (layout.guild.right + layout.well.left) / 2 -
            TownCozyProps.lantern.width / 2,
        base,
      ),
    ),
    // The second lamp stands on the lower kerb between the market and the
    // inn; the yard right of the well belongs to the laundry line.
    TownYardProp(
      src: TownCozyProps.lantern,
      dst: at(
        TownCozyProps.lantern,
        (layout.front[1].right + layout.front[2].left) / 2 -
            TownCozyProps.lantern.width / 2,
        street.bottom + 3,
      ),
    ),
    TownYardProp(
      src: TownCozyProps.bench,
      // On the lower kerb between the forge and the market.
      dst: at(
        TownCozyProps.bench,
        (forge.right + market.left) / 2 - TownCozyProps.bench.width / 2,
        street.bottom + 4,
      ),
    ),
    // Between the front doors.
    TownYardProp(
      src: TownCozyProps.planter,
      dst: at(TownCozyProps.planter, forge.right - 4, forge.bottom - 1),
    ),
    TownYardProp(
      src: TownCozyProps.crates,
      dst: at(TownCozyProps.crates, market.right - 4, market.bottom - 1),
    ),
  ];
  return props
      .where((p) => townDecorFits(p.dst, layout, size))
      .toList(growable: false);
}

/// Warm light on the ground: doors, the forge hearth, the stall lamp and
/// each street lamp. Painted additively under the buildings.
class TownLightPool {
  const TownLightPool(this.center, this.radiusX, this.radiusY, this.strength);

  final Offset center;
  final double radiusX;
  final double radiusY;

  /// 0..1, scales the three stepped rings.
  final double strength;
}

List<TownLightPool> townLightPools(TownSceneLayout layout, Size size) {
  if (layout.front.length < 3) return const [];
  final forge = layout.front[0];
  final market = layout.front[1];
  final inn = layout.front[2];
  Offset foot(Rect r, double fx, _Footprint f) =>
      Offset(r.left + r.width * fx, r.top + r.height * f.bottom);
  final pools = <TownLightPool>[
    TownLightPool(
      foot(forge, 0.42, _Footprint.forge),
      forge.width * 0.26,
      9,
      1,
    ),
    TownLightPool(
      foot(market, 0.32, _Footprint.market),
      market.width * 0.2,
      8,
      0.7,
    ),
    TownLightPool(foot(inn, 0.4, _Footprint.inn), inn.width * 0.24, 9, 0.85),
    TownLightPool(
      foot(layout.guild, 0.5, _Footprint.guild),
      layout.guild.width * 0.18,
      8,
      0.7,
    ),
    for (final prop in townCozyProps(layout, size))
      if (prop.src == TownCozyProps.lantern)
        TownLightPool(
          Offset(
            prop.dst.left + prop.dst.width * TownCozyProps.lampAt.dx,
            prop.dst.bottom - 1,
          ),
          14,
          6,
          0.72,
        ),
  ];
  return pools;
}

/// Short cast shadow at each foundation, to the lower right (key light is
/// upper left). Two stepped bands, whole logical pixels.
List<(Rect, double)> townGroundShadows(TownSceneLayout layout) {
  final out = <(Rect, double)>[];
  void add(Rect r, _Footprint f) {
    final left = (r.left + r.width * f.left + 3).roundToDouble();
    final right = (r.left + r.width * f.right + 4).roundToDouble();
    final y = (r.top + r.height * f.bottom).roundToDouble();
    out.add((Rect.fromLTRB(left, y - 2, right, y + 2), 0.34));
    out.add((Rect.fromLTRB(left + 3, y + 2, right + 2, y + 4), 0.18));
  }

  add(layout.guild, _Footprint.guild);
  add(layout.vault, _Footprint.vault);
  add(layout.well, _Footprint.well);
  if (layout.front.length >= 3) {
    add(layout.front[0], _Footprint.forge);
    add(layout.front[1], _Footprint.market);
    add(layout.front[2], _Footprint.inn);
  }
  return out;
}

/// Where the forge chimney lets out smoke, per painted tier.
Offset townForgeChimney(Rect forge, int tier) {
  final top = tier <= 0 ? 25.0 : 21.0;
  return Offset(
    forge.left + forge.width * 92 / 120,
    forge.top + forge.height * top / 156,
  );
}

bool townAmbientMotionEnabled({
  required VfxQuality quality,
  required bool disableAnimations,
}) => townFolkMotionEnabled(
  quality: quality,
  disableAnimations: disableAnimations,
);

List<TownYardProp> townYardProps(TownSceneLayout layout, Size size) {
  if (layout.front.length < 3) return const [];
  final street = layout.streets.isEmpty ? layout.lane : layout.streets.first;
  const cell = TownCozyProps.laundry;
  // The laundry line stands on the grass just above the street, beside the
  // well, and keeps a few px clear of the vault's whole hit box.
  final left = math.min(
    layout.well.right + 4,
    layout.vault.left - 5 - cell.width,
  );
  final props = <TownYardProp>[
    TownYardProp(
      src: cell,
      dst: Rect.fromLTWH(
        left.roundToDouble(),
        (street.top + 2 - cell.height).floorToDouble(),
        cell.width,
        cell.height,
      ),
    ),
  ];
  return props
      .where((p) => townDecorFits(p.dst, layout, size))
      .toList(growable: false);
}

/// The one placement rule for every decor sprite (plantings, cozy props,
/// the laundry line and [townDecor]): on screen, above the party row, clear of every name chip by 2 px, and out of
/// each building's tap face (its hit box less the 6 px margin).
bool townDecorFits(Rect r, TownSceneLayout layout, Size size) {
  if (r.left < 0 || r.right > size.width) return false;
  if (r.bottom > size.height - layout.party.height + 1) return false;
  if (layout.labels.any((label) => r.overlaps(label.inflate(2)))) {
    return false;
  }
  return !layout.hitTargets.any((hit) => r.overlaps(hit.deflate(6)));
}

/// Cells of decor.png (tool/town_decor_art.py), drawn 1:1.
abstract final class TownDecorCells {
  static const flowerbed = Rect.fromLTWH(0, 11, 24, 9);
  static const flowerStrip = Rect.fromLTWH(25, 14, 16, 6);
  static const wellFlowers = Rect.fromLTWH(42, 12, 11, 8);
  static const pots = Rect.fromLTWH(54, 8, 14, 12);
  static const bush = Rect.fromLTWH(69, 9, 15, 11);
  static const bushRound = Rect.fromLTWH(85, 10, 12, 10);
  static const tuft = Rect.fromLTWH(98, 15, 7, 5);
  static const tuftFlower = Rect.fromLTWH(106, 14, 7, 6);
  static const barrel = Rect.fromLTWH(114, 6, 12, 14);
  static const sacks = Rect.fromLTWH(127, 10, 14, 10);
  static const crate = Rect.fromLTWH(142, 10, 11, 10);
  static const fence = Rect.fromLTWH(154, 9, 24, 11);
  static const wheelbarrow = Rect.fromLTWH(179, 7, 22, 13);
  static const signpost = Rect.fromLTWH(202, 0, 13, 20);
  static const cat = Rect.fromLTWH(216, 11, 10, 9);
  static const hen = Rect.fromLTWH(227, 12, 9, 8);
  static const henBrown = Rect.fromLTWH(237, 12, 9, 8);
  static const bird = Rect.fromLTWH(247, 15, 6, 5);
  static const hay = Rect.fromLTWH(254, 10, 14, 10);
}

/// True when [r] stays off every street and spur, kerbs included, so new
/// decor never sits on the cobbles.
bool townDecorOffCobbles(Rect r, TownSceneLayout layout) =>
    !layout.streets.any(r.overlaps) && !layout.approaches.any(r.overlaps);

/// Cells of decor_big.png (tool/art_src/town/decor_big.png), drawn 1:1.
abstract final class TownBigDecorCells {
  static const woodpile = Rect.fromLTWH(0, 5, 32, 33);
  static const cart = Rect.fromLTWH(34, 15, 32, 23);
  static const pond = Rect.fromLTWH(68, 5, 46, 33);
  static const fountain = Rect.fromLTWH(116, 3, 32, 35);
  static const arch = Rect.fromLTWH(150, 9, 28, 29);
  static const vegGarden = Rect.fromLTWH(180, 14, 46, 24);
  static const barrels = Rect.fromLTWH(228, 15, 24, 23);
  static const crates = Rect.fromLTWH(254, 15, 24, 23);
  static const sacks = Rect.fromLTWH(280, 18, 24, 20);
  static const appleTree = Rect.fromLTWH(306, 0, 34, 38);
  static const whiteBush = Rect.fromLTWH(342, 12, 30, 26);
  static const buntingFence = Rect.fromLTWH(374, 14, 44, 24);
}

/// Cells of townsfolk.png (tool/art_src/town/townsfolk.png): static
/// townsfolk and animals authored at the innkeeper walker's density,
/// [density] source px per logical px.
/// Street-scale dusk keeper (`lantern_keeper.png`), 4 source px per logical px.
abstract final class TownLanternKeeper {
  static const density = 4.0;
  static const cell = Rect.fromLTWH(0, 0, 38, 90);
}

abstract final class TownFolkCells {
  static const density = 4.0;
  static const blacksmith = Rect.fromLTWH(0, 8, 45, 95);
  static const vendor = Rect.fromLTWH(47, 13, 41, 90);
  static const guard = Rect.fromLTWH(90, 0, 42, 103);
  static const henKeeper = Rect.fromLTWH(134, 13, 38, 90);
  static const boy = Rect.fromLTWH(174, 29, 34, 74);
  static const girl = Rect.fromLTWH(210, 33, 32, 70);
  static const washerwoman = Rect.fromLTWH(244, 11, 51, 92);
  static const bard = Rect.fromLTWH(297, 22, 49, 81);
  static const dog = Rect.fromLTWH(348, 57, 40, 46);
  static const hen = Rect.fromLTWH(390, 73, 23, 30);
  static const henBrown = Rect.fromLTWH(415, 73, 25, 30);
  static const rooster = Rect.fromLTWH(442, 69, 28, 34);
  static const duck = Rect.fromLTWH(472, 75, 24, 28);
  static const mallard = Rect.fromLTWH(498, 75, 28, 28);
  static const cat = Rect.fromLTWH(528, 67, 29, 36);
  static const bird = Rect.fromLTWH(559, 85, 20, 18);
}

/// Which image a [TownDecorMark] is cut from.
enum TownDecorSheet { small, big, folk, cozy, keeper }

/// One static decor sprite: a cell of [sheet] drawn into [dst].
class TownDecorMark extends TownYardProp {
  const TownDecorMark({
    required super.src,
    required super.dst,
    required this.sheet,
    required this.depth,
  });

  final TownDecorSheet sheet;

  /// Paint order: lower first. Usually the foot line, so nearer sprites
  /// overlap farther ones; a rider (a duck on the pond, the bard on his
  /// bench) sorts just after its host.
  final double depth;
}

/// Static decor and townsfolk that fill the lawn: a back yard with an apple
/// tree, woodpile, vegetable bed, pond and fountain; market goods and a cart
/// on the market's street side; townsfolk at their work (the blacksmith by
/// CRAFT, a vendor by MARKET, a guard by the VAULT, a hen keeper, a
/// washerwoman at the laundry line, children and a bard on a bench); hens,
/// a dog, ducks and smaller beds, bushes and kerb tufts.
///
/// Tier 0 (timber town) is the sparsest; each painted tier adds a layer,
/// and tier 2 (banner town) is the richest. Lower tiers are placed first,
/// so a piece never moves when the town grows. Every piece passes
/// [townDecorFits] and [townDecorOffCobbles] and keeps clear of the pieces
/// placed before it (riders excepted); one that finds no clear spot on a
/// small screen is dropped, never nudged onto a tap face. Sorted by depth.
List<TownDecorMark> townDecor(TownSceneLayout layout, Size size, int tier) {
  if (layout.front.length < 3) return const [];
  final guildFace = layout.guild.deflate(6);
  final vaultFace = layout.vault.deflate(6);
  final wellFace = layout.well.deflate(6);
  final forgeFace = layout.front[0].deflate(6);
  final marketFace = layout.front[1].deflate(6);
  final innFace = layout.front[2].deflate(6);
  final street = layout.streets.isEmpty ? layout.lane : layout.streets.first;
  // The back yard: between the guild and vault tap faces, above the well.
  final yard = Rect.fromLTRB(
    guildFace.right,
    layout.grassTop,
    vaultFace.left,
    wellFace.top,
  );
  double yx(double f) => yard.left + yard.width * f;
  double yy(double f) => yard.top + yard.height * f;
  final placed = <TownDecorMark>[];

  /// First spot (centre x, foot line) that fits; null when none does.
  TownDecorMark? put(
    TownDecorSheet sheet,
    Rect src,
    List<Offset> spots, {
    TownDecorMark? on,
  }) {
    final scale = switch (sheet) {
      TownDecorSheet.folk => TownFolkCells.density,
      TownDecorSheet.keeper => TownLanternKeeper.density,
      _ => 1.0,
    };
    final w = src.width / scale;
    final h = src.height / scale;
    for (final spot in spots) {
      final dst = Rect.fromLTWH(
        (spot.dx - w / 2).roundToDouble(),
        (spot.dy - h).roundToDouble(),
        w,
        h,
      );
      if (!townDecorFits(dst, layout, size)) continue;
      if (!townDecorOffCobbles(dst, layout)) continue;
      if (on != null && !on.dst.overlaps(dst)) continue;
      if (placed.any((m) => !identical(m, on) && m.dst.overlaps(dst))) {
        continue;
      }
      final mark = TownDecorMark(
        src: src,
        dst: dst,
        sheet: sheet,
        depth: on == null ? dst.bottom : on.depth + 0.5,
      );
      placed.add(mark);
      return mark;
    }
    return null;
  }

  const big = TownDecorSheet.big;
  const folk = TownDecorSheet.folk;
  const small = TownDecorSheet.small;
  final craftGap = (forgeFace.right + marketFace.left) / 2;
  final innGap = (marketFace.right + innFace.left) / 2;
  final besideWell = (wellFace.right + vaultFace.left) / 2;

  // Tier 0: the yard's working corner, market goods, the smith and a guard.
  put(big, TownBigDecorCells.appleTree, [
    Offset(yx(0.16), yy(0.36)),
    Offset(yx(0.5), yy(0.36)),
  ]);
  put(big, TownBigDecorCells.woodpile, [
    Offset(yx(0.43), yy(0.31)),
    Offset(yx(0.75), yy(0.31)),
  ]);
  put(big, TownBigDecorCells.sacks, [
    Offset(marketFace.left + 14, marketFace.top),
  ]);
  put(big, TownBigDecorCells.barrels, [
    Offset(marketFace.right - 14, marketFace.top),
  ]);
  // Lantern keeper tends the lower street lamp (MARKET / INN gap).
  if (layout.front.length >= 3) {
    final lamps = townCozyProps(layout, size)
        .where((p) => p.src == TownCozyProps.lantern)
        .toList();
    if (lamps.length >= 2) {
      final lamp = lamps[1];
      final kw = TownLanternKeeper.cell.width / TownLanternKeeper.density;
      put(TownDecorSheet.keeper, TownLanternKeeper.cell, [
        for (final dy in const [6.0, 18.0, 30.0])
          Offset(lamp.dst.center.dx - kw * 0.55, street.bottom + dy),
      ]);
    }
  }

  put(folk, TownFolkCells.blacksmith, [
    for (final dy in const [40.0, 60.0, 80.0])
      Offset(craftGap, street.bottom + dy),
  ]);
  final guardW = TownFolkCells.guard.width / TownFolkCells.density;
  put(folk, TownFolkCells.guard, [
    Offset(vaultFace.right + guardW / 2, layout.vaultLabel.top - 2),
    Offset(vaultFace.left - guardW / 2, layout.vaultLabel.top - 2),
  ]);
  // A small hen pen in the middle of the yard.
  put(TownDecorSheet.small, TownDecorCells.fence, [Offset(yx(0.54), yy(0.69))]);
  put(TownDecorSheet.small, TownDecorCells.hay, [Offset(yx(0.46), yy(0.58))]);
  put(folk, TownFolkCells.hen, [Offset(yx(0.42), yy(0.9))]);
  put(folk, TownFolkCells.henBrown, [Offset(yx(0.56), yy(0.92))]);

  // Tier 1: a kitchen garden, the market cart, more hands at work.
  if (tier >= 1) {
    put(big, TownBigDecorCells.vegGarden, [
      Offset(yx(0.78), yy(0.29)),
      Offset(yx(0.78), yy(0.55)),
    ]);
    put(big, TownBigDecorCells.cart, [
      Offset(marketFace.center.dx, marketFace.top),
    ]);
    put(big, TownBigDecorCells.whiteBush, [
      Offset(vaultFace.left + 15, vaultFace.top - 1),
    ]);
    put(folk, TownFolkCells.vendor, [
      for (final dy in const [44.0, 64.0, 84.0])
        Offset(innGap, street.bottom + dy),
    ]);
    put(folk, TownFolkCells.henKeeper, [
      Offset(yx(0.62), yy(0.99)),
      Offset(yx(0.3), yy(0.99)),
    ]);
    final laundry = townYardProps(layout, size);
    if (laundry.isNotEmpty) {
      final line = laundry.first.dst;
      final ww = TownFolkCells.washerwoman.width / TownFolkCells.density;
      put(folk, TownFolkCells.washerwoman, [
        Offset(line.right - 2 + ww / 2, street.top),
        Offset(line.left + ww / 2, street.top),
      ]);
    }
    put(folk, TownFolkCells.dog, [
      Offset(yx(0.58), yy(0.42)),
      Offset(yx(0.3), yy(0.5)),
    ]);
    put(folk, TownFolkCells.boy, [
      Offset(wellFace.right + 18, street.top - 26),
      Offset(yx(0.9), yy(0.99)),
    ]);
    put(folk, TownFolkCells.rooster, [Offset(yx(0.25), yy(0.95))]);
    put(small, TownDecorCells.wheelbarrow, [Offset(yx(0.81), yy(0.51))]);
    put(big, TownBigDecorCells.crates, [
      Offset(vaultFace.left - 16, street.top - 26),
    ]);
    put(small, TownDecorCells.barrel, [
      Offset(innFace.right + 7, street.bottom + 60),
    ]);
    put(small, TownDecorCells.crate, [
      Offset(innFace.right + 7, street.bottom + 76),
    ]);
  }

  // Tier 2: the lush town: pond and ducks, fountain, rose arch, a bard.
  if (tier >= 2) {
    final pond = put(big, TownBigDecorCells.pond, [
      Offset(yx(0.22), yy(0.84)),
      Offset(yx(0.5), yy(0.84)),
    ]);
    if (pond != null) {
      put(folk, TownFolkCells.duck, [
        Offset(pond.dst.left + 15, pond.dst.bottom - 9),
      ], on: pond);
      put(folk, TownFolkCells.mallard, [
        Offset(pond.dst.left + 29, pond.dst.bottom - 13),
      ], on: pond);
    }
    put(big, TownBigDecorCells.fountain, [
      Offset(yx(0.81), yy(0.85)),
      Offset(yx(0.6), yy(0.85)),
    ]);
    // The rose arch frames the way from the street into the yard.
    put(big, TownBigDecorCells.arch, [
      Offset((guildFace.right + wellFace.left) / 2, wellFace.top + 18),
      Offset(yx(0.5), yy(0.64)),
    ]);
    final bench = put(TownDecorSheet.cozy, TownCozyProps.bench, [
      Offset(besideWell, street.top - 28),
    ]);
    if (bench != null) {
      put(folk, TownFolkCells.bard, [
        Offset(bench.dst.center.dx, bench.dst.bottom - 2),
      ], on: bench);
    }
    put(folk, TownFolkCells.girl, [
      Offset(forgeFace.left / 2, street.bottom + 50),
      Offset(yx(0.95), yy(0.99)),
    ]);
    put(folk, TownFolkCells.hen, [Offset(yx(0.08), yy(0.97))]);
    put(folk, TownFolkCells.cat, [Offset(yx(0.02) + 5, yy(0.5))]);
    put(big, TownBigDecorCells.buntingFence, [Offset(yx(0.5), yy(0.2))]);
    put(small, TownDecorCells.barrel, [
      Offset(guildFace.left / 2, street.top - 4),
    ]);
  }

  // The small layer (decor.png) fills what is left, around the big pieces.
  final w = size.width;
  Offset foot(Rect src, double left, double bottom) =>
      Offset(left + src.width / 2, bottom);
  void dot(Rect src, double left, double bottom) =>
      put(small, src, [foot(src, left, bottom)]);
  dot(TownDecorCells.wellFlowers, layout.well.left - 6, layout.well.bottom);
  dot(TownDecorCells.signpost, 2, street.bottom + 20);
  dot(TownDecorCells.bushRound, yard.right - 9, yard.bottom + 32);
  for (final f in const [0.03, 0.33, 0.55, 0.95]) {
    dot(TownDecorCells.tuft, w * f - 3, street.top);
  }
  for (final f in const [0.06, 0.4, 0.6, 0.9]) {
    dot(TownDecorCells.tuft, w * f - 3, street.bottom + 5);
  }
  if (tier >= 1) {
    dot(TownDecorCells.flowerStrip, layout.guild.right - 22, street.top);
    dot(TownDecorCells.flowerStrip, layout.guild.left + 6, street.top);
    dot(TownDecorCells.pots, 1, layout.front[0].bottom - 2);
    for (final f in const [0.2, 0.78]) {
      dot(TownDecorCells.tuftFlower, w * f - 3, street.bottom + 6);
    }
  }
  if (tier >= 2) {
    dot(TownDecorCells.flowerbed, yard.left + 2, yy(0.5));
    dot(TownDecorCells.bird, yx(0.47), yy(0.08));
    dot(TownDecorCells.bush, layout.vault.right - 20, layout.vault.top - 2);
    for (final f in const [0.15, 0.45, 0.7]) {
      dot(TownDecorCells.tuftFlower, w * f - 3, street.top);
    }
  }
  final order = [for (var i = 0; i < placed.length; i++) i]
    ..sort((a, b) {
      final byDepth = placed[a].depth.compareTo(placed[b].depth);
      return byDepth != 0 ? byDepth : a.compareTo(b);
    });
  return [for (final i in order) placed[i]];
}

/// A planting is drawn when it passes [townDecorFits] and no big decor
/// piece (tree, woodpile, garden, pond...) of this [tier] covers it; the
/// bigger piece replaces the lawn clump under it.
bool townPlantingShown(Rect rect, TownSceneLayout layout, Size size, int tier) {
  if (!townDecorFits(rect, layout, size)) return false;
  final core = rect.deflate(4);
  return !townDecor(
    layout,
    size,
    tier,
  ).any((m) => m.sheet == TownDecorSheet.big && m.dst.overlaps(core));
}

/// Static yard props (barrel, crate, laundry line), cozy street props,
/// warm light pools and foundation shadows. Sits under the buildings.
class TownAmbientLayer extends StatefulWidget {
  const TownAmbientLayer({
    super.key,
    required this.layout,
    required this.size,
    this.tier = 0,
  });

  final TownSceneLayout layout;
  final Size size;

  /// Painted town tier (0..2); more decor at higher tiers.
  final int tier;

  @override
  State<TownAmbientLayer> createState() => _TownAmbientLayerState();
}

class _TownAmbientLayerState extends State<TownAmbientLayer> {
  ImageStream? _propStream;
  ImageStreamListener? _propListener;
  ui.Image? _props;
  ImageStream? _cozyStream;
  ImageStreamListener? _cozyListener;
  ui.Image? _cozy;
  ImageStream? _decorStream;
  ImageStreamListener? _decorListener;
  ui.Image? _decor;
  ImageStream? _bigStream;
  ImageStreamListener? _bigListener;
  ui.Image? _big;
  ImageStream? _folkStream;
  ImageStreamListener? _folkListener;
  ui.Image? _folk;
  ImageStream? _keeperStream;
  ImageStreamListener? _keeperListener;
  ui.Image? _keeper;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolveImages();
  }

  void _resolveImages() {
    final config = createLocalImageConfiguration(context);
    final props = AssetImage(CustomAssets.townYardProps).resolve(config);
    if (props.key != _propStream?.key) {
      final listener = _propListener ??= ImageStreamListener((info, _) {
        if (!mounted || identical(_props, info.image)) return;
        setState(() => _props = info.image);
      });
      _propStream?.removeListener(listener);
      _propStream = props;
      props.addListener(listener);
    }
    final cozy = AssetImage(CustomAssets.townCozyProps).resolve(config);
    if (cozy.key != _cozyStream?.key) {
      final listener = _cozyListener ??= ImageStreamListener((info, _) {
        if (!mounted || identical(_cozy, info.image)) return;
        setState(() => _cozy = info.image);
      });
      _cozyStream?.removeListener(listener);
      _cozyStream = cozy;
      cozy.addListener(listener);
    }
    final decor = AssetImage(CustomAssets.townDecor).resolve(config);
    if (decor.key != _decorStream?.key) {
      final listener = _decorListener ??= ImageStreamListener((info, _) {
        if (!mounted || identical(_decor, info.image)) return;
        setState(() => _decor = info.image);
      });
      _decorStream?.removeListener(listener);
      _decorStream = decor;
      decor.addListener(listener);
    }
    final big = AssetImage(CustomAssets.townDecorBig).resolve(config);
    if (big.key != _bigStream?.key) {
      final listener = _bigListener ??= ImageStreamListener((info, _) {
        if (!mounted || identical(_big, info.image)) return;
        setState(() => _big = info.image);
      });
      _bigStream?.removeListener(listener);
      _bigStream = big;
      big.addListener(listener);
    }
    final folk = AssetImage(CustomAssets.townFolkStatic).resolve(config);
    if (folk.key != _folkStream?.key) {
      final listener = _folkListener ??= ImageStreamListener((info, _) {
        if (!mounted || identical(_folk, info.image)) return;
        setState(() => _folk = info.image);
      });
      _folkStream?.removeListener(listener);
      _folkStream = folk;
      folk.addListener(listener);
    }
    final keeper = AssetImage(CustomAssets.townLanternKeeper).resolve(config);
    if (keeper.key != _keeperStream?.key) {
      final listener = _keeperListener ??= ImageStreamListener((info, _) {
        if (!mounted || identical(_keeper, info.image)) return;
        setState(() => _keeper = info.image);
      });
      _keeperStream?.removeListener(listener);
      _keeperStream = keeper;
      keeper.addListener(listener);
    }
  }

  @override
  void dispose() {
    final propListener = _propListener;
    if (propListener != null) _propStream?.removeListener(propListener);
    final cozyListener = _cozyListener;
    if (cozyListener != null) _cozyStream?.removeListener(cozyListener);
    final decorListener = _decorListener;
    if (decorListener != null) _decorStream?.removeListener(decorListener);
    final bigListener = _bigListener;
    if (bigListener != null) _bigStream?.removeListener(bigListener);
    final folkListener = _folkListener;
    if (folkListener != null) _folkStream?.removeListener(folkListener);
    final keeperListener = _keeperListener;
    if (keeperListener != null) _keeperStream?.removeListener(keeperListener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        key: const ValueKey('town-ambient'),
        child: CustomPaint(
          painter: _AmbientPainter(
            props: _props,
            cozy: _cozy,
            decor: _decor,
            big: _big,
            folk: _folk,
            keeper: _keeper,
            layout: widget.layout,
            size: widget.size,
            tier: widget.tier,
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _AmbientPainter extends CustomPainter {
  _AmbientPainter({
    required this.props,
    required this.cozy,
    required this.decor,
    required this.big,
    required this.folk,
    required this.keeper,
    required this.layout,
    required this.size,
    required this.tier,
  });

  final ui.Image? props;
  final ui.Image? cozy;
  final ui.Image? decor;
  final ui.Image? big;
  final ui.Image? folk;
  final ui.Image? keeper;
  final TownSceneLayout layout;
  final Size size;
  final int tier;

  @override
  void paint(Canvas canvas, Size canvasSize) {
    final shade = Paint()..isAntiAlias = false;
    for (final (rect, alpha) in townGroundShadows(layout)) {
      shade.color = _ink.withValues(alpha: alpha);
      canvas.drawRect(rect, shade);
    }
    _paintPools(canvas);
    final paint = Paint()..filterQuality = FilterQuality.none;
    final propImage = props;
    if (propImage != null) {
      for (final mark in townYardProps(layout, size)) {
        canvas.drawImageRect(propImage, mark.src, mark.dst, paint);
      }
    }
    for (final mark in townDecor(layout, size, tier)) {
      final image = switch (mark.sheet) {
        TownDecorSheet.small => decor,
        TownDecorSheet.big => big,
        TownDecorSheet.folk => folk,
        TownDecorSheet.cozy => cozy,
        TownDecorSheet.keeper => keeper,
      };
      if (image != null) {
        canvas.drawImageRect(image, mark.src, mark.dst, paint);
      }
    }
    final cozyImage = cozy;
    if (cozyImage != null) {
      for (final mark in townCozyProps(layout, size)) {
        canvas.drawImageRect(cozyImage, mark.src, mark.dst, paint);
      }
    }
  }

  static const _ink = GameTheme.townShadowInk;
  static const _lamp = GameTheme.townLampLight;

  /// Three stepped ellipses per pool, added onto the lawn. Hard edges on
  /// whole pixels so the light reads as pixel art, not a blur.
  void _paintPools(Canvas canvas) {
    final glow = Paint()
      ..blendMode = BlendMode.plus
      ..isAntiAlias = false;
    for (final pool in townLightPools(layout, size)) {
      for (final (scale, alpha) in const [
        (1.0, 0.07),
        (0.72, 0.07),
        (0.44, 0.08),
      ]) {
        final rx = (pool.radiusX * scale).roundToDouble();
        final ry = math.max(2.0, (pool.radiusY * scale).roundToDouble());
        glow.color = _lamp.withValues(alpha: alpha * pool.strength);
        canvas.drawOval(
          Rect.fromLTRB(
            (pool.center.dx - rx).roundToDouble(),
            (pool.center.dy - ry).roundToDouble(),
            (pool.center.dx + rx).roundToDouble(),
            (pool.center.dy + ry).roundToDouble(),
          ),
          glow,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_AmbientPainter oldDelegate) =>
      oldDelegate.props != props ||
      oldDelegate.cozy != cozy ||
      oldDelegate.decor != decor ||
      oldDelegate.big != big ||
      oldDelegate.folk != folk ||
      oldDelegate.tier != tier ||
      oldDelegate.layout != layout ||
      oldDelegate.size != size;
}

/// Smoke puffs from the forge chimney. Minimal VFX draws none. The system
/// reduce-motion flag holds one still frame. The ticker stops offstage
/// ([TickerMode]) and when the app is backgrounded.
class TownChimneySmoke extends StatefulWidget {
  const TownChimneySmoke({
    super.key,
    required this.origin,
    required this.quality,
    required this.disableAnimations,
  });

  final Offset origin;
  final VfxQuality quality;
  final bool disableAnimations;

  static const loop = Duration(milliseconds: 3600);
  static const puffs = 4;

  /// Still frame used when motion is off.
  static const stillT = 0.35;

  @override
  State<TownChimneySmoke> createState() => _TownChimneySmokeState();
}

/// One puff at loop time [t] (0..1). Rises, drifts right, grows, fades.
({Offset center, double radius, double alpha}) townSmokePuff(
  Offset origin,
  double t,
  int i,
) {
  final p = (t + i / TownChimneySmoke.puffs) % 1.0;
  final fadeIn = math.min(1.0, p / 0.12);
  return (
    center: Offset(
      origin.dx + p * 7 + math.sin(p * math.pi * 2) * 1.2,
      origin.dy - 2 - p * 22,
    ),
    radius: 1.5 + p * 3.5,
    alpha: (1 - p) * 0.6 * fadeIn,
  );
}

class _TownChimneySmokeState extends State<TownChimneySmoke>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  AnimationController? _clock;
  bool _resumed = true;

  bool get _visible => widget.quality != VfxQuality.minimal;

  bool get _allowMotion =>
      _visible &&
      !widget.disableAnimations &&
      _resumed &&
      TickerMode.valuesOf(context).enabled;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(TownChimneySmoke oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTicker();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (resumed == _resumed) return;
    setState(() {
      _resumed = resumed;
      _syncTicker();
    });
  }

  void _syncTicker() {
    if (!_allowMotion) {
      _clock?.stop();
      return;
    }
    _clock ??= AnimationController(
      vsync: this,
      duration: TownChimneySmoke.loop,
    );
    if (!_clock!.isAnimating) _clock!.repeat();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    return IgnorePointer(
      child: RepaintBoundary(
        key: const ValueKey('town-smoke'),
        child: CustomPaint(
          painter: _SmokePainter(
            origin: widget.origin,
            clock: _allowMotion ? _clock : null,
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _SmokePainter extends CustomPainter {
  _SmokePainter({required this.origin, required this.clock})
    : super(repaint: clock);

  final Offset origin;
  final AnimationController? clock;

  static const _lit = GameTheme.townSmokeLit;
  static const _shade = GameTheme.townSmokeShade;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock?.value ?? TownChimneySmoke.stillT;
    final paint = Paint()..isAntiAlias = false;
    for (var i = TownChimneySmoke.puffs - 1; i >= 0; i--) {
      final puff = townSmokePuff(origin, t, i);
      if (puff.alpha <= 0.01) continue;
      // A disc of whole pixels; the lower right is the shaded side.
      final r = puff.radius.round();
      final cx = puff.center.dx.roundToDouble();
      final cy = puff.center.dy.roundToDouble();
      for (var dy = -r; dy <= r; dy++) {
        for (var dx = -r; dx <= r; dx++) {
          if (dx * dx + dy * dy > r * r + r) continue;
          paint.color = (dx + dy > 0 ? _shade : _lit).withValues(
            alpha: puff.alpha,
          );
          canvas.drawRect(Rect.fromLTWH(cx + dx, cy + dy, 1, 1), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_SmokePainter oldDelegate) =>
      oldDelegate.origin != origin || oldDelegate.clock != clock;
}

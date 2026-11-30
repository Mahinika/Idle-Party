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
          0.9,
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

/// Static decor that fills the lawn: beds, bushes, kerb tufts, yard goods
/// by CRAFT and MARKET, a fence, wheelbarrow and hay in the back yard, a
/// signpost at the town edge, and small life (hens, a cat, a bird).
///
/// Tier 0 (timber town) is the sparsest; each painted tier adds a layer,
/// and tier 2 (banner town) is the richest. Every piece passes
/// [townDecorFits] and [townDecorOffCobbles]; one that does not fit a
/// screen is dropped, never nudged onto a tap face.
List<TownYardProp> townDecor(TownSceneLayout layout, Size size, int tier) {
  if (layout.front.length < 3) return const [];
  final guild = layout.guild;
  final vault = layout.vault;
  final well = layout.well;
  final forge = layout.front[0];
  final market = layout.front[1];
  final street = layout.streets.isEmpty ? layout.lane : layout.streets.first;
  // The back yard: between the guild and the vault, above the well.
  final yardLeft = guild.right;
  final yardRight = vault.left;
  final yardBottom = well.top;
  TownYardProp at(Rect src, double left, double bottom) => TownYardProp(
    src: src,
    dst: Rect.fromLTWH(
      left.roundToDouble(),
      (bottom - src.height).roundToDouble(),
      src.width,
      src.height,
    ),
  );
  final w = size.width;
  final props = <TownYardProp>[
    // Tier 0: a little life and the basics.
    at(TownDecorCells.fence, yardRight - 30, yardBottom - 22),
    at(TownDecorCells.hen, (yardLeft + yardRight) / 2 - 8, yardBottom - 8),
    at(TownDecorCells.wellFlowers, well.left - 6, well.bottom),
    at(TownDecorCells.signpost, 2, street.bottom + 20),
    // Market stock on the street side, behind the stall.
    at(TownDecorCells.sacks, market.left + 10, market.top + 5),
    at(TownDecorCells.bushRound, yardRight - 15, yardBottom + 26),
    for (final f in const [0.03, 0.33, 0.55, 0.95])
      at(TownDecorCells.tuft, w * f - 3, street.top),
    for (final f in const [0.06, 0.4, 0.6, 0.9])
      at(TownDecorCells.tuft, w * f - 3, street.bottom + 5),
    if (tier >= 1) ...[
      at(TownDecorCells.wheelbarrow, yardLeft + 8, yardBottom - 4),
      at(TownDecorCells.henBrown, yardRight - 44, yardBottom - 2),
      at(TownDecorCells.cat, yardRight - 8, street.top),
      at(TownDecorCells.flowerStrip, guild.right - 22, street.top),
      at(TownDecorCells.flowerStrip, guild.left + 6, street.top),
      at(TownDecorCells.barrel, market.right - 22, market.top + 5),
      at(TownDecorCells.pots, 1, forge.bottom - 2),
      for (final f in const [0.2, 0.78])
        at(TownDecorCells.tuftFlower, w * f - 3, street.bottom + 6),
    ],
    if (tier >= 2) ...[
      at(TownDecorCells.fence, yardRight - 54, yardBottom - 22),
      at(TownDecorCells.bird, yardRight - 28, yardBottom - 31),
      at(TownDecorCells.hay, yardLeft + 32, yardBottom - 16),
      at(TownDecorCells.flowerbed, yardLeft + 2, yardBottom - 22),
      at(TownDecorCells.bush, vault.left + 10, vault.top - 2),
      at(TownDecorCells.crate, market.left + 25, market.top + 5),
      at(TownDecorCells.hen, yardRight - 70, yardBottom - 18),
      for (final f in const [0.15, 0.45, 0.7])
        at(TownDecorCells.tuftFlower, w * f - 3, street.top),
    ],
  ];
  return props
      .where(
        (p) =>
            townDecorFits(p.dst, layout, size) &&
            townDecorOffCobbles(p.dst, layout),
      )
      .toList(growable: false);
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
  }

  @override
  void dispose() {
    final propListener = _propListener;
    if (propListener != null) _propStream?.removeListener(propListener);
    final cozyListener = _cozyListener;
    if (cozyListener != null) _cozyStream?.removeListener(cozyListener);
    final decorListener = _decorListener;
    if (decorListener != null) _decorStream?.removeListener(decorListener);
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
    required this.layout,
    required this.size,
    required this.tier,
  });

  final ui.Image? props;
  final ui.Image? cozy;
  final ui.Image? decor;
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
    final decorImage = decor;
    if (decorImage != null) {
      for (final mark in townDecor(layout, size, tier)) {
        canvas.drawImageRect(decorImage, mark.src, mark.dst, paint);
      }
    }
    final propImage = props;
    if (propImage != null) {
      for (final mark in townYardProps(layout, size)) {
        canvas.drawImageRect(propImage, mark.src, mark.dst, paint);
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

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../models/loot.dart';
import '../spatial/loot_glow_hold.dart';
import '../spatial/spatial_combat.dart';
import 'dungeon_bar_layout.dart';
import 'game_theme.dart';

/// Epic and legendary light that stays after the fight floor is gone.
///
/// While the drop is still on the floor, the dungeon painter draws it under
/// the party. Once the floor is torn down the picture is carried here for
/// the rest of its 1.5 seconds.
class LootGlowLayer extends StatefulWidget {
  const LootGlowLayer({super.key});

  @override
  State<LootGlowLayer> createState() => _LootGlowLayerState();
}

class _LootGlowLayerState extends State<LootGlowLayer>
    with SingleTickerProviderStateMixin {
  final _key = GlobalKey();
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  Offset _origin = Offset.zero;

  void _syncOrigin() {
    final box = _key.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) return;
    _origin = box.localToGlobal(Offset.zero);
  }

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    LootGlowHold.onCarry = _ensureTicking;
  }

  void _ensureTicking() {
    if (!mounted) return;
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
    _syncOrigin();
    setState(() {});
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1000000.0;
    _last = elapsed;
    if (dt <= 0 || dt > 0.5) return;
    final had = LootGlowHold.pictures.any((picture) => picture.carried);
    LootGlowHold.tick(dt);
    final has = LootGlowHold.pictures.any((picture) => picture.carried);
    if (!has && _ticker.isActive) _ticker.stop();
    if ((had || has) && mounted) {
      _syncOrigin();
      setState(() {});
    }
  }

  @override
  void dispose() {
    if (LootGlowHold.onCarry == _ensureTicking) LootGlowHold.onCarry = null;
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _syncOrigin();
    return IgnorePointer(
      child: CustomPaint(
        key: _key,
        painter: _LootGlowPainter(_origin),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _LootGlowPainter extends CustomPainter {
  _LootGlowPainter(this.origin);

  final Offset origin;

  static final TextPainter _label = TextPainter(
    textDirection: TextDirection.ltr,
  );

  @override
  void paint(Canvas canvas, Size size) {
    for (final picture in LootGlowHold.pictures) {
      if (!picture.carried) continue;
      final sx = picture.screenX;
      final sy = picture.screenY;
      if (sx == null || sy == null) continue;
      final local = Offset(sx - origin.dx, sy - origin.dy);
      final tile = picture.screenTile;
      final rarity = LootRarity
          .values[picture.rarityIndex.clamp(0, LootRarity.values.length - 1)];
      final pool = rarity == LootRarity.epic
          ? GameTheme.lootGlowEpic
          : GameTheme.rarityLegendary;
      final radius = tile * 2.15;
      canvas.drawCircle(
        local,
        radius,
        Paint()..color = pool.withValues(alpha: 0.55),
      );
      canvas.drawCircle(
        local,
        radius * 0.72,
        Paint()..color = pool.withValues(alpha: 0.88),
      );
      canvas.drawCircle(
        local,
        radius * 0.92,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(2.5, tile * 0.09)
          ..color = pool.withValues(alpha: 0.95),
      );
      if (picture.label.isEmpty) continue;
      final name = Color(combatLootLabelArgb(rarity));
      final sizePx = math.max(GameTheme.hudPixelComfort, tile * 0.4);
      _label.text = TextSpan(
        text: picture.label,
        style: GameTheme.pixelCached(size: sizePx, color: name),
      );
      _label.layout(maxWidth: tile * 4.2);
      final chip = DungeonBarLayout.lootNameChipRect(
        centerX: local.dx,
        centerY: local.dy,
        tile: tile,
        width: _label.width + tile * 0.36,
        height: _label.height + tile * 0.16,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(chip, const Radius.circular(3)),
        Paint()..color = GameTheme.lootNamePlate,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(chip, const Radius.circular(3)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.5, tile * 0.04)
          ..color = name,
      );
      _label.paint(
        canvas,
        Offset(chip.left + tile * 0.12, chip.center.dy - _label.height / 2),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LootGlowPainter oldDelegate) => true;
}

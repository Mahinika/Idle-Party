part of 'spatial_dungeon_view.dart';

/// Epic and legendary pictures, painted after death bursts.
extension _DungeonPaintLootLinger on _TileRoomPainter {
  static final TextPainter _label = TextPainter(
    textDirection: TextDirection.ltr,
  );

  void paintLingeringEpicLoot(
    Canvas canvas,
    double tile,
    double originX,
    double originY,
  ) {
    if (tile <= 0) return;
    for (final loot in world.groundLoot) {
      if (!combatLootPictureVisible(loot)) continue;
      if (!_inView(loot.x, loot.y, pad: 2)) continue;
      final color = Color(combatLootLabelArgb(loot.drop.rarity));
      final calm = presentationCalm || vfxQuality == VfxQuality.minimal;
      final pulse = !calm && showLootPulse
          ? 0.85 + 0.15 * math.sin(loot.age * 6)
          : 1.0;
      final c = Offset(originX + loot.x * tile, originY + loot.y * tile);
      if (vfxQuality != VfxQuality.minimal) {
        final pillarH = tile * (calm ? 1.7 : 2.15 * pulse);
        final pillarW = tile * 0.28;
        _SoftGlow.blit(
          canvas,
          c.translate(0, -pillarH * 0.45),
          pillarW,
          color.withValues(alpha: calm ? 0.45 : 0.7),
          blend: BlendMode.srcOver,
        );
        canvas.drawRect(
          Rect.fromCenter(
            center: c.translate(0, -pillarH * 0.42),
            width: pillarW,
            height: pillarH,
          ),
          Paint()
            ..shader = ui.Gradient.linear(
              c.translate(0, -pillarH),
              c,
              [
                color.withValues(alpha: 0.05),
                color.withValues(alpha: calm ? 0.55 : 0.8),
              ],
            ),
        );
        canvas.drawCircle(
          c,
          tile * (0.62 + loot.drop.rarity.index * 0.02) * pulse,
          Paint()..color = color.withValues(alpha: 0.9),
        );
        if (showRareLootRing || vfxQuality == VfxQuality.full) {
          canvas.drawCircle(
            c,
            tile * 0.78 * pulse,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = math.max(2.5, tile * 0.09)
              ..color = color.withValues(alpha: 0.95),
          );
        }
      }
      final path = KenneyAssets.lootDropIconFor(loot.drop);
      final img =
          lootByPath[path] ??
          switch (loot.kind) {
            GroundLootKind.gold => coin,
            GroundLootKind.essence => vial,
            GroundLootKind.gear => sword,
            GroundLootKind.chest => chest,
          };
      final scale = loot.kind == GroundLootKind.chest ? 0.55 : 0.48;
      final side = tile * scale;
      _drawImage(
        canvas,
        img,
        Rect.fromCenter(center: c, width: side, height: side),
      );
      final item = loot.drop.equipment;
      final text = item == null
          ? loot.drop.name
          : (item.combatPopLabel.isEmpty ? item.name : item.combatPopLabel);
      if (text.isEmpty) continue;
      final size = math.max(GameTheme.hudPixelComfort, tile * 0.42);
      _label.text = TextSpan(
        text: text,
        style: GameTheme.pixelCached(size: size, color: color),
      );
      _label.layout(maxWidth: tile * 4.2);
      final plate = Rect.fromCenter(
        center: c.translate(0, -tile * 0.72),
        width: _label.width + tile * 0.28,
        height: _label.height + tile * 0.12,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(plate, const Radius.circular(3)),
        Paint()..color = const Color(0xE6100C08),
      );
      _label.paint(
        canvas,
        Offset(
          plate.left + (plate.width - _label.width) / 2,
          plate.top + (plate.height - _label.height) / 2,
        ),
      );
    }
  }
}

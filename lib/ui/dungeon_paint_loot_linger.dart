part of 'spatial_dungeon_view.dart';

/// Epic and legendary pictures.
///
/// The glow is painted on the floor, before bodies. The icon and name are
/// painted after that glow and before heroes, HP bars, and floating numbers.
extension _DungeonPaintLootLinger on _TileRoomPainter {
  static final TextPainter _label = TextPainter(
    textDirection: TextDirection.ltr,
  );

  void paintLingeringEpicGround(
    Canvas canvas,
    double tile,
    double originX,
    double originY,
  ) {
    if (tile <= 0 || vfxQuality == VfxQuality.minimal) return;
    for (final loot in world.groundLoot) {
      if (!combatLootPictureVisible(loot)) continue;
      if (!_inView(loot.x, loot.y, pad: 2)) continue;
      final color = Color(combatLootLabelArgb(loot.drop.rarity));
      final calm = presentationCalm;
      final pulse = !calm && showLootPulse
          ? 0.85 + 0.15 * math.sin(loot.age * 6)
          : 1.0;
      final c = Offset(originX + loot.x * tile, originY + loot.y * tile);
      final pillarH = tile * (calm ? 0.55 : 0.85);
      final pillarW = tile * 0.1;
      canvas.drawRect(
        Rect.fromCenter(
          center: c.translate(0, -pillarH * 0.35),
          width: pillarW,
          height: pillarH,
        ),
        Paint()
          ..shader = ui.Gradient.linear(
            c.translate(0, -pillarH),
            c,
            [
              color.withValues(alpha: 0.02),
              color.withValues(alpha: calm ? 0.12 : 0.2),
            ],
          ),
      );
      canvas.drawCircle(
        c,
        tile * 0.36 * pulse,
        Paint()..color = color.withValues(alpha: calm ? 0.16 : 0.26),
      );
      if (showRareLootRing || vfxQuality == VfxQuality.full) {
        canvas.drawCircle(
          c,
          tile * 0.5 * pulse,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.5, tile * 0.045)
            ..color = color.withValues(alpha: calm ? 0.35 : 0.55),
        );
      }
    }
  }

  void paintLingeringEpicIcon(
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
      final c = Offset(originX + loot.x * tile, originY + loot.y * tile);
      final path = KenneyAssets.lootDropIconFor(loot.drop);
      final img =
          lootByPath[path] ??
          switch (loot.kind) {
            GroundLootKind.gold => coin,
            GroundLootKind.essence => vial,
            GroundLootKind.gear => sword,
            GroundLootKind.chest => chest,
          };
      final side = tile * 1.35;
      final rect = Rect.fromCenter(center: c, width: side, height: side);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: c, width: side * 0.7, height: side * 0.7),
          const Radius.circular(3),
        ),
        Paint()..color = GameTheme.lootNamePlate,
      );
      final kick = math.max(1.5, tile * 0.07);
      for (final shift in const [
        Offset(-1, 0),
        Offset(1, 0),
        Offset(0, -1),
        Offset(0, 1),
      ]) {
        _drawImage(canvas, img, rect.shift(shift * kick), tint: GameTheme.ink);
      }
      _drawImage(canvas, img, rect);
      final item = loot.drop.equipment;
      final text = item == null
          ? loot.drop.name
          : (item.combatPopLabel.isEmpty ? item.name : item.combatPopLabel);
      if (text.isEmpty) continue;
      final size = math.max(GameTheme.hudPixelComfort, tile * 0.38);
      _label.text = TextSpan(
        text: text,
        style: GameTheme.pixelCached(size: size, color: color),
      );
      _label.layout(maxWidth: tile * 4.2);
      final plate = Rect.fromCenter(
        center: c.translate(0, -side * 0.62),
        width: _label.width + tile * 0.28,
        height: _label.height + tile * 0.1,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(plate, const Radius.circular(3)),
        Paint()..color = GameTheme.lootNamePlate,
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

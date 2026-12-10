part of 'spatial_dungeon_view.dart';

/// Epic and legendary pictures.
///
/// The floor pool, rings, rays, and the lower pillar paint before bodies.
/// The name chip paints after the bodies, above the HP bar. Numbers paint
/// after the chip.
extension _DungeonPaintLootLinger on _TileRoomPainter {
  static final TextPainter _label = TextPainter(
    textDirection: TextDirection.ltr,
  );

  Color _glowColor(LootRarity rarity) {
    if (rarity == LootRarity.epic) return GameTheme.lootGlowEpic;
    return Color(combatLootLabelArgb(rarity));
  }

  void paintLingeringEpicGround(
    Canvas canvas,
    double tile,
    double originX,
    double originY,
  ) {
    if (tile <= 0) return;
    for (final loot in world.groundLoot) {
      if (!combatLootPictureVisible(loot)) continue;
      if (!_inView(loot.x, loot.y, pad: 3)) continue;
      final color = _glowColor(loot.drop.rarity);
      final calm = presentationCalm || vfxQuality == VfxQuality.minimal;
      final pulse = !calm && showLootPulse
          ? 0.88 + 0.12 * math.sin(loot.age * 6)
          : 1.0;
      final c = Offset(originX + loot.x * tile, originY + loot.y * tile);
      final radius = tile * (calm ? 1.85 : 2.35) * pulse;
      if (vfxQuality != VfxQuality.minimal) {
        _SoftGlow.blit(
          canvas,
          c,
          radius,
          color.withValues(alpha: calm ? 0.55 : 0.85),
          blend: BlendMode.srcOver,
        );
      }
      canvas.drawCircle(
        c,
        radius,
        Paint()..color = color.withValues(alpha: calm ? 0.34 : 0.5),
      );
      canvas.drawCircle(
        c,
        tile * 1.05 * pulse,
        Paint()..color = color.withValues(alpha: calm ? 0.42 : 0.68),
      );
      if (showRareLootRing || vfxQuality != VfxQuality.minimal) {
        canvas.drawCircle(
          c,
          radius * 0.92,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(2.5, tile * 0.09)
            ..color = color.withValues(alpha: calm ? 0.75 : 0.95),
        );
        canvas.drawCircle(
          c,
          tile * 1.25 * pulse,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.5, tile * 0.05)
            ..color = color.withValues(alpha: 0.7),
        );
        if (!calm) {
          for (var i = 0; i < 8; i++) {
            final angle = loot.age * 0.8 + i * math.pi / 4;
            final len = radius * (i.isEven ? 0.95 : 0.72);
            canvas.drawLine(
              c,
              c + Offset(math.cos(angle), math.sin(angle)) * len,
              Paint()
                ..strokeWidth = math.max(1.4, tile * 0.04)
                ..color = color.withValues(alpha: 0.55),
            );
          }
        }
        if (!calm && loot.drop.rarity == LootRarity.legendary) {
          // Legendary: a tall beam of light, so it is seen across the room.
          final beamH = tile * 7.0 * math.min(1.0, loot.age * 3);
          final beamW = tile * (0.5 + 0.06 * math.sin(loot.age * 7));
          canvas.drawRect(
            Rect.fromLTRB(
              c.dx - beamW / 2,
              c.dy - beamH,
              c.dx + beamW / 2,
              c.dy,
            ),
            Paint()
              ..shader = ui.Gradient.linear(
                c,
                c.translate(0, -beamH),
                [
                  color.withValues(alpha: 0.75),
                  color.withValues(alpha: 0.0),
                ],
              ),
          );
        }
        final lowerH = tile * (calm ? 0.85 : 1.2);
        final lowerW = tile * 0.26;
        canvas.drawRect(
          Rect.fromCenter(
            center: c.translate(0, -lowerH * 0.42),
            width: lowerW,
            height: lowerH,
          ),
          Paint()
            ..shader = ui.Gradient.linear(
              c.translate(0, -lowerH),
              c,
              [
                color.withValues(alpha: 0.05),
                color.withValues(alpha: calm ? 0.35 : 0.62),
              ],
            ),
        );
      }
    }
  }

  void paintLingeringEpicChip(
    Canvas canvas,
    double tile,
    double originX,
    double originY,
  ) {
    if (tile <= 0) return;
    for (final loot in world.groundLoot) {
      if (!combatLootPictureVisible(loot)) continue;
      if (!_inView(loot.x, loot.y, pad: 3)) continue;
      final nameColor = Color(combatLootLabelArgb(loot.drop.rarity));
      final glow = _glowColor(loot.drop.rarity);
      final c = Offset(originX + loot.x * tile, originY + loot.y * tile);
      final item = loot.drop.equipment;
      final text = item == null
          ? loot.drop.name
          : (item.combatPopLabel.isEmpty ? item.name : item.combatPopLabel);
      if (text.isEmpty) continue;
      final size = math.max(GameTheme.hudPixelComfort, tile * 0.4);
      _label.text = TextSpan(
        text: text,
        style: GameTheme.pixelCached(size: size, color: nameColor),
      );
      _label.layout(maxWidth: tile * 4.2);
      final iconSide = math.max(_label.height, tile * 0.55);
      final chipW = _label.width + iconSide + tile * 0.42;
      final chipH = math.max(_label.height, iconSide) + tile * 0.16;
      final chip = DungeonBarLayout.lootNameChipRect(
        centerX: c.dx,
        centerY: c.dy,
        tile: tile,
        width: chipW,
        height: chipH,
      );
      if (vfxQuality != VfxQuality.minimal && !presentationCalm) {
        final shaftTop = chip.bottom;
        final barTop = DungeonBarLayout.top(
          centerY: c.dy,
          tile: tile,
          scale: DungeonBarLayout.lootClearScale,
        );
        final shaftBottom = barTop - tile * 0.04;
        if (shaftBottom > shaftTop + 2) {
          canvas.drawRect(
            Rect.fromLTRB(
              c.dx - tile * 0.06,
              shaftTop,
              c.dx + tile * 0.06,
              shaftBottom,
            ),
            Paint()..color = glow.withValues(alpha: 0.2),
          );
        }
      }
      canvas.drawRRect(
        RRect.fromRectAndRadius(chip, const Radius.circular(3)),
        Paint()..color = GameTheme.lootNamePlate,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(chip, const Radius.circular(3)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.5, tile * 0.04)
          ..color = nameColor,
      );
      final path = KenneyAssets.lootDropIconFor(loot.drop);
      final img =
          lootByPath[path] ??
          switch (loot.kind) {
            GroundLootKind.gold => coin,
            GroundLootKind.essence => vial,
            GroundLootKind.gear => sword,
            GroundLootKind.chest => chest,
          };
      final icon = Rect.fromLTWH(
        chip.left + tile * 0.08,
        chip.center.dy - iconSide / 2,
        iconSide,
        iconSide,
      );
      final kick = math.max(1.0, tile * 0.035);
      for (final shift in const [
        Offset(-1, 0),
        Offset(1, 0),
        Offset(0, -1),
        Offset(0, 1),
      ]) {
        _drawImage(canvas, img, icon.shift(shift * kick), tint: GameTheme.ink);
      }
      _drawImage(canvas, img, icon);
      _label.paint(
        canvas,
        Offset(
          icon.right + tile * 0.08,
          chip.center.dy - _label.height / 2,
        ),
      );
    }
  }
}

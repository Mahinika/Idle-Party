import 'dart:math' as math;
import 'dart:ui' show Rect;

/// Where the fight-view HP bar sits, in pixels.
///
/// The bar used to hang a fixed fraction above the actor center, which put
/// it through the face on the tall hero sprites.
abstract final class DungeonBarLayout {
  /// Track thickness. Scales with the tile, never thinner than 4 px.
  static double barHeight(double tile) => math.max(4.0, tile * 0.08);

  /// Owned hero size in the fight, before the family's phone-size read.
  ///
  /// A warrior then reads about as large as an elite. Bosses stay larger.
  static const ownedBodyScale = 0.86;

  /// Post-read multiplier on [ownedBodyScale] for LPC / owned rig in fights.
  static const ownedFightReadMul = 0.94;

  /// Clears the tallest owned fight body, including the warrior read and a
  /// strike flash, so a drop name above this bar never crosses it.
  static const lootClearScale = ownedBodyScale * 1.10 * ownedFightReadMul * 1.32;

  /// Name chip for an epic or legendary picture. Its bottom sits a gap
  /// above the HP bar of a hero standing on the drop.
  static Rect lootNameChipRect({
    required double centerX,
    required double centerY,
    required double tile,
    required double width,
    required double height,
  }) {
    final barTop = top(centerY: centerY, tile: tile, scale: lootClearScale);
    // Extra lift so the chip clears the head, not only the bar track.
    final bottom = barTop - tile * 0.62;
    return Rect.fromLTWH(
      centerX - width / 2,
      bottom - height,
      width,
      height,
    );
  }

  /// Y of the bar's top edge. [centerY] is the sprite's draw center.
  ///
  /// The sprite is a square of side `tile * scale`, so the head is at most
  /// half that square above the center. The bar sits a small gap above that.
  static double top({
    required double centerY,
    required double tile,
    required double scale,
  }) {
    final spriteTop = centerY - tile * scale / 2;
    return spriteTop - tile * 0.1 - barHeight(tile);
  }
}

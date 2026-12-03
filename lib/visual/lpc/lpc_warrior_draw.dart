import '../character_visual_painter.dart';

/// Logical draw span for 128×128 LPC composites (matches rig skeleton extent).
abstract final class LpcWarriorDraw {
  static const artPixels = 128;

  /// Same footprint as [HeroRigPainter] skeleton frames (`pixelSpan(size) * 2`).
  static double drawSpan(double layoutSize) =>
      CharacterVisualPainter.pixelSpan(layoutSize) * 2;
}
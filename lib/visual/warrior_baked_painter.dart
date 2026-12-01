import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'warrior_baked_look.dart';

/// Draws one baked 96×168 warrior cell with nearest-neighbour filtering.
///
/// [span] is the same square the paper doll uses (the fight `tile * scale`
/// or the HUD/town doll size). Standing height and feet match the live
/// 128×128 warrior body, so the taller cell can overflow above the box
/// without shrinking the figure (no FittedBox).
abstract final class WarriorBakedPainter {
  static void paint(
    Canvas canvas,
    Offset center,
    double span, {
    required ui.Image image,
    bool flipX = false,
    double alpha = 1,
  }) {
    if (span <= 0 || alpha <= 0) return;
    final scale =
        (span * WarriorBakedLook.refStandingH / WarriorBakedLook.refCanvas) /
        WarriorBakedLook.standingH;
    final destW = WarriorBakedLook.cellW * scale;
    final destH = WarriorBakedLook.cellH * scale;
    final footY =
        center.dy +
        span * (WarriorBakedLook.refFeetY / WarriorBakedLook.refCanvas - 0.5);
    final dst = Rect.fromLTWH(
      center.dx - destW / 2,
      footY - WarriorBakedLook.baselineY * scale,
      destW,
      destH,
    );
    final src = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    final paint = Paint()
      ..filterQuality = FilterQuality.none
      ..isAntiAlias = false
      ..color = Color.fromRGBO(255, 255, 255, alpha.clamp(0.0, 1.0));
    if (flipX) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.scale(-1, 1);
      canvas.translate(-center.dx, -center.dy);
      canvas.drawImageRect(image, src, dst, paint);
      canvas.restore();
    } else {
      canvas.drawImageRect(image, src, dst, paint);
    }
  }
}

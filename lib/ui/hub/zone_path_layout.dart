import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/dungeon_def.dart';
import '../game_theme.dart';

/// Hand-tuned PATH board layout: marker centers and zone-name labels.
///
/// Labels use their own anchors so long English names never stack on the
/// painted continent tags (BLIGHT, GREENH, …).
class ZonePathLabelSlot {
  const ZonePathLabelSlot({
    required this.norm,
    this.align = TextAlign.center,
    this.widthFraction = 0.36,
    this.maxLines = 2,
  });

  /// Center anchor for the label box, normalized on the map image (0…1).
  final Offset norm;
  final TextAlign align;
  final double widthFraction;
  final int maxLines;

  ZonePathLabelSlot copyWith({Offset? norm}) => ZonePathLabelSlot(
    norm: norm ?? this.norm,
    align: align,
    widthFraction: widthFraction,
    maxLines: maxLines,
  );
}

abstract final class ZonePathLayout {
  /// `world_path_map.png` is 864×1152.
  static const double mapAspect = 864 / 1152;

  /// Marker centers (catalog order 0…14).
  static const List<Offset> markerNorm = [
    Offset(0.48, 0.86), // sandy — dune gate
    Offset(0.36, 0.78), // goblin
    Offset(0.56, 0.72), // king — crown fort
    Offset(0.48, 0.62), // underworld
    Offset(0.44, 0.72), // dead — ash gate (south)
    Offset(0.58, 0.84), // hell — lava isles
    Offset(0.24, 0.48), // crystal — crystal caves
    Offset(0.12, 0.64), // tide — western sea
    Offset(0.78, 0.76), // ember — caldera
    Offset(0.66, 0.50), // grove — veil woods belt
    Offset(0.82, 0.22), // storm — lightning peaks (east, high)
    Offset(0.40, 0.14), // rime — frost range
    Offset(0.52, 0.54), // fen — blight mire
    Offset(0.70, 0.30), // brass — pipe works
    Offset(0.78, 0.44), // veil — moth forest
  ];

  /// Seed offsets from each marker before overlap separation runs.
  static const List<Offset> _labelSeedOffset = [
    Offset(0.00, 0.08),
    Offset(-0.02, 0.06),
    Offset(0.04, 0.05),
    Offset(-0.02, 0.04),
    Offset(-0.30, 0.00), // City of Dead — west
    Offset(0.20, 0.08), // Hell — south-east
    Offset(-0.02, -0.08),
    Offset(-0.02, -0.08),
    Offset(0.14, 0.06),
    Offset(0.02, 0.08),
    Offset(0.10, -0.08), // Stormwake — north-east
    Offset(0.00, -0.06),
    Offset(0.00, -0.10),
    Offset(0.02, -0.06),
    Offset(0.04, 0.08),
  ];

  static const Offset _unusedNorm = Offset.zero;

  static const List<ZonePathLabelSlot> _labelSeeds = [
    ZonePathLabelSlot(norm: _unusedNorm, widthFraction: 0.28, maxLines: 1),
    ZonePathLabelSlot(norm: _unusedNorm, widthFraction: 0.26, maxLines: 1),
    ZonePathLabelSlot(norm: _unusedNorm, widthFraction: 0.26, maxLines: 1),
    ZonePathLabelSlot(norm: _unusedNorm, widthFraction: 0.26, maxLines: 1),
    ZonePathLabelSlot(
      norm: _unusedNorm,
      align: TextAlign.left,
      widthFraction: 0.28,
      maxLines: 2,
    ),
    ZonePathLabelSlot(
      norm: _unusedNorm,
      align: TextAlign.right,
      widthFraction: 0.26,
      maxLines: 1,
    ),
    ZonePathLabelSlot(norm: _unusedNorm, widthFraction: 0.26, maxLines: 1),
    ZonePathLabelSlot(
      norm: _unusedNorm,
      align: TextAlign.left,
      widthFraction: 0.26,
      maxLines: 2,
    ),
    ZonePathLabelSlot(
      norm: _unusedNorm,
      align: TextAlign.right,
      widthFraction: 0.28,
      maxLines: 1,
    ),
    ZonePathLabelSlot(
      norm: _unusedNorm,
      align: TextAlign.left,
      widthFraction: 0.28,
      maxLines: 1,
    ),
    ZonePathLabelSlot(
      norm: _unusedNorm,
      align: TextAlign.right,
      widthFraction: 0.34,
      maxLines: 2,
    ),
    ZonePathLabelSlot(norm: _unusedNorm, widthFraction: 0.30, maxLines: 2),
    ZonePathLabelSlot(norm: _unusedNorm, widthFraction: 0.28, maxLines: 1),
    ZonePathLabelSlot(
      norm: _unusedNorm,
      align: TextAlign.left,
      widthFraction: 0.30,
      maxLines: 2,
    ),
    ZonePathLabelSlot(
      norm: _unusedNorm,
      align: TextAlign.left,
      widthFraction: 0.28,
      maxLines: 2,
    ),
  ];

  static List<ZonePathLabelSlot> _seedLabelSlots() {
    assert(markerNorm.length == _labelSeedOffset.length);
    return [
      for (var i = 0; i < markerNorm.length; i++)
        ZonePathLabelSlot(
          norm: _clampNorm(markerNorm[i] + _labelSeedOffset[i]),
          align: _labelSeeds[i].align,
          widthFraction: _labelSeeds[i].widthFraction,
          maxLines: _labelSeeds[i].maxLines,
        ),
    ];
  }

  static Offset _clampNorm(Offset o) => Offset(
    o.dx.clamp(0.08, 0.92),
    o.dy.clamp(0.05, 0.97),
  );

  static List<ZonePathLabelSlot> _separateOverlaps(List<ZonePathLabelSlot> slots) {
    const mapSize = Size(360, 360 / mapAspect);
    final names = DungeonCatalog.all.map((d) => d.name).toList();
    var current = List<ZonePathLabelSlot>.from(slots);
    for (final scale in [1.45, 1.0]) {
      for (var pass = 0; pass < 120; pass++) {
        final rects = _measureRects(
          mapSize: mapSize,
          slots: current,
          names: names,
          textScaleFactor: scale,
        );
        var fixed = false;
        for (var i = 0; i < rects.length && !fixed; i++) {
          for (var j = i + 1; j < rects.length; j++) {
            if (!rects[i].inflate(1).overlaps(rects[j].inflate(1))) continue;
            final moveI = i <= j ? i : j;
            final other = moveI == i ? j : i;
            final nudge = moveI == 4 || moveI == 10
                ? const Offset(0, -0.008)
                : (moveI.isEven
                      ? const Offset(0, -0.006)
                      : const Offset(0, 0.006));
            current[moveI] = current[moveI].copyWith(
              norm: _clampNorm(current[moveI].norm + nudge),
            );
            // Push storm / dead horizontally when they collide with neighbors.
            if (moveI == 10) {
              current[10] = current[10].copyWith(
                norm: _clampNorm(current[10].norm + const Offset(0.01, 0)),
              );
            }
            if (other == 10 || moveI == 4) {
              current[4] = current[4].copyWith(
                norm: _clampNorm(current[4].norm + const Offset(-0.01, 0)),
              );
            }
            fixed = true;
            break;
          }
        }
        if (!fixed) break;
      }
    }
    return current;
  }

  static List<Rect> _measureRects({
    required Size mapSize,
    required List<ZonePathLabelSlot> slots,
    required List<String> names,
    required double textScaleFactor,
  }) {
    final out = <Rect>[];
    for (var i = 0; i < slots.length; i++) {
      out.add(
        measureLabelRect(
          mapSize: mapSize,
          name: names[i],
          slot: slots[i],
          unlocked: true,
          selected: false,
          textScaleFactor: textScaleFactor,
          pad: 2,
        ),
      );
    }
    return out;
  }

  /// Resolved at load: marker seeds, then nudged apart for 360dp × 1.45 text.
  static final List<ZonePathLabelSlot> labelSlots = _separateOverlaps(
    _seedLabelSlots(),
  );

  /// Layout math only — avoids GoogleFonts in unit tests.
  static TextStyle get measureStyle => const TextStyle(
    fontSize: 10,
    height: 1.15,
    fontWeight: FontWeight.w500,
  );

  static TextStyle labelStyle({required bool unlocked, required bool selected}) {
    final color = !unlocked
        ? GameTheme.parchmentDim.withValues(alpha: 0.82)
        : selected
        ? GameTheme.torchHot
        : GameTheme.parchment;
    return GameTheme.hint(color: color).copyWith(
      fontSize: 10,
      height: 1.15,
      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
      shadows: const [
        Shadow(color: GameTheme.stoneDeep, blurRadius: 3, offset: Offset(0, 1)),
        Shadow(color: GameTheme.ink, blurRadius: 1, offset: Offset(0, 0)),
      ],
    );
  }

  /// Layout rects for every zone name at [mapSize], for overlap checks.
  static List<Rect> measureLabelRects({
    required Size mapSize,
    required List<DungeonDef> dungeons,
    double textScaleFactor = 1,
    double pad = 2,
  }) {
    assert(dungeons.length == markerNorm.length);
    assert(dungeons.length == labelSlots.length);
    final out = <Rect>[];
    for (var i = 0; i < dungeons.length; i++) {
      out.add(
        measureLabelRect(
          mapSize: mapSize,
          name: dungeons[i].name,
          slot: labelSlots[i],
          unlocked: true,
          selected: false,
          textScaleFactor: textScaleFactor,
          pad: pad,
        ),
      );
    }
    return out;
  }

  static Rect measureLabelRect({
    required Size mapSize,
    required String name,
    required ZonePathLabelSlot slot,
    required bool unlocked,
    required bool selected,
    double textScaleFactor = 1,
    double pad = 0,
  }) {
    final style = measureStyle;
    final width = mapSize.width * slot.widthFraction;
    final painter = TextPainter(
      text: TextSpan(text: name, style: style),
      textAlign: slot.align,
      textDirection: TextDirection.ltr,
      textScaler: TextScaler.linear(textScaleFactor),
      maxLines: slot.maxLines,
    )..layout(maxWidth: width);
    final cx = slot.norm.dx * mapSize.width;
    final cy = slot.norm.dy * mapSize.height;
  final left = switch (slot.align) {
      TextAlign.left => cx - width / 2,
      TextAlign.right => cx - width / 2,
      _ => cx - width / 2,
    };
    final top = cy - painter.height / 2;
    return Rect.fromLTWH(left, top, width, painter.height).inflate(pad);
  }

  /// True when every pair of label rects is separated by at least [gap].
  static bool labelsSeparated(
    List<Rect> rects, {
    double gap = 1,
  }) {
    for (var i = 0; i < rects.length; i++) {
      for (var j = i + 1; j < rects.length; j++) {
        if (rects[i].inflate(gap).overlaps(rects[j].inflate(gap))) {
          return false;
        }
      }
    }
    return true;
  }

  static Offset markerAt(int index, Size mapSize, Rect imageRect) {
    final anchor = markerNorm[index];
    return Offset(
      imageRect.left + anchor.dx * imageRect.width,
      imageRect.top + anchor.dy * imageRect.height,
    );
  }

  static Rect labelWidgetRect({
    required Size mapSize,
    required ZonePathLabelSlot slot,
    required double textHeight,
  }) {
    final width = mapSize.width * slot.widthFraction;
    final cx = slot.norm.dx * mapSize.width;
    final cy = slot.norm.dy * mapSize.height;
    final left = cx - width / 2;
    final top = cy - textHeight / 2;
    return Rect.fromLTWH(
      left.clamp(0, math.max(0, mapSize.width - width)),
      top.clamp(0, math.max(0, mapSize.height - textHeight)),
      width,
      textHeight,
    );
  }
}

/// Subtle progress trail on the continent (catalog order).
class ZonePathTrailPainter extends CustomPainter {
  ZonePathTrailPainter({
    required this.imageRect,
    required this.throughIndex,
    required this.frontierIndex,
  });

  final Rect imageRect;
  final int throughIndex;
  final int frontierIndex;

  @override
  void paint(Canvas canvas, Size size) {
    if (throughIndex < 0) return;
    final end = math.min(throughIndex, ZonePathLayout.markerNorm.length - 1);
    final path = Path();
    for (var i = 0; i <= end; i++) {
      final a = ZonePathLayout.markerNorm[i];
      final p = Offset(
        imageRect.left + a.dx * imageRect.width,
        imageRect.top + a.dy * imageRect.height,
      );
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    final paint = Paint()
      ..color = GameTheme.torch.withValues(alpha: 0.38)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, paint);
    if (frontierIndex > throughIndex && frontierIndex < ZonePathLayout.markerNorm.length) {
      final a = ZonePathLayout.markerNorm[frontierIndex];
      final p = Offset(
        imageRect.left + a.dx * imageRect.width,
        imageRect.top + a.dy * imageRect.height,
      );
        final last = ZonePathLayout.markerNorm[end];
      final from = Offset(
        imageRect.left + last.dx * imageRect.width,
        imageRect.top + last.dy * imageRect.height,
      );
      final dash = Paint()
        ..color = GameTheme.torchHot.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      canvas.drawLine(from, p, dash);
    }
  }

  @override
  bool shouldRepaint(covariant ZonePathTrailPainter oldDelegate) {
    return oldDelegate.throughIndex != throughIndex ||
        oldDelegate.frontierIndex != frontierIndex ||
        oldDelegate.imageRect != imageRect;
  }
}
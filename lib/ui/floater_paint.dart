import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../core/film_capture_gate.dart';
import '../core/film_runtime.dart';
import '../models/vfx_quality.dart';
import '../spatial/combat_floater_layout.dart';
import '../spatial/spatial_combat.dart';
import 'floater_banner_stack.dart';
import 'floater_label_cache.dart';
import 'game_theme.dart';

/// One combat label from the last [paintFloaterLabels] while
/// [debugRecordCombatLabels] is set. The dungeon painter is the only
/// producer; widget tests read this instead of a second layout path.
@visibleForTesting
class PaintedCombatLabel {
  const PaintedCombatLabel({
    required this.text,
    required this.rect,
    required this.lineCount,
    required this.ellipsized,
    required this.viewWidth,
    required this.lane,
  });

  final String text;
  final Rect rect;
  final int lineCount;
  final bool ellipsized;
  final double viewWidth;
  final bool lane;
}

/// Set from tests. The dungeon painter (a different library) records into
/// these lists, so they are not [visibleForTesting].
bool debugRecordCombatLabels = false;

List<PaintedCombatLabel> debugPaintedCombatLabels = <PaintedCombatLabel>[];

/// Sprite bodies from the same frame, in view pixels.
List<Rect> debugPaintedActorRects = <Rect>[];

typedef GutterLaneLabel = ({
  String text,
  double size,
  int maxLines,
  double layoutMaxWidth,
  bool ellipsize,
});

/// Measurement caches for gutter labels. Widths depend only on the text,
/// the font size, and the loaded font, so they are kept across frames and
/// dropped when the engine reports a font change (Press Start 2P arriving
/// from Google Fonts after the first frame).
abstract final class FloaterMeasureCache {
  @visibleForTesting
  static const int widthCap = 256;
  @visibleForTesting
  static const int laneCap = 128;

  static final LinkedHashMap<(String, double), double> _widths =
      LinkedHashMap<(String, double), double>();
  static final LinkedHashMap<(String, double, double), GutterLaneLabel> _lanes =
      LinkedHashMap<(String, double, double), GutterLaneLabel>();
  static bool _listening = false;

  @visibleForTesting
  static int get widthLength => _widths.length;
  @visibleForTesting
  static int get laneLength => _lanes.length;

  @visibleForTesting
  static void clear() {
    _widths.clear();
    _lanes.clear();
  }

  static void _listen() {
    if (_listening) return;
    try {
      PaintingBinding.instance.systemFonts.addListener(clear);
      _listening = true;
    } catch (_) {
      // No binding yet (plain unit test). Try again on the next lookup.
    }
  }

  static double width(String text, double size) {
    _listen();
    final key = (text, size);
    final hit = _widths.remove(key);
    if (hit != null) {
      _widths[key] = hit;
      return hit;
    }
    final width = _measure(text, size);
    _widths[key] = width;
    if (_widths.length > widthCap) _widths.remove(_widths.keys.first);
    return width;
  }

  static GutterLaneLabel lane(
    String text,
    double preferred,
    double maxWidth,
    GutterLaneLabel Function() resolve,
  ) {
    _listen();
    final key = (text, preferred, maxWidth);
    final hit = _lanes.remove(key);
    if (hit != null) {
      _lanes[key] = hit;
      return hit;
    }
    final label = resolve();
    _lanes[key] = label;
    if (_lanes.length > laneCap) _lanes.remove(_lanes.keys.first);
    return label;
  }

  static double _measure(String text, double size) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: GameTheme.pixelCached(
          size: size,
          color: const Color(0xFFFFFFFF),
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }
}

double _pixelLineWidth(String text, double size) =>
    FloaterMeasureCache.width(text, size);

final RegExp _whitespace = RegExp(r'\s');

/// Press Start 2P is about one em per glyph. A priority-2 shout at the
/// reference tile is wider than the right lane (~64 px after the scrum and
/// the WATCH reserve on a 412 dp phone), so the painter was wrapping
/// ENRAGE into ENRA / GE and CRIT into CRI / T. Scale down to one line
/// inside [maxWidth]. Never ellipsize, and never go under [GameTheme.hudPixel].
@visibleForTesting
double gutterLabelFontSize({
  required String text,
  required double preferred,
  required double maxWidth,
}) {
  final floor = GameTheme.hudPixel;
  final size = preferred < floor ? floor : preferred;
  if (text.isEmpty || maxWidth <= 1) return size;
  final full = _pixelLineWidth(text, size);
  if (full <= maxWidth + 0.5) return size;
  final fitted = size * maxWidth / full * 0.96;
  if (fitted >= floor) return fitted;
  return floor;
}

bool _gutterLineFits(String text, double size, double maxWidth) {
  if (text.isEmpty || maxWidth <= 1) return true;
  return _pixelLineWidth(text, size) <= maxWidth + 0.5;
}

bool _gutterBlockFits(
  String text,
  double size,
  double maxWidth, {
  required int maxLines,
}) {
  if (text.isEmpty || maxWidth <= 1) return true;
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: GameTheme.pixelCached(size: size, color: const Color(0xFFFFFFFF)),
    ),
    textDirection: TextDirection.ltr,
    maxLines: maxLines,
  )..layout(maxWidth: maxWidth);
  final ok = !painter.didExceedMaxLines;
  painter.dispose();
  return ok;
}

/// One gutter shout: shrink to one line when possible; shorten authored barks
/// only when needed; two lines only between words, never inside a glyph.
///
/// Results are cached on (text, preferred, maxWidth); the inputs fully
/// determine the answer for a given loaded font.
@visibleForTesting
GutterLaneLabel resolveGutterLaneLabel({
  required String text,
  required double preferred,
  required double maxWidth,
}) => FloaterMeasureCache.lane(
  text,
  preferred,
  maxWidth,
  () => _resolveGutterLaneLabel(
    text: text,
    preferred: preferred,
    maxWidth: maxWidth,
  ),
);

GutterLaneLabel _resolveGutterLaneLabel({
  required String text,
  required double preferred,
  required double maxWidth,
}) {
  var display = text.trim();
  if (display.isEmpty) {
    return (
      text: display,
      size: preferred,
      maxLines: 1,
      layoutMaxWidth: maxWidth,
      ellipsize: true,
    );
  }
  final authoredShort = CombatFloaterLayout.compactGutterShout(display);
  if (authoredShort != display) {
    display = authoredShort;
  }
  var size = gutterLabelFontSize(
    text: display,
    preferred: preferred,
    maxWidth: maxWidth,
  );
  if (!_gutterLineFits(display, size, maxWidth)) {
    var tight = size;
    final floor = GameTheme.hudPixel;
    while (tight > floor && !_gutterLineFits(display, tight, maxWidth)) {
      tight *= 0.94;
    }
    if (tight < floor) tight = floor;
    if (_gutterLineFits(display, tight, maxWidth)) {
      size = tight;
    }
  }
  if (!_gutterLineFits(display, size, maxWidth) &&
      _whitespace.hasMatch(display) &&
      _gutterBlockFits(display, size, maxWidth, maxLines: 2)) {
    return (
      text: display,
      size: size,
      maxLines: 2,
      layoutMaxWidth: maxWidth,
      ellipsize: false,
    );
  }
  if (!_gutterLineFits(display, size, maxWidth)) {
    size = GameTheme.hudPixel;
  }
  final singleWord = !_whitespace.hasMatch(display);
  var layoutW = maxWidth;
  var ellipsize = true;
  if (singleWord) {
    ellipsize = false;
    final need = _pixelLineWidth(display, size);
    if (need > maxWidth) {
      layoutW = need;
    }
  }
  return (
    text: display,
    size: size,
    maxLines: 1,
    layoutMaxWidth: layoutW,
    ellipsize: ellipsize,
  );
}

/// Holds a floater on screen for its authored life when 2× eats the sim timer.
@visibleForTesting
class HeldFloater {
  HeldFloater({
    required this.born,
    required this.span,
    required this.text,
    required this.argb,
    required this.priority,
    required this.speech,
    required this.placement,
    required this.isCrit,
    required this.initialLife,
    required this.x,
    required this.y,
    required this.spawnOrder,
    this.styleScale = 1.0,
  });

  final int born;
  final int span;
  String text;
  int argb;
  final int priority;
  bool speech;
  CombatFloaterPlacement placement;
  bool isCrit;
  final double initialLife;
  final int spawnOrder;
  double x;
  double y;
  double styleScale;
}

/// Syncs world floaters into a short-lived paint hold.
@visibleForTesting
abstract final class FloaterHold {
  static final Map<int, HeldFloater> live = {};
  static var _spawnSeq = 0;

  static void reset() {
    live.clear();
    _spawnSeq = 0;
  }

  static void sync({
    required List<SpatialFloater> floaters,
    required int frame,
    required bool show,
  }) {
    if (!show) {
      live.clear();
      return;
    }
    final seen = <int>{};
    for (final floater in floaters) {
      if ((floater.placement.isGutter ||
              floater.placement == CombatFloaterPlacement.unitPill) &&
          floater.kind == SpatialFloaterKind.combat &&
          floater.gutterAmount != null &&
          !CombatFloaterLayout.visibleAtNumbersDensity(
            density: SpatialCombat.combatNumbersDensity,
            text: floater.text,
            argb: floater.argb,
            priority: floater.priority,
            healArgb: SpatialCombat.floaterHeal,
            mitigationPill:
                CombatFloaterLayout.isMitigationWord(floater.text) ||
                CombatFloaterLayout.isAbsorbWord(floater.text),
            isCrit: floater.isCrit,
            targetMaxHp: floater.gutterTargetMaxHp,
            combatAmount: floater.gutterAmount,
          )) {
        continue;
      }
      final id = identityHashCode(floater);
      seen.add(id);
      final held = live[id];
      if (held == null) {
        live[id] = HeldFloater(
          born: frame,
          span: _spanFor(floater.life, gutter: floater.placement.isGutter),
          text: floater.text,
          argb: floater.argb,
          priority: floater.priority,
          speech: floater.kind == SpatialFloaterKind.speech,
          placement: floater.placement,
          isCrit: floater.isCrit,
          initialLife: floater.initialLife,
          spawnOrder: _spawnSeq++,
          x: floater.x,
          y: floater.y,
          styleScale: floater.styleScale,
        );
      } else {
        held.x = floater.x;
        held.y = floater.y;
        held.text = floater.text;
        held.argb = floater.argb;
        held.styleScale = floater.styleScale;
        held.placement = floater.placement;
        held.isCrit = floater.isCrit;
        held.speech = floater.kind == SpatialFloaterKind.speech;
      }
    }
    live.removeWhere((id, held) {
      if (seen.contains(id)) return false;
      return frame - held.born >= held.span;
    });
  }

  static int _spanFor(double life, {required bool gutter}) {
    final hold = gutter
        ? math.max(life, CombatFloaterLayout.gutterLaneLifeSec)
        : life;
    var span = (hold * 60).round();
    if (gutter && span < 90) span = 90;
    return span < 8 ? 8 : span;
  }
}

/// World-Y used as the paint anchor, including speech offset and rare lift.
double floaterDisplayY({
  required double y,
  required bool speech,
  required int priority,
}) {
  final lift = priority >= 3 ? 1.35 : 0.0;
  return y - (speech ? 0.55 : 0) - lift;
}

/// Screen-space top-left of a floater label, matching [paintFloaterLabels].
Offset floaterLabelAnchor({
  required Offset center,
  required bool speech,
  required double tile,
  required double width,
  required double height,
  bool pill = false,
}) {
  if (pill) {
    return Offset(
      center.dx - width / 2,
      center.dy - height / 2 + tile * CombatFloaterLayout.unitPillFootTiles,
    );
  }
  return speech
      ? Offset(center.dx - width / 2, center.dy - height / 2)
      : Offset(
          center.dx + tile * FloaterBannerStack.labelNudgeXTiles - width / 2,
          center.dy - tile * FloaterBannerStack.labelAnchorUpTiles,
        );
}

/// Screen-space rectangle of a floater label, matching [paintFloaterLabels].
Rect floaterLabelRect({
  required Offset center,
  required bool speech,
  required double tile,
  required double width,
  required double height,
  bool pill = false,
}) {
  final anchor = floaterLabelAnchor(
    center: center,
    speech: speech,
    tile: tile,
    width: width,
    height: height,
    pill: pill,
  );
  return Rect.fromLTWH(anchor.dx, anchor.dy, width, height);
}

/// Clears paint-only floater hold and label cache. A new fight view must
/// not inherit the last fight's numbers.
void resetFloaterPaintState() {
  FloaterLabelCache.reset();
  FloaterHold.reset();
}

@visibleForTesting
void debugResetFloaterCaches() => resetFloaterPaintState();

@visibleForTesting
double gutterLaneYOffset({
  required int stackIndex,
  required double lineHeight,
  required double rise,
}) {
  return -(stackIndex + 1) * lineHeight - rise;
}

/// Stack offset from [laneBottomPx] using each row's measured height so wrapped
/// labels do not overlap the line below.
@visibleForTesting
double gutterLaneYOffsetForStack({
  required int stackIndex,
  required List<double> rowHeightsPx,
  required double rowGapPx,
  required double rise,
}) {
  var depth = rise;
  for (var i = 0; i <= stackIndex; i++) {
    depth += rowHeightsPx[i];
    if (i < stackIndex) depth += rowGapPx;
  }
  return -depth;
}

/// Pixels a gutter label rises at [age] (0 at spawn, 1 at end of hold).
@visibleForTesting
double gutterLaneRise({
  required double age,
  required int span,
  required double tile,
}) {
  if (span <= 0) return 0.0;
  final t = age.clamp(0.0, 1.0);
  return t * tile * CombatFloaterLayout.gutterLaneRiseTiles;
}

/// Horizontal inset so gutter glyphs stay fully inside the view.
@visibleForTesting
double gutterLaneEdgeInset(double tile) {
  final fromTile = tile * 0.40;
  return fromTile > CombatFloaterLayout.gutterLaneEdgeInsetPx
      ? fromTile
      : CombatFloaterLayout.gutterLaneEdgeInsetPx;
}

/// Max pixel width of a gutter label so it cannot enter the scrum.
@visibleForTesting
double gutterLaneMaxWidthPx({
  required double tile,
  required double viewWidthPx,
  required bool leftLane,
}) {
  final inset = gutterLaneEdgeInset(tile);
  final byFrac = viewWidthPx * CombatFloaterLayout.gutterLaneMaxWidthFraction;
  final byTile = tile * CombatFloaterLayout.gutterLaneMaxWidthTiles;
  final cap = byFrac < byTile ? byFrac : byTile;
  final scrumL = viewWidthPx * CombatFloaterLayout.scrumBandLeftFraction;
  final scrumR = viewWidthPx * CombatFloaterLayout.scrumBandRightFraction;
  final laneRoom = leftLane
      ? (scrumL - inset - 6).clamp(tile, viewWidthPx)
      : (viewWidthPx - inset - scrumR - 6).clamp(tile, viewWidthPx);
  return cap < laneRoom ? cap : laneRoom;
}

/// Top-left rectangle of a gutter label, clamped fully inside the view.
@visibleForTesting
Rect gutterLabelRect({
  required bool leftLane,
  required double viewWidthPx,
  required double laneBottomPx,
  required double laneTopPx,
  required double tile,
  required int stackIndex,
  required double rise,
  required double width,
  required double height,
  required List<double> rowHeightsPx,
}) {
  final inset = gutterLaneEdgeInset(tile);
  final yOff = gutterLaneYOffsetForStack(
    stackIndex: stackIndex,
    rowHeightsPx: rowHeightsPx,
    rowGapPx: CombatFloaterLayout.gutterLaneRowGapPx,
    rise: rise,
  );
  final maxTop = laneBottomPx - height;
  final cap = maxTop < laneTopPx ? laneTopPx : maxTop;
  final y = (laneBottomPx + yOff).clamp(laneTopPx, cap);
  var x = leftLane ? inset : viewWidthPx - inset - width;
  final maxX = viewWidthPx - inset - width;
  if (maxX < inset) {
    x = inset;
  } else {
    x = x.clamp(inset, maxX);
  }
  final scrumL = viewWidthPx * CombatFloaterLayout.scrumBandLeftFraction;
  var w = width;
  if (leftLane) {
    final maxRight = scrumL - 6;
    if (x + w > maxRight) {
      w = (maxRight - x).clamp(0.0, w);
    }
  } else {
    final rightEdge = viewWidthPx - inset;
    x = rightEdge - w;
    if (x < inset) x = inset;
  }
  return Rect.fromLTWH(x, y, w, height);
}

/// Screen-space rectangles for gutter labels, matching [paintFloaterLabels]
/// at a given [age] (0 at spawn, 1 at end of hold).
@visibleForTesting
List<({SpatialFloater floater, Rect rect})> layoutGutterLabelRects({
  required List<SpatialFloater> floaters,
  required double tile,
  required double viewWidthTiles,
  required double viewHeightPx,
  double cameraBottomInset = 0,
  double age = 0,
}) {
  final viewWidthPx = viewWidthTiles * tile;
  final bottomInset = CombatFloaterLayout.gutterLaneBottomInsetPx(
    tile: tile,
    cameraBottomInset: cameraBottomInset,
  );
  final laneBottomPx = viewHeightPx - bottomInset;
  final laneTopPx = tile * 1.1;

  Size measure(SpatialFloater floater, {required bool leftLane}) {
    final gutterMaxW = gutterLaneMaxWidthPx(
      tile: tile,
      viewWidthPx: viewWidthPx,
      leftLane: leftLane,
    );
    final lifeFrac = floater.initialLife <= 0
        ? 1.0
        : (floater.life / floater.initialLife);
    final raw =
        CombatFloaterLayout.gutterTextTile(
          tile: tile,
          viewWidthPx: viewWidthPx,
        ) *
        0.30 *
        SpatialCombat.floaterReadScale(floater.priority) *
        floater.styleScale;
    final preferred = CombatFloaterLayout.floaterFontPx(
      plainPx: raw,
      isCrit: floater.isCrit,
      lifeFrac: lifeFrac,
    );
    final resolved = resolveGutterLaneLabel(
      text: floater.text,
      preferred: preferred,
      maxWidth: gutterMaxW,
    );
    FloaterLabelCache.beginFrame();
    final pair = FloaterLabelCache.pair(
      text: resolved.text,
      size: resolved.size,
      color: const Color(0xFFFFFFFF),
      outline: const Color(0xFF000000),
      maxWidth: resolved.layoutMaxWidth,
      maxLines: resolved.maxLines,
      ellipsize: resolved.ellipsize,
    );
    final size = Size(pair.fill.width, pair.fill.height);
    FloaterLabelCache.endFrame();
    return size;
  }

  List<({SpatialFloater floater, Rect rect})> place(
    List<SpatialFloater> lane, {
    required bool left,
  }) {
    final sizes = <Size>[];
    for (final floater in lane) {
      sizes.add(measure(floater, leftLane: left));
    }
    final rowHeights = sizes.map((s) => s.height).toList();
    final out = <({SpatialFloater floater, Rect rect})>[];
    for (var i = 0; i < lane.length; i++) {
      final floater = lane[i];
      final size = sizes[i];
      final life = floater.initialLife > 0 ? floater.initialLife : floater.life;
      var span = (life * 60).round();
      if (span < 8) span = 8;
      final rise = gutterLaneRise(age: age, span: span, tile: tile);
      out.add((
        floater: floater,
        rect: gutterLabelRect(
          leftLane: left,
          viewWidthPx: viewWidthPx,
          laneBottomPx: laneBottomPx,
          laneTopPx: laneTopPx,
          tile: tile,
          stackIndex: i,
          rise: rise,
          width: size.width,
          height: size.height,
          rowHeightsPx: rowHeights,
        ),
      ));
    }
    return out;
  }

  final left = floaters.where((f) => f.placement.isLeftGutter).toList();
  final right = floaters.where((f) => f.placement.isRightGutter).toList();
  final cap = CombatFloaterLayout.maxGutterLaneFloaters;
  if (left.length > cap) {
    left.removeRange(0, left.length - cap);
  }
  if (right.length > cap) {
    right.removeRange(0, right.length - cap);
  }
  return [...place(left, left: true), ...place(right, left: false)];
}

/// Paints floater labels for one frame. Used by the dungeon painter and by
/// widget tests that drive a [PictureRecorder] or [CustomPaint] canvas.
void paintFloaterLabels({
  required Canvas canvas,
  required double tile,
  required double originX,
  required double originY,
  required List<SpatialFloater> floaters,
  required int visualFrame,
  required bool showBursts,
  required bool showPriorityFloaters,
  required bool Function(double x, double y, {double pad}) inView,
  double? minLabelTop,
  double? maxLabelBottom,
  List<FloaterReserve> avoid = const [],
  VfxQuality vfxQuality = VfxQuality.full,
  double viewWidthTiles = 12,
  double? viewHeightPx,
  double cameraBottomInset = 0,
}) {
  final rareLoot = floaters.any((f) => f.priority >= 3);
  final laneFloaters = floaters.any((f) => f.placement.isGutter);
  final showMitigationOnly =
      vfxQuality == VfxQuality.minimal && !showBursts && !showPriorityFloaters;
  final show =
      showBursts ||
      showPriorityFloaters ||
      rareLoot ||
      showMitigationOnly ||
      laneFloaters;
  FloaterHold.sync(floaters: floaters, frame: visualFrame, show: show);
  FloaterLabelCache.beginFrame();
  if (debugRecordCombatLabels) {
    debugPaintedCombatLabels = <PaintedCombatLabel>[];
  }
  if (!show) {
    FloaterLabelCache.endFrame();
    return;
  }
  try {
    Offset center(double tx, double ty) =>
        Offset(originX + tx * tile, originY + ty * tile);

    final maxW = tile * 3.2;
    bool isLaneHeld(HeldFloater f) =>
        f.placement.isGutter ||
        f.x == CombatFloaterLayout.laneLeftX ||
        f.x == CombatFloaterLayout.laneRightX;

    final visible = <HeldFloater>[];
    for (final floater in FloaterHold.live.values) {
      final mitigation =
          CombatFloaterLayout.isMitigationWord(floater.text) ||
          CombatFloaterLayout.isAbsorbWord(floater.text);
      final rare = floater.priority >= 3;
      final lane = isLaneHeld(floater);
      // Shorts clean frame: no side feeds, only what happens on the floor.
      if (lane && filmCaptureActive && FilmRuntime.hudHidden) continue;
      if (vfxQuality == VfxQuality.minimal && !mitigation && !rare) continue;
      if (!showBursts &&
          floater.placement == CombatFloaterPlacement.gutterEnemy &&
          floater.priority < 2) {
        continue;
      }
      if (lane || floater.placement == CombatFloaterPlacement.speech) {
        visible.add(floater);
        continue;
      }
      if (!inView(floater.x, floater.y, pad: 0.5)) continue;
      visible.add(floater);
    }

    final leftLane = <HeldFloater>[];
    final rightLane = <HeldFloater>[];
    for (final f in visible) {
      if (f.placement.isLeftGutter || f.x == CombatFloaterLayout.laneLeftX) {
        leftLane.add(f);
      } else if (f.placement.isRightGutter ||
          f.x == CombatFloaterLayout.laneRightX) {
        rightLane.add(f);
      }
    }
    leftLane.sort((a, b) => a.spawnOrder.compareTo(b.spawnOrder));
    rightLane.sort((a, b) => a.spawnOrder.compareTo(b.spawnOrder));
    final cap = CombatFloaterLayout.maxGutterLaneFloaters;
    if (leftLane.length > cap) {
      leftLane.removeRange(0, leftLane.length - cap);
    }
    if (rightLane.length > cap) {
      rightLane.removeRange(0, rightLane.length - cap);
    }

    final viewWidthPx = viewWidthTiles * tile;
    final bottomInset = CombatFloaterLayout.gutterLaneBottomInsetPx(
      tile: tile,
      cameraBottomInset: cameraBottomInset,
    );
    final laneBottomPx = viewHeightPx != null
        ? viewHeightPx - bottomInset
        : maxLabelBottom != null
        ? originY + maxLabelBottom * tile - tile * 0.15
        : originY + tile * 10;
    final laneTopPx = viewHeightPx != null
        ? tile * 1.1
        : minLabelTop != null
        ? originY + minLabelTop * tile + tile * 0.9
        : tile * 1.0;
    final pairs =
        <({TextPainter fill, TextPainter outline, HeldFloater floater})>[];

    for (final floater in visible) {
      final speech = floater.speech;
      final age = (visualFrame - floater.born) / floater.span;
      final alpha = (1 - age).clamp(0.0, 1.0);
      final lifeFrac = floater.span <= 0
          ? 1.0
          : (1.0 - ((visualFrame - floater.born) / floater.span)).clamp(
              0.0,
              1.0,
            );
      final isPill = floater.placement == CombatFloaterPlacement.unitPill;
      final isGutter = isLaneHeld(floater);
      final textTile = isGutter
          ? CombatFloaterLayout.gutterTextTile(
              tile: tile,
              viewWidthPx: viewWidthPx,
            )
          : tile;
      final pillMaxW = isPill
          ? CombatFloaterLayout.unitPillLabelMaxWidth(
              tile: textTile,
              text: floater.text,
            )
          : tile *
                (CombatFloaterLayout.isMitigationWord(floater.text)
                    ? 2.65
                    : (CombatFloaterLayout.isAbilityOrStatusName(floater.text)
                          ? 2.05
                          : 1.35));
      final size =
          textTile *
          (speech
              ? 0.28
              : (isPill ? CombatFloaterLayout.unitPillFontTiles : 0.30)) *
          (isPill ? 1.0 : SpatialCombat.floaterReadScale(floater.priority)) *
          floater.styleScale;
      final laneMaxW = isGutter
          ? gutterLaneMaxWidthPx(
              tile: tile,
              viewWidthPx: viewWidthPx,
              leftLane:
                  floater.placement.isLeftGutter ||
                  floater.x == CombatFloaterLayout.laneLeftX,
            )
          : (isPill ? pillMaxW : maxW);
      final preferred = CombatFloaterLayout.floaterFontPx(
        plainPx: size,
        isCrit: floater.isCrit,
        lifeFrac: lifeFrac,
      );
      late final String paintText;
      late final double paintSize;
      late final int? paintMaxLines;
      var paintMaxW = laneMaxW;
      var paintEllipsize = true;
      if (isGutter) {
        final laneLabel = resolveGutterLaneLabel(
          text: floater.text,
          preferred: preferred,
          maxWidth: laneMaxW,
        );
        paintText = laneLabel.text;
        paintSize = laneLabel.size;
        paintMaxLines = laneLabel.maxLines;
        paintMaxW = laneLabel.layoutMaxWidth;
        paintEllipsize = laneLabel.ellipsize;
      } else {
        paintText = floater.text;
        paintSize = gutterLabelFontSize(
          text: floater.text,
          preferred: preferred,
          maxWidth: laneMaxW,
        );
        paintMaxLines = null;
      }
      final snapped = (alpha * 10).round() / 10.0;
      final ink = isGutter
          ? CombatFloaterLayout.gutterLabelArgb(
              argb: floater.argb,
              text: paintText,
            )
          : floater.argb;
      final color = Color(ink).withValues(alpha: snapped);
      final outline = GameTheme.lootInkShadow.withValues(alpha: snapped * 0.9);
      final pair = FloaterLabelCache.pair(
        text: paintText,
        size: paintSize,
        color: color,
        outline: outline,
        maxWidth: paintMaxW,
        maxLines: paintMaxLines,
        ellipsize: paintEllipsize,
      );
      pairs.add((fill: pair.fill, outline: pair.outline, floater: floater));
    }

    List<double> laneRowHeights(List<HeldFloater> lane) {
      return [
        for (final f in lane)
          pairs.firstWhere((p) => identical(p.floater, f)).fill.height,
      ];
    }

    final leftRowHeights = laneRowHeights(leftLane);
    final rightRowHeights = laneRowHeights(rightLane);

    final stackSpecs = <FloaterBannerSpec>[];
    for (var i = 0; i < pairs.length; i++) {
      final floater = pairs[i].floater;
      if (floater.placement != CombatFloaterPlacement.payoffBanner) continue;
      if (!FloaterBannerStack.isStackable(
        speech: floater.speech,
        priority: floater.priority,
        text: floater.text,
      )) {
        continue;
      }
      stackSpecs.add(
        FloaterBannerSpec(
          id: i,
          x: floater.x,
          y: floaterDisplayY(
            y: floater.y,
            speech: floater.speech,
            priority: floater.priority,
          ),
          priority: floater.priority,
          born: floater.born,
          heightTiles: pairs[i].fill.height / tile,
        ),
      );
    }
    final stackDy = FloaterBannerStack.dyById(
      stackSpecs,
      minLabelTop: minLabelTop,
      maxLabelBottom: maxLabelBottom,
      avoid: avoid,
    );

    final bubbleFill = Paint()..style = PaintingStyle.fill;
    final bubbleStroke = Paint()..style = PaintingStyle.stroke;
    final pillFill = Paint()..style = PaintingStyle.fill;
    final pillStroke = Paint()..style = PaintingStyle.stroke;

    for (var i = 0; i < pairs.length; i++) {
      final floater = pairs[i].floater;
      final tp = pairs[i].fill;
      final tpOutline = pairs[i].outline;
      final speech = floater.speech;
      final age = (visualFrame - floater.born) / floater.span;
      final alpha = (1 - age).clamp(0.0, 1.0);
      final rise = gutterLaneRise(age: age, span: floater.span, tile: tile);
      late Offset anchor;
      final lanePaint = isLaneHeld(floater);
      if (lanePaint) {
        final left =
            floater.placement.isLeftGutter ||
            floater.x == CombatFloaterLayout.laneLeftX;
        final lane = left ? leftLane : rightLane;
        final idx = lane.indexOf(floater);
        final rect = gutterLabelRect(
          leftLane: left,
          viewWidthPx: viewWidthPx,
          laneBottomPx: laneBottomPx,
          laneTopPx: laneTopPx,
          tile: tile,
          stackIndex: idx,
          rise: rise,
          width: tp.width,
          height: tp.height,
          rowHeightsPx: left ? leftRowHeights : rightRowHeights,
        );
        anchor = left
            ? Offset(rect.left, rect.top)
            : Offset(rect.right - tp.width, rect.top);
      } else {
        final displayY =
            floaterDisplayY(
              y: floater.y,
              speech: speech,
              priority: floater.priority,
            ) +
            (stackDy[i] ?? 0);
        final c = center(floater.x, displayY);
        final pill = floater.placement == CombatFloaterPlacement.unitPill;
        if (pill) {
          final padX = tile * CombatFloaterLayout.unitPillPadXTiles;
          final padY = tile * CombatFloaterLayout.unitPillPadYTiles;
          final footDy = tile * CombatFloaterLayout.unitPillFootTiles;
          final bubble = RRect.fromRectAndRadius(
            Rect.fromLTWH(
              c.dx - tp.width / 2 - padX,
              c.dy - tp.height / 2 - padY + footDy,
              tp.width + padX * 2,
              tp.height + padY * 2,
            ),
            Radius.circular(tile * 0.1),
          );
          pillFill.color = GameTheme.stoneDeep.withValues(alpha: alpha * 0.82);
          canvas.drawRRect(bubble, pillFill);
          pillStroke
            ..color = Color(
              floater.argb,
            ).withValues(alpha: alpha * (floater.isCrit ? 1.0 : 0.65))
            ..strokeWidth = floater.isCrit ? 2 : 1;
          canvas.drawRRect(bubble, pillStroke);
        } else if (speech) {
          final padX = tile * 0.12;
          final padY = tile * 0.06;
          final bubble = RRect.fromRectAndRadius(
            Rect.fromLTWH(
              c.dx - tp.width / 2 - padX,
              c.dy - tp.height / 2 - padY,
              tp.width + padX * 2,
              tp.height + padY * 2,
            ),
            Radius.circular(tile * 0.12),
          );
          bubbleFill.color = const Color(0xCC1A1420).withValues(alpha: alpha);
          canvas.drawRRect(bubble, bubbleFill);
          bubbleStroke
            ..color = Color(floater.argb).withValues(alpha: alpha * 0.55)
            ..strokeWidth = tile * 0.03 < 1.0 ? 1.0 : tile * 0.03;
          canvas.drawRRect(bubble, bubbleStroke);
        }
        anchor = floaterLabelAnchor(
          center: c,
          speech: speech,
          tile: tile,
          width: tp.width,
          height: tp.height,
          pill: pill,
        );
      }
      for (final off in const [
        Offset(-1, 0),
        Offset(1, 0),
        Offset(0, -1),
        Offset(0, 1),
      ]) {
        tpOutline.paint(canvas, anchor + off);
      }
      tp.paint(canvas, anchor);
      if (debugRecordCombatLabels) {
        final lines = tp.computeLineMetrics();
        debugPaintedCombatLabels.add(
          PaintedCombatLabel(
            text: floater.text,
            rect: Rect.fromLTWH(anchor.dx, anchor.dy, tp.width, tp.height),
            lineCount: lines.isEmpty ? 1 : lines.length,
            ellipsized: tp.didExceedMaxLines || floater.text.contains('…'),
            viewWidth: viewWidthPx,
            lane: lanePaint,
          ),
        );
      }
    }
  } finally {
    FloaterLabelCache.endFrame();
  }
}

/// Mirrors unit-pill label layout in [paintGutterFloaters] for regression tests.
@visibleForTesting
TextPainter layoutUnitPillLabelPainter({
  required String text,
  required double tile,
  bool isCrit = false,
}) {
  FloaterLabelCache.beginFrame();
  final size = CombatFloaterLayout.unitPillFontPx(
    tilePx: tile,
    isCrit: isCrit,
  );
  final maxW = CombatFloaterLayout.unitPillLabelMaxWidth(
    tile: tile,
    text: text,
  );
  final painter = FloaterLabelCache.pair(
    text: text,
    size: size,
    color: const Color(0xFFFFFFFF),
    outline: GameTheme.lootInkShadow,
    maxWidth: maxW,
    maxLines: null,
  ).fill;
  FloaterLabelCache.endFrame();
  return painter;
}

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../assets/custom_assets.dart';
import '../../../models/vfx_quality.dart';

/// Folk sheet from `tool/town_life_art.py` (96×112 cells).
///
/// Each cell is a 48×56 drawing doubled. [yardHeightForPartyDoll] matches the
/// painted hero row height (A56 goldens measure ~56px when the party doll is 40).
abstract final class TownFolkSheet {
  static const cellW = 96;
  static const cellH = 112;
  static const displayW = 48.0;
  static const displayH = 56.0;

  /// Same yard scale as [_PartyRow] on this viewport.
  static double yardHeightForPartyDoll(double partyDoll) => partyDoll * 56 / 40;
  static const frames = 5;

  /// The smith's row has its own 6-frame walk (contact, down, passing per
  /// side) after the stand cell; the sheet is 7 cells wide.
  static const smithWalkFrames = 6;
  static const smithStep = Duration(milliseconds: 100);
  static const people = 3;
  static const loop = Duration(milliseconds: 4800);
  static const step = Duration(milliseconds: 140);
}

/// One posed townsfolk. [u] runs along the yard, 0 to 1.
class TownFolkFrame {
  const TownFolkFrame({
    required this.person,
    required this.u,
    required this.column,
    required this.flip,
    required this.bob,
    required this.lift,
  });

  final int person;
  final double u;
  final int column;
  final bool flip;
  final int bob;

  /// 0 stands on the near edge of the yard. 1 stands farther up the lane.
  final double lift;
}

/// Daylight town motion. Minimal VFX and the system reduce-motion flag hold
/// the idle pose. The loop is deterministic from [t] in 0..1.
bool townFolkMotionEnabled({
  required VfxQuality quality,
  required bool disableAnimations,
}) => quality != VfxQuality.minimal && !disableAnimations;

double _ping(double t) {
  final x = t - t.floorToDouble();
  if (x < 0.5) return x * 2;
  return (1 - x) * 2;
}

int _walkColumn(double t) {
  final wrapped = t - t.floorToDouble();
  final step = math.max(1, TownFolkSheet.step.inMilliseconds);
  return 1 + ((wrapped * TownFolkSheet.loop.inMilliseconds) ~/ step) % 4;
}

int _hop(int column) => column.isEven ? 2 : 0;

/// Smith walk span along the yard (fractions of the lane travel). His
/// planted foot moves 24 source px per step (3 frames of 100 ms), about
/// 18 logical px/s at A56, and 0.13 of the lane per half loop matches that,
/// so his feet do not skate.
const _smithFrom = 0.04;
const _smithSpan = 0.13;

int _smithColumn(double t) {
  final wrapped = t - t.floorToDouble();
  final step = math.max(1, TownFolkSheet.smithStep.inMilliseconds);
  return 1 +
      ((wrapped * TownFolkSheet.loop.inMilliseconds) ~/ step) %
          TownFolkSheet.smithWalkFrames;
}

List<TownFolkFrame> townFolkFrames(double t, {required bool moving}) {
  if (!moving) {
    return const [
      TownFolkFrame(
        person: 0,
        u: 0.12,
        column: 0,
        flip: false,
        bob: 0,
        lift: 0.82,
      ),
      TownFolkFrame(
        person: 1,
        u: 0.84,
        column: 0,
        flip: false,
        bob: 0,
        lift: 0.08,
      ),
      TownFolkFrame(
        person: 2,
        u: 0.48,
        column: 0,
        flip: false,
        bob: 0,
        lift: 0.42,
      ),
    ];
  }
  final loopMs = TownFolkSheet.loop.inMilliseconds;
  final follow = _walkColumn(t + 0.18);
  final idleBob = ((t * loopMs) ~/ 420) % 2 == 0 ? 0 : 2;
  return [
    // The smith paces the CRAFT end of the street at a walking pace that
    // matches his stride, so his feet do not skate. His 6-frame walk carries
    // its own 1 px dip in the art, so he gets no extra hop.
    TownFolkFrame(
      person: 0,
      u: _smithFrom + _smithSpan * _ping(t),
      column: _smithColumn(t),
      flip: (t - t.floorToDouble()) >= 0.5,
      bob: 0,
      lift: 0.82,
    ),
    TownFolkFrame(
      person: 1,
      u: _ping(t + 0.37),
      column: follow,
      flip: ((t + 0.37) - (t + 0.37).floorToDouble()) >= 0.5,
      bob: _hop(follow),
      lift: 0.08,
    ),
    TownFolkFrame(
      person: 2,
      u: 0.28,
      column: 0,
      flip: false,
      bob: idleBob,
      lift: 0.42,
    ),
  ];
}

/// Push overlapping walkers apart along the yard (T6).
List<TownFolkFrame> spaceTownFolk(
  List<TownFolkFrame> frames, {
  double minSep = 0.18,
}) {
  if (frames.length < 2) return frames;
  final ordered = [...frames]..sort((a, b) => a.u.compareTo(b.u));
  for (var i = 1; i < ordered.length; i++) {
    final prev = ordered[i - 1];
    final cur = ordered[i];
    if (cur.u - prev.u >= minSep) continue;
    final mid = (prev.u + cur.u) / 2;
    final left = (mid - minSep / 2).clamp(0.0, 1.0);
    final right = (mid + minSep / 2).clamp(0.0, 1.0);
    ordered[i - 1] = TownFolkFrame(
      person: prev.person,
      u: left,
      column: prev.column,
      flip: prev.flip,
      bob: prev.bob,
      lift: prev.lift,
    );
    ordered[i] = TownFolkFrame(
      person: cur.person,
      u: right,
      column: cur.column,
      flip: cur.flip,
      bob: cur.bob,
      lift: cur.lift,
    );
  }
  return ordered;
}

/// Walkers and one idler on the yard. The ticker stops when motion is off,
/// the route is offstage ([TickerMode]), or the app is backgrounded.
class TownFolkLayer extends StatefulWidget {
  const TownFolkLayer({
    super.key,
    required this.motion,
    required this.lane,
    required this.scale,
    required this.yardHeight,
  });

  final bool motion;
  final Rect lane;
  final int scale;

  /// Logical height in px, from [TownFolkSheet.yardHeightForPartyDoll].
  final double yardHeight;

  @override
  State<TownFolkLayer> createState() => _TownFolkLayerState();
}

class _TownFolkLayerState extends State<TownFolkLayer>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  AnimationController? _clock;
  ImageStream? _stream;
  ImageStreamListener? _listener;
  ui.Image? _sheet;
  bool _resumed = true;

  bool get _allowMotion =>
      widget.motion &&
      widget.scale > 0 &&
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
    _resolveImage();
    _syncTicker();
  }

  @override
  void didUpdateWidget(TownFolkLayer oldWidget) {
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

  void _resolveImage() {
    final stream = AssetImage(
      CustomAssets.townFolk,
    ).resolve(createLocalImageConfiguration(context));
    if (stream.key == _stream?.key) return;
    final listener = _listener ??= ImageStreamListener((info, _) {
      if (!mounted || identical(_sheet, info.image)) return;
      setState(() => _sheet = info.image);
    });
    _stream?.removeListener(listener);
    _stream = stream;
    stream.addListener(listener);
  }

  void _syncTicker() {
    if (!_allowMotion) {
      _clock?.stop();
      return;
    }
    _clock ??= AnimationController(vsync: this, duration: TownFolkSheet.loop);
    if (!_clock!.isAnimating) _clock!.repeat();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final listener = _listener;
    if (listener != null) _stream?.removeListener(listener);
    _clock?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        key: const ValueKey('town-folk'),
        child: CustomPaint(
          painter: _FolkPainter(
            sheet: _sheet,
            lane: widget.lane,
            scale: widget.scale,
            yardHeight: widget.yardHeight,
            clock: _clock,
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _FolkPainter extends CustomPainter {
  _FolkPainter({
    required this.sheet,
    required this.lane,
    required this.scale,
    required this.yardHeight,
    required this.clock,
  }) : super(repaint: clock);

  final ui.Image? sheet;
  final Rect lane;
  final int scale;
  final double yardHeight;
  final AnimationController? clock;

  @override
  void paint(Canvas canvas, Size size) {
    final image = sheet;
    if (image == null || scale <= 0 || lane.width < 8 || lane.height < 8) {
      return;
    }
    final moving = clock?.isAnimating ?? false;
    final t = clock?.value ?? 0;
    final frames = spaceTownFolk(townFolkFrames(t, moving: moving));
    // Nearest-neighbor to the party row height. Shrink only on a short yard.
    var spriteH = yardHeight;
    var spriteW = yardHeight * TownFolkSheet.cellW / TownFolkSheet.cellH;
    final maxH = lane.height - 1;
    if (spriteH > maxH) {
      final fit = maxH / spriteH;
      spriteH = maxH;
      spriteW *= fit;
    }
    final travel = lane.width - spriteW;
    if (travel < 4 || spriteH < 8 || spriteW < 6) return;
    final paint = Paint()..filterQuality = FilterQuality.none;
    final spare = math.max(0.0, lane.height - spriteH - 1);
    final ordered = [...frames]..sort((a, b) => b.lift.compareTo(a.lift));
    for (final frame in ordered) {
      final x = lane.left + frame.u * travel;
      final lift = frame.lift * math.max(0.0, spare - frame.bob);
      final y = math.max(lane.top, lane.bottom - spriteH - frame.bob - lift);
      final src = Rect.fromLTWH(
        frame.column * TownFolkSheet.cellW.toDouble(),
        frame.person * TownFolkSheet.cellH.toDouble(),
        TownFolkSheet.cellW.toDouble(),
        TownFolkSheet.cellH.toDouble(),
      );
      canvas.save();
      if (frame.flip) {
        canvas.translate(x + spriteW, y);
        canvas.scale(-1, 1);
        canvas.drawImageRect(
          image,
          src,
          Rect.fromLTWH(0, 0, spriteW, spriteH),
          paint,
        );
      } else {
        canvas.drawImageRect(
          image,
          src,
          Rect.fromLTWH(x, y, spriteW, spriteH),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_FolkPainter oldDelegate) =>
      oldDelegate.sheet != sheet ||
      oldDelegate.lane != lane ||
      oldDelegate.scale != scale ||
      oldDelegate.yardHeight != yardHeight ||
      oldDelegate.clock != clock;
}

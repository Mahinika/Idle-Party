import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

/// Targets the tutorial ring can point at. One id, many widgets: the last
/// one that laid out wins, so a test can pump a single shell.
enum TutorialAnchor {
  enter,
  fight,
  train,
  heroes,
  farm,
  godHand,
  shop,
  menu,
  zone,
  speed,
  hud,
  quests,
  craft,
  market,
  inn,
  vault,
  ascend,
  map,
  essence,
  sheetClose,
}

class TutorialSpots extends ChangeNotifier {
  TutorialSpots._();

  static final TutorialSpots instance = TutorialSpots._();

  final Map<TutorialAnchor, Rect> rects = {};
  bool _notifyScheduled = false;

  Rect? of(TutorialAnchor id) => rects[id];

  void set(TutorialAnchor id, Rect rect) {
    final old = rects[id];
    if (old == rect) return;
    rects[id] = rect;
    _scheduleNotify();
  }

  /// Drop a rect without notifying. Dispose runs while the tree is locked.
  void clear(TutorialAnchor id) {
    rects.remove(id);
  }

  void _scheduleNotify() {
    if (_notifyScheduled) return;
    _notifyScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _notifyScheduled = false;
      notifyListeners();
    });
  }
}

/// Reports its child's global rect. The overlay reads [TutorialSpots].
class TutorialSpot extends StatefulWidget {
  const TutorialSpot({super.key, required this.id, required this.child});

  final TutorialAnchor id;
  final Widget child;

  @override
  State<TutorialSpot> createState() => _TutorialSpotState();
}

class _TutorialSpotState extends State<TutorialSpot> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _report());
  }

  @override
  void dispose() {
    TutorialSpots.instance.clear(widget.id);
    super.dispose();
  }

  void _report() {
    if (!mounted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final old = TutorialSpots.instance.of(widget.id);
    if (old != null &&
        (old.topLeft - rect.topLeft).distance < 0.5 &&
        (old.width - rect.width).abs() < 0.5 &&
        (old.height - rect.height).abs() < 0.5) {
      return;
    }
    TutorialSpots.instance.set(widget.id, rect);
  }

  void _reportRect(Rect rect) {
    if (!mounted) return;
    final old = TutorialSpots.instance.of(widget.id);
    if (old != null &&
        (old.topLeft - rect.topLeft).distance < 0.5 &&
        (old.width - rect.width).abs() < 0.5 &&
        (old.height - rect.height).abs() < 0.5) {
      return;
    }
    TutorialSpots.instance.set(widget.id, rect);
  }

  @override
  Widget build(BuildContext context) {
    return _SpotBox(onLaidOut: _reportRect, child: widget.child);
  }
}

/// Reports the child's rect after each layout, including a move that does
/// not change its size (a toast shifting ENTER).
class _SpotBox extends SingleChildRenderObjectWidget {
  const _SpotBox({required this.onLaidOut, required super.child});

  final void Function(Rect rect) onLaidOut;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSpotBox(onLaidOut);

  @override
  void updateRenderObject(BuildContext context, _RenderSpotBox renderObject) {
    renderObject.onLaidOut = onLaidOut;
  }
}

class _RenderSpotBox extends RenderProxyBox {
  _RenderSpotBox(this.onLaidOut);

  void Function(Rect rect) onLaidOut;

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    if (!hasSize || !attached) return;
    onLaidOut(localToGlobal(Offset.zero) & size);
  }
}

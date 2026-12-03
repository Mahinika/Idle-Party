import 'package:flutter/material.dart';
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

  @override
  Widget build(BuildContext context) {
    return NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (_) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _report());
        return false;
      },
      child: SizeChangedLayoutNotifier(child: widget.child),
    );
  }
}

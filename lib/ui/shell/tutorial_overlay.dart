import 'package:flutter/material.dart';

import '../../core/film_capture_gate.dart';
import '../../core/game_director.dart';
import '../../core/menu_router.dart';
import '../../core/remote_tune.dart';
import '../../core/tutorial_machine.dart';
import '../../core/tutorial_progress.dart';
import '../game_button.dart';
import '../game_theme.dart';
import 'tutorial_spot.dart';

/// In-memory off switch for a debug build. Not a save field.
abstract final class TutorialGate {
  static final forceOff = ValueNotifier<bool>(false);
}

/// Where the card and the arrow sit. The arrow stops before the hole and
/// does not cross the top chrome (zone name and speed).
abstract final class TutorialLayout {
  static const cardHeight = 132.0;
  static const cardWidth = 248.0;
  static const chromeTop = 72.0;

  static TutorialFrame place({required Size screen, required Rect? hole}) {
    final width = cardWidth.clamp(0, screen.width - 16).toDouble();
    final left = ((screen.width - width) / 2).clamp(8.0, screen.width - width);
    var top = screen.height * 0.34;
    if (hole != null) {
      top = _cardTop(screen, hole);
    }
    final maxTop = (screen.height - cardHeight - 8).clamp(
      chromeTop,
      screen.height,
    );
    top = top.clamp(chromeTop, maxTop);
    var card = Rect.fromLTWH(left.toDouble(), top, width, cardHeight);
    if (hole != null && card.overlaps(hole)) {
      final above = hole.top - 12 - cardHeight;
      final below = hole.bottom + 8;
      if (above >= chromeTop) {
        top = above;
      } else if (below + cardHeight <= screen.height - 4) {
        top = below;
      }
      top = top.clamp(chromeTop, maxTop);
      card = Rect.fromLTWH(left.toDouble(), top, width, cardHeight);
    }
    if (hole == null) {
      return TutorialFrame(
        card: card,
        hole: null,
        arrowFrom: null,
        arrowTo: null,
      );
    }
    final from = _edgeToward(card, hole.center);
    final to = _stopBefore(from, hole, gap: 8);
    final clipped = _keepOutOfChrome(from, to);
    return TutorialFrame(
      card: card,
      hole: hole,
      arrowFrom: clipped.$1,
      arrowTo: clipped.$2,
    );
  }

  /// A tall arena keeps the card on the chrome under it. A low button
  /// (ENTER, HEROES) keeps the card above the button, in the scene.
  static double _cardTop(Size screen, Rect hole) {
    final tall = hole.height > screen.height * 0.35;
    if (tall) {
      final under = hole.bottom + 8;
      if (under + cardHeight <= screen.height - 4) return under;
      return screen.height - cardHeight - 8;
    }
    if (hole.center.dy > screen.height * 0.42) {
      final above = hole.top - 12 - cardHeight;
      return above >= chromeTop ? above : chromeTop;
    }
    final below = hole.bottom + 12;
    if (below + cardHeight < screen.height - 8) return below;
    return chromeTop;
  }

  static Offset _edgeToward(Rect card, Offset target) {
    final cx = card.center.dx;
    final cy = card.center.dy;
    final dx = target.dx - cx;
    final dy = target.dy - cy;
    if (dx == 0 && dy == 0) return card.center;
    final sx = dx == 0 ? double.infinity : (card.width / 2) / dx.abs();
    final sy = dy == 0 ? double.infinity : (card.height / 2) / dy.abs();
    final scale = sx < sy ? sx : sy;
    return Offset(cx + dx * scale, cy + dy * scale);
  }

  static Offset _stopBefore(Offset from, Rect hole, {required double gap}) {
    final to = hole.center;
    final dir = to - from;
    final len = dir.distance;
    if (len < 1) return from;
    final unit = dir / len;
    final hit = _rayRect(from, unit, hole);
    if (hit == null) return to;
    final stopped = hit - unit * gap;
    if ((stopped - from).distance < 4) return from;
    return stopped;
  }

  /// Drops an arrow that would cross the zone-name / speed band.
  static (Offset, Offset) _keepOutOfChrome(Offset from, Offset to) {
    if (from.dy >= chromeTop && to.dy >= chromeTop) return (from, to);
    if (from.dy >= chromeTop) {
      return (from, Offset(to.dx, chromeTop));
    }
    return (Offset(from.dx, chromeTop), Offset(to.dx, chromeTop));
  }

  static Offset? _rayRect(Offset from, Offset unit, Rect hole) {
    double? best;
    void consider(double t, Offset hit) {
      if (t < 0) return;
      if (!hole.inflate(0.5).contains(hit)) return;
      if (best == null || t < best!) best = t;
    }

    if (unit.dx != 0) {
      final t1 = (hole.left - from.dx) / unit.dx;
      consider(t1, Offset(hole.left, from.dy + unit.dy * t1));
      final t2 = (hole.right - from.dx) / unit.dx;
      consider(t2, Offset(hole.right, from.dy + unit.dy * t2));
    }
    if (unit.dy != 0) {
      final t1 = (hole.top - from.dy) / unit.dy;
      consider(t1, Offset(from.dx + unit.dx * t1, hole.top));
      final t2 = (hole.bottom - from.dy) / unit.dy;
      consider(t2, Offset(from.dx + unit.dx * t2, hole.bottom));
    }
    if (best == null) return null;
    return from + unit * best!;
  }
}

class TutorialFrame {
  const TutorialFrame({
    required this.card,
    required this.hole,
    required this.arrowFrom,
    required this.arrowTo,
  });

  final Rect card;
  final Rect? hole;
  final Offset? arrowFrom;
  final Offset? arrowTo;
}

TutorialAnchor? tutorialAnchorFor(String id) {
  return switch (id) {
    TutorialSteps.enterCave => TutorialAnchor.enter,
    TutorialSteps.watchFight ||
    TutorialSteps.reachBoss ||
    TutorialSteps.beatBoss => TutorialAnchor.fight,
    TutorialSteps.trainPower => TutorialAnchor.train,
    TutorialSteps.wearGear => TutorialAnchor.heroes,
    TutorialSteps.farmOrPush => TutorialAnchor.farm,
    TutorialSteps.godHand => TutorialAnchor.godHand,
    TutorialSteps.shopTip => TutorialAnchor.shop,
    TutorialSteps.craftTip => TutorialAnchor.menu,
    _ => null,
  };
}

/// Dims the whole home shell. The hole passes taps. SKIP is 48 dp.
class TutorialOverlay extends StatefulWidget {
  const TutorialOverlay({
    super.key,
    required this.director,
    required this.router,
  });

  final GameDirector director;
  final MenuRouter router;

  @override
  State<TutorialOverlay> createState() => _TutorialOverlayState();
}

class _TutorialOverlayState extends State<TutorialOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;
  String? _impressed;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    widget.router.addListener(_onRouter);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulse();
  }

  void _syncPulse() {
    if (_reduced(context)) {
      _pulse.stop();
      _pulse.value = 0;
      return;
    }
    if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
  }

  @override
  void dispose() {
    widget.router.removeListener(_onRouter);
    _pulse.dispose();
    super.dispose();
  }

  void _onRouter() {
    if (!mounted) return;
    final card = TutorialPresenter.card(widget.director.state);
    if (card == null) return;
    if (card.id == TutorialSteps.shopTip &&
        widget.router.route == MenuRoute.shop) {
      widget.director.dismissTutorialTip(TutorialSteps.shopTip);
    } else if (card.id == TutorialSteps.craftTip &&
        widget.router.route == MenuRoute.more) {
      widget.director.dismissTutorialTip(TutorialSteps.craftTip);
    }
  }

  bool _reduced(BuildContext context) {
    return widget.director.state.reducedVfx ||
        MediaQuery.disableAnimationsOf(context);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.director,
        widget.router,
        TutorialGate.forceOff,
        TutorialSpots.instance,
      ]),
      builder: (context, _) {
        if (TutorialGate.forceOff.value ||
            filmCaptureActive ||
            !RemoteTune.tutorialEnabled) {
          return const SizedBox.shrink();
        }
        // A sheet sits under this overlay. Leave it clear so KEY, HEROES,
        // and the rest can be tapped. The card returns when the sheet closes.
        final route = widget.router.route;
        final sheet =
            route != MenuRoute.none &&
            !(widget.director.state.inDungeon && route == MenuRoute.gold);
        if (sheet) return const SizedBox.shrink();
        final card = TutorialPresenter.card(widget.director.state);
        if (card == null) return const SizedBox.shrink();
        if (_impressed != card.id) {
          _impressed = card.id;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            widget.director.noteTutorialImpression(card.id);
          });
        }
        final reduced = _reduced(context);
        final size = MediaQuery.sizeOf(context);
        final anchor = tutorialAnchorFor(card.id);
        final hole = anchor == null ? null : TutorialSpots.instance.of(anchor);
        final frame = TutorialLayout.place(screen: size, hole: hole);
        return _layers(card, frame, reduced, clear: _undimmed(card.id, hole));
      },
    );
  }

  /// Watch / boss steps leave the whole arena bright. The ring stays on
  /// the spotlight. Everything outside [clear] is the scrim.
  Rect? _undimmed(String stepId, Rect? spotlight) {
    final arena =
        stepId == TutorialSteps.watchFight ||
        stepId == TutorialSteps.reachBoss ||
        stepId == TutorialSteps.beatBoss;
    if (!arena) return spotlight;
    final fight = TutorialSpots.instance.of(TutorialAnchor.fight);
    if (fight == null) return spotlight;
    if (spotlight == null) return fight;
    return spotlight.expandToInclude(fight);
  }

  Widget _layers(
    TutorialCard card,
    TutorialFrame frame,
    bool reduced, {
    Rect? clear,
  }) {
    final hole = clear ?? frame.hole;
    final ring = frame.hole;
    return Stack(
      children: [
        if (hole == null)
          const Positioned.fill(child: _Barrier())
        else ...[
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: hole.top.clamp(0, double.infinity),
            child: const _Barrier(),
          ),
          Positioned(
            left: 0,
            top: hole.top,
            width: hole.left.clamp(0, double.infinity),
            height: hole.height,
            child: const _Barrier(),
          ),
          Positioned(
            left: hole.right,
            right: 0,
            top: hole.top,
            height: hole.height,
            child: const _Barrier(),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: hole.bottom,
            bottom: 0,
            child: const _Barrier(),
          ),
          if (ring != null)
            Positioned.fromRect(
              rect: ring,
              child: IgnorePointer(
                child: _Ring(pulse: _pulse, reduced: reduced),
              ),
            ),
        ],
        if (frame.arrowFrom != null && frame.arrowTo != null)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _ArrowPainter(frame.arrowFrom!, frame.arrowTo!),
              ),
            ),
          ),
        Positioned.fromRect(
          rect: frame.card,
          child: _Card(card: card, director: widget.director),
        ),
      ],
    );
  }
}

class _Barrier extends StatelessWidget {
  const _Barrier();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      key: ValueKey('tutorial-scrim'),
      color: GameTheme.scrim,
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.pulse, required this.reduced});

  final Animation<double> pulse;
  final bool reduced;

  @override
  Widget build(BuildContext context) {
    if (reduced) {
      return const DecoratedBox(
        key: ValueKey('tutorial-ring-static'),
        decoration: BoxDecoration(
          border: Border.fromBorderSide(
            BorderSide(color: GameTheme.torch, width: 3),
          ),
        ),
      );
    }
    return AnimatedBuilder(
      animation: pulse,
      builder: (context, _) {
        final t = pulse.value;
        return DecoratedBox(
          key: const ValueKey('tutorial-ring-pulse'),
          decoration: BoxDecoration(
            border: Border.fromBorderSide(
              BorderSide(
                color: GameTheme.torch.withValues(alpha: 0.55 + 0.45 * t),
                width: 2 + t * 2,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ArrowPainter extends CustomPainter {
  _ArrowPainter(this.from, this.to);

  final Offset from;
  final Offset to;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = GameTheme.torch
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(from, to, paint);
    final dir = to - from;
    if (dir.distance < 8) return;
    final unit = dir / dir.distance;
    final left = Offset(-unit.dy, unit.dx);
    final tip = Path()
      ..moveTo(to.dx, to.dy)
      ..lineTo((to - unit * 10 + left * 6).dx, (to - unit * 10 + left * 6).dy)
      ..lineTo((to - unit * 10 - left * 6).dx, (to - unit * 10 - left * 6).dy)
      ..close();
    canvas.drawPath(tip, Paint()..color = GameTheme.torch);
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => old.from != from || old.to != to;
}

class _Card extends StatelessWidget {
  const _Card({required this.card, required this.director});

  final TutorialCard card;
  final GameDirector director;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: GameTheme.stoneDeep,
        border: Border.all(color: GameTheme.borderLit, width: 2),
        borderRadius: BorderRadius.circular(GameTheme.radiusSm),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              card.counter,
              style: GameTheme.hint(color: GameTheme.torchHot),
            ),
            const SizedBox(height: 4),
            Text(
              card.text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GameTheme.readable(color: GameTheme.parchment),
            ),
            const Spacer(),
            GameButton(
              key: const ValueKey('tutorial-skip'),
              label: 'SKIP',
              primary: true,
              onPressed: () {
                if (card.skipsTutorial) {
                  director.skipTutorial();
                } else {
                  director.dismissTutorialTip(card.id);
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

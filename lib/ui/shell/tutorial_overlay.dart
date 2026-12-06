import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../core/film_capture_gate.dart';
import '../../core/flutter_test_env_stub.dart'
    if (dart.library.io) '../../core/flutter_test_env_io.dart'
    as test_env;
import '../../core/game_director.dart';
import '../../core/game_state.dart';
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

  /// Two body lines plus the button row. Scale 1 stays [cardHeight].
  static double heightForScale(double textScale) {
    final scale = textScale < 1 ? 1.0 : textScale;
    const lineHeight = 1.2;
    final counter = GameTheme.typeHint * scale * lineHeight;
    final body = GameTheme.typeBody * scale * lineHeight * 2;
    final needed = 10 + counter + 4 + body + 8 + GameTheme.primaryTouch;
    return needed > cardHeight ? needed : cardHeight;
  }

  /// Grows with the real line count. A two-line card stays [heightForScale]
  /// so it still misses the party. Text is not shrunk.
  static double heightForText(String text, double textScale) {
    final scale = textScale < 1 ? 1.0 : textScale;
    final counter = _paintHeight('TIP', GameTheme.hint(), scale);
    final body = _paintHeight(text, GameTheme.readable(), scale);
    final twoLines = GameTheme.typeBody * scale * 1.2 * 2;
    if (body <= twoLines + 0.5) return heightForScale(textScale);
    // The laid-out face can still be taller than this painter. _growToFit
    // adds that overflow. Do not also reserve a spare line here: at 1.45
    // the spare line pushes the cave card onto the party.
    final needed = 10 + counter + 4 + body + 8 + GameTheme.primaryTouch;
    final floor = heightForScale(textScale);
    return needed > floor ? needed : floor;
  }

  static double _paintHeight(String text, TextStyle style, double textScale) {
    final painter = _painter(text, style, textScale)
      // Border 2+2 and card padding 12+12. A wider measure keeps one extra
      // word on the line and the real text overflows the card.
      ..layout(maxWidth: cardWidth - 28);
    return painter.height;
  }

  static TextPainter _painter(String text, TextStyle style, double textScale) {
    final scale = textScale < 1 ? 1.0 : textScale;
    return TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: TextScaler.linear(scale),
    );
  }

  static TutorialFrame place({
    required Size screen,
    required Rect? hole,
    List<Rect> keepClear = const [],
    double height = cardHeight,
    Rect? arena,
    double? minTop,
  }) {
    final floor = minTop ?? chromeTop;
    final width = cardWidth.clamp(0, screen.width - 16).toDouble();
    final left = ((screen.width - width) / 2).clamp(8.0, screen.width - width);
    var top = screen.height * 0.34;
    if (hole != null) {
      top = _cardTop(screen, hole, height, floor: floor);
    }
    final maxTop = (screen.height - height - 8).clamp(floor, screen.height);
    top = top.clamp(floor, maxTop);
    var card = Rect.fromLTWH(left.toDouble(), top, width, height);
    for (final block in [?hole, ...keepClear]) {
      if (!card.overlaps(block)) continue;
      final above = block.top - 12 - height;
      final below = block.bottom + 8;
      // The HUD is the top of the phone. Sit under it so PACE, gold, and
      // boss HP stay visible. A low button still keeps the card above it.
      if (_topChrome(screen, block) && below + height <= screen.height - 4) {
        top = below;
      } else if (above >= floor) {
        top = above;
      } else if (below + height <= screen.height - 4) {
        top = below;
      }
      top = top.clamp(floor, maxTop);
      card = Rect.fromLTWH(left.toDouble(), top, width, height);
    }
    // Fight buttons win over the cave picture. If the card still sits on
    // them, lift it even when that overlaps the arena. The HUD is the
    // exception: the card goes under it, never over it.
    for (final block in keepClear) {
      if (!card.overlaps(block)) continue;
      if (_topChrome(screen, block)) {
        top = block.bottom + 8;
      } else {
        top = block.top - 12 - height;
        if (top < floor) top = floor;
      }
      card = Rect.fromLTWH(left.toDouble(), top, width, height);
    }
    card = _offTheParty(
      screen: screen,
      card: card,
      hole: hole,
      arena: arena,
      keepClear: keepClear,
      left: left.toDouble(),
      width: width,
      height: height,
      floor: floor,
    );
    // Small spotlight holes (CLAIM, CRAFT, …) must stay uncovered. Arena-sized
    // holes are the fight picture — [_offTheParty] already parks on the ceiling.
    if (hole != null &&
        !_isArenaHole(screen, hole) &&
        card.overlaps(hole)) {
      var nudged = card;
      final above = hole.top - 12 - height;
      if (above >= floor) {
        nudged = Rect.fromLTWH(left.toDouble(), above, width, height);
      } else {
        final below = hole.bottom + 12;
        if (below + height <= screen.height - 8) {
          nudged = Rect.fromLTWH(left.toDouble(), below, width, height);
        }
      }
      card = _offTheParty(
        screen: screen,
        card: nudged,
        hole: hole,
        arena: arena,
        keepClear: keepClear,
        left: left.toDouble(),
        width: width,
        height: height,
        floor: floor,
      );
    }
    if (hole == null || _isArenaHole(screen, hole)) {
      return TutorialFrame(
        card: card,
        hole: hole,
        arrowFrom: null,
        arrowTo: null,
      );
    }
    final from = _edgeToward(card, hole.center);
    final to = _stopBefore(from, hole, gap: 8);
    final clipped = _keepOutOfChrome(from, to);
    if (arena != null && _arrowCrosses(clipped.$1, clipped.$2, arena)) {
      return TutorialFrame(
        card: card,
        hole: hole,
        arrowFrom: null,
        arrowTo: null,
      );
    }
    return TutorialFrame(
      card: card,
      hole: hole,
      arrowFrom: clipped.$1,
      arrowTo: clipped.$2,
    );
  }

  /// Where the party and the foes stand. The ceiling above this stays free
  /// for the card so a tall text scale does not cover the fight.
  static Rect? _partyBand(Size screen, Rect? hole, Rect? arena) {
    final picture =
        arena ?? (hole != null && _isArenaHole(screen, hole) ? hole : null);
    if (picture == null || picture.height < 80) return null;
    return Rect.fromLTWH(
      picture.left,
      picture.top + picture.height * 0.34,
      picture.width,
      picture.height * 0.46,
    );
  }

  /// Park a card that landed on the party onto the cave ceiling.
  /// Watch, boss, TRAIN, and the away card share the cave ceiling.
  static bool arenaCard(String id) =>
      id == TutorialSteps.watchFight ||
      id == TutorialSteps.reachBoss ||
      id == TutorialSteps.beatBoss ||
      id == TutorialSteps.trainAbout ||
      id == TutorialSteps.offlineAway ||
      TutorialSteps.bossLessons.contains(id);

  /// HUD and the speed chip live in the top band. FARM / PUSH do not.
  static bool _topChrome(Size screen, Rect block) =>
      block.top < screen.height * 0.2 && block.center.dy < screen.height * 0.42;

  static Rect _offTheParty({
    required Size screen,
    required Rect card,
    required Rect? hole,
    required Rect? arena,
    required List<Rect> keepClear,
    required double left,
    required double width,
    required double height,
    double floor = chromeTop,
  }) {
    final band = _partyBand(screen, hole, arena);
    if (band == null) {
      if (card.top >= floor) return card;
      return Rect.fromLTWH(left, floor, width, height);
    }
    final picture = arena ?? hole!;
    if (!card.overlaps(band) && card.top >= floor) return card;
    var top = picture.top + 8;
    if (top < floor) top = floor;
    var next = Rect.fromLTWH(left, top, width, height);
    for (final block in keepClear) {
      if (!next.overlaps(block)) continue;
      if (_topChrome(screen, block)) {
        final below = block.bottom + 8;
        if (below + height <= band.top) {
          top = below;
          next = Rect.fromLTWH(left, top, width, height);
        }
        continue;
      }
      final below = block.bottom + 8;
      if (below + height <= band.top && below >= floor) {
        top = below;
        next = Rect.fromLTWH(left, top, width, height);
      }
    }
    if (next.overlaps(band)) {
      // Below the party, above FARM / PUSH, still under the HUD.
      var limit = screen.height;
      for (final block in keepClear) {
        if (_topChrome(screen, block)) continue;
        if (block.top > band.bottom && block.top < limit) limit = block.top;
      }
      final under = band.bottom + 8;
      if (under >= floor && under + height <= limit - 4) {
        top = under;
        next = Rect.fromLTWH(left, top, width, height);
      } else if (floor + height <= band.top) {
        next = Rect.fromLTWH(left, floor, width, height);
      }
    }
    if (next.overlaps(band)) {
      // A third line at 1.45 is taller than the cave ceiling. Pin the card
      // under the HUD and stop it at the party band so names and FARM stay
      // clear. The body is an Expanded, so the extra line stays inside.
      final room = band.top - floor;
      if (room >= 96) {
        next = Rect.fromLTWH(left, floor, width, room);
      }
    }
    if (next.top < floor) {
      next = Rect.fromLTWH(left, floor, width, height);
    }
    return next;
  }

  /// The fight picture is the scene, not a point to aim at.
  static bool _isArenaHole(Size screen, Rect hole) {
    return hole.height > screen.height * 0.35;
  }

  /// True when the segment enters the arena, including an end inside it.
  static bool _arrowCrosses(Offset a, Offset b, Rect arena) {
    if (arena.contains(a) || arena.contains(b)) return true;
    final edges = <(Offset, Offset)>[
      (arena.topLeft, arena.topRight),
      (arena.topRight, arena.bottomRight),
      (arena.bottomRight, arena.bottomLeft),
      (arena.bottomLeft, arena.topLeft),
    ];
    for (final edge in edges) {
      if (_segmentsCross(a, b, edge.$1, edge.$2)) return true;
    }
    return false;
  }

  static bool _segmentsCross(Offset p, Offset q, Offset r, Offset s) {
    double cross(Offset u, Offset v) => u.dx * v.dy - u.dy * v.dx;
    final d1 = cross(q - p, r - p);
    final d2 = cross(q - p, s - p);
    final d3 = cross(s - r, p - r);
    final d4 = cross(s - r, q - r);
    return ((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) &&
        ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0));
  }

  /// A tall arena keeps the card on the chrome under it. A low button
  /// (ENTER, HEROES) keeps the card above the button, in the scene.
  static double _cardTop(
    Size screen,
    Rect hole,
    double height, {
    double floor = chromeTop,
  }) {
    final tall = hole.height > screen.height * 0.35;
    if (tall) {
      final under = hole.bottom + 8;
      if (under + height <= screen.height - 4) return under;
      return screen.height - height - 8;
    }
    if (hole.center.dy > screen.height * 0.42) {
      final above = hole.top - 12 - height;
      return above >= floor ? above : floor;
    }
    final below = hole.bottom + 12;
    if (below + height < screen.height - 8) return below;
    return floor;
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

TutorialAnchor? tutorialAnchorFor(String id, GameState state) {
  if (id == TutorialSteps.trainPower && !state.inDungeon) {
    return TutorialAnchor.market;
  }
  return switch (id) {
    TutorialSteps.enterCave => TutorialAnchor.enter,
    TutorialSteps.watchFight ||
    TutorialSteps.reachBoss ||
    TutorialSteps.beatBoss ||
    TutorialSteps.bossCard ||
    TutorialSteps.bossWipe => TutorialAnchor.fight,
    TutorialSteps.trainPower ||
    TutorialSteps.trainAbout => TutorialAnchor.train,
    TutorialSteps.wearGear ||
    TutorialSteps.heroesAbout => TutorialAnchor.heroes,
    TutorialSteps.townQuests => TutorialAnchor.quests,
    TutorialSteps.townCraft => TutorialAnchor.craft,
    TutorialSteps.townMarket => TutorialAnchor.market,
    TutorialSteps.townInn => TutorialAnchor.inn,
    TutorialSteps.townVault => TutorialAnchor.vault,
    TutorialSteps.ascendGainAll ||
    TutorialSteps.ascendReset ||
    TutorialSteps.ascendStay => TutorialAnchor.ascend,
    TutorialSteps.offlineAway => TutorialAnchor.enter,
    TutorialSteps.legendaryDrop => TutorialAnchor.heroes,
    TutorialSteps.farmStrength => TutorialAnchor.speed,
    TutorialSteps.mapAbout => TutorialAnchor.map,
    TutorialSteps.essenceAbout => TutorialAnchor.essence,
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
  final _bodyKey = GlobalKey();
  String? _grownId;
  double _grownBy = 0;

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
    if (_reduced(context) || test_env.inFlutterTestProcess()) {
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
    final card = TutorialPresenter.card(
      widget.director.state,
      router: widget.router,
    );
    if (card == null) return;
    final router = widget.router;
    // Opening SHOP or a menu spends the tip. The expanded action drawer
    // only hides it; it must still be there when the drawer closes.
    if (card.id == TutorialSteps.shopTip &&
        (router.route == MenuRoute.shop ||
            router.isOpen ||
            router.hubPowerupsSheetOpen)) {
      widget.director.dismissTutorialTip(TutorialSteps.shopTip);
    } else if (card.id == TutorialSteps.craftTip &&
        router.route == MenuRoute.more) {
      widget.director.dismissTutorialTip(TutorialSteps.craftTip);
    }
  }

  /// The on-screen face is wider than [TextPainter], so a lesson that the
  /// painter calls two lines can still wrap past the card. Read the laid-out
  /// paragraph and grow once, by the overflow only.
  void _growToFit(String id) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final render = _bodyKey.currentContext?.findRenderObject();
      if (render is! RenderParagraph) return;
      final width = render.constraints.maxWidth;
      if (!width.isFinite || width <= 0) return;
      final needed = render.getMaxIntrinsicHeight(width);
      final given = render.size.height;
      final bump = needed - given;
      // A line is ~17px. Ignore a sub-pixel mismatch so a card that already
      // fits does not shift. A wrapped lesson (the town card) is ~20px over.
      if (bump <= 4) return;
      final next = (_grownId == id ? _grownBy : 0) + bump;
      if (_grownId == id && (next - _grownBy).abs() < 1) return;
      setState(() {
        _grownId = id;
        _grownBy = next;
      });
    });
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
        final state = widget.director.state;
        bool hasAnchor(String id) {
          if (TutorialSteps.isLesson(id) ||
              TutorialSteps.bossLessons.contains(id)) {
            return true;
          }
          final anchor = tutorialAnchorFor(id, state);
          if (anchor == null) return true;
          return TutorialSpots.instance.of(anchor) != null;
        }

        // Hub SCROLLS is a sheet over the town card. Guided steps stay up
        // while the fight upgrade drawer (ENTER / ASCEND / SCROLLS) is open.
        if (widget.router.hubPowerupsSheetOpen) {
          return const SizedBox.shrink();
        }
        final modal = TutorialPresenter.card(
          state,
          router: widget.router,
          hasAnchor: hasAnchor,
        );
        final caveSheet = state.inDungeon && widget.router.isOpen;
        TutorialCard? ring;
        if (modal == null) {
          ring = TutorialPresenter.ringHint(
            state,
            router: widget.router,
            hasAnchor: hasAnchor,
          );
          if (ring?.id == TutorialSteps.godHand &&
              (widget.router.isOpen || widget.router.homeGoldSheetOpen)) {
            ring = null;
          }
        }
        final nudge = modal == null &&
                ring == null &&
                !widget.router.isOpen &&
                !widget.router.homeGoldSheetOpen
            ? TutorialPresenter.enterNudge(
                state,
                router: widget.router,
                hasAnchor: hasAnchor,
              )
            : null;
        // The town TRAIN/MARKET sheet paints its own line inside that route.
        // A menu sheet over the cave already fills the picture: a line here
        // is the full-screen layer, so it covers the doll and wins the hit
        // test. The line comes back when that sheet closes.
        final recovery =
            modal == null &&
                ring == null &&
                nudge == null &&
                !widget.router.homeGoldSheetOpen &&
                !caveSheet
            ? TutorialPresenter.recovery(
                state,
                router: widget.router,
                hasAnchor: hasAnchor,
              )
            : null;
        final card = modal ?? ring ?? nudge;
        final ringOnly = modal == null && card != null;
        final wipePause = widget.director.awaitingWipeChoice ||
            (state.inDungeon && state.isPartyDefeated);
        if (wipePause &&
            (card?.id == TutorialSteps.godHand ||
                ring?.id == TutorialSteps.godHand ||
                recovery?.stepId == TutorialSteps.godHand)) {
          return const SizedBox.shrink();
        }
        if (card == null && recovery == null) return const SizedBox.shrink();
        final shownId = card?.id ?? recovery!.stepId;
        if (_impressed != shownId) {
          _impressed = shownId;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            widget.director.noteTutorialImpression(shownId);
          });
        }
        final reduced = _reduced(context);
        final size = MediaQuery.sizeOf(context);
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        // Chain cards stay two lines tall. Lesson cards grow with the text.
        // The painter misses VT323's width, so a wrapped lesson also grows
        // by whatever the laid-out paragraph still needs.
        final grown = card != null && _grownId == card.id ? _grownBy : 0.0;
        final cardHeight = card == null
            ? 0.0
            : (TutorialSteps.isActiveLesson(card.id)
                      ? TutorialLayout.heightForText(card.text, textScale)
                      : TutorialLayout.heightForScale(textScale)) +
                  grown;
        if (card != null) _growToFit(card.id);
        final stepId = shownId;
        final named = recovery == null ? null : _anchorNamed(recovery.anchor);
        final anchor =
            named ??
            (nudge != null
                ? TutorialAnchor.enter
                : (card == null ? null : tutorialAnchorFor(stepId, state)));
        var hole = anchor == null ? null : TutorialSpots.instance.of(anchor);
        final hud = TutorialSpots.instance.of(TutorialAnchor.hud);
        final farmPicker = TutorialSpots.instance.of(TutorialAnchor.speed);
        final arena = TutorialSpots.instance.of(TutorialAnchor.fight);
        // Away uses the same ceiling as watch and the boss cards.
        if (card != null &&
            TutorialLayout.arenaCard(card.id) &&
            arena != null) {
          hole = arena;
        }
        final minTop = hud == null
            ? TutorialLayout.chromeTop
            : (hud.bottom + 8 > TutorialLayout.chromeTop
                  ? hud.bottom + 8
                  : TutorialLayout.chromeTop);
        // Chrome under the fight: party row, SCROLLS, TRAIN / CAMP /
        // MARKET, and the nav. A guessed 120 px strip left the card on
        // that row, so MARKET, ×10, and SCROLLS could not be tapped.
        final belowFight = widget.director.state.inDungeon
            ? (arena == null
                  ? Rect.fromLTWH(
                      0,
                      size.height - 120 * (textScale < 1 ? 1 : textScale),
                      size.width,
                      120 * (textScale < 1 ? 1 : textScale),
                    )
                  : Rect.fromLTWH(
                      0,
                      arena.bottom - 4,
                      size.width,
                      size.height - arena.bottom + 4,
                    ))
            : null;
        // FARM / PUSH sit on the bottom of the cave. The card stays above
        // that row so the buttons stay visible and tappable.
        final farm = TutorialSpots.instance.of(TutorialAnchor.farm);
        final actionRow = farm == null
            ? null
            : Rect.fromLTRB(0, farm.top - 4, size.width, farm.bottom + 4);
        final enter = state.inDungeon
            ? null
            : TutorialSpots.instance.of(TutorialAnchor.enter);
        final keep = <Rect>[?hud, ?farmPicker, ?belowFight, ?actionRow, ?enter];
        if (card != null && card.id == TutorialSteps.townReturn && enter != null) {
          keep.add(enter.inflate(6));
        }
        if (card != null && card.id == TutorialSteps.townCraft && hud != null) {
          keep.add(
            Rect.fromLTWH(0, hud.bottom + 4, size.width, 88 * textScale),
          );
        }
        // Off-screen target: only ENTER cave and the square lesson use ENTER.
        if (hole == null && card == null) {
          return _recoveryStack(
            text: recovery!.text,
            hole: null,
            reduced: reduced,
            top: minTop,
          );
        }
        if (hole == null) {
          final pointAtEnter =
              !state.inDungeon &&
              (stepId == TutorialSteps.enterCave ||
                  stepId == TutorialSteps.townReturn ||
                  nudge != null);
          final way = pointAtEnter
              ? TutorialSpots.instance.of(TutorialAnchor.enter)
              : null;
          final frame = TutorialLayout.place(
            screen: size,
            hole: way,
            keepClear: keep,
            height: cardHeight,
            arena: arena,
            minTop: minTop,
          );
          return _layers(
            card!,
            frame,
            reduced,
            dim: false,
            ringOnly: ringOnly || nudge != null,
            banner: (ringOnly || nudge != null) ? card.text : null,
          );
        }
        final frame = TutorialLayout.place(
          screen: size,
          hole: hole,
          keepClear: keep,
          height: cardHeight,
          arena: arena,
          minTop: minTop,
        );
        if (card == null) {
          return _recoveryStack(
            text: recovery!.text,
            hole: hole,
            reduced: reduced,
            top: minTop,
          );
        }
        return _layers(
          card,
          frame,
          reduced,
          holes: modal != null ? () => _liveHoles(stepId) : null,
          dim: modal != null,
          ringOnly: ringOnly || nudge != null,
          banner: (ringOnly || nudge != null) ? card.text : null,
        );
      },
    );
  }

  /// Holes read at hit-test time, so a toast that shifts ENTER does not
  /// leave the dimmer one frame behind the button.
  List<Rect> _liveHoles(String stepId) {
    final anchor = tutorialAnchorFor(stepId, widget.director.state);
    final hole = anchor == null ? null : TutorialSpots.instance.of(anchor);
    final clear = _undimmed(stepId, hole);
    final pass = TutorialSpots.instance.of(TutorialAnchor.speed);
    final hud = TutorialSpots.instance.of(TutorialAnchor.hud);
    final train = TutorialSpots.instance.of(TutorialAnchor.train);
    final farm = TutorialSpots.instance.of(TutorialAnchor.farm);
    final heroes = TutorialSpots.instance.of(TutorialAnchor.heroes);
    final keepTrain =
        stepId == TutorialSteps.trainPower ||
        stepId == TutorialSteps.trainAbout;
    final keepFarm =
        stepId == TutorialSteps.farmOrPush ||
        stepId == TutorialSteps.farmStrength;
    return <Rect>[
      ?clear,
      if (pass != null && (clear == null || !clear.contains(pass.center))) pass,
      if (hud != null && (clear == null || !clear.contains(hud.center))) hud,
      if (keepTrain && train != null) train,
      if (keepFarm && farm != null) farm,
      if (heroes != null && (clear == null || !clear.contains(heroes.center)))
        heroes,
    ];
  }

  /// Watch / boss steps leave the whole arena bright. The ring stays on
  /// the spotlight. Everything outside [clear] is the scrim.
  Rect? _undimmed(String stepId, Rect? spotlight) {
    final arena = TutorialLayout.arenaCard(stepId);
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
    List<Rect> Function()? holes,
    bool dim = true,
    bool ringOnly = false,
    String? banner,
  }) {
    final ring = frame.hole != null && (dim || ringOnly) ? frame.hole : null;
    return Stack(
      children: [
        if (dim && holes != null)
          Positioned.fill(
            child: IgnorePointer(
              child: _Scrim(
                key: const ValueKey('tutorial-scrim'),
                holes: holes,
              ),
            ),
          ),
        if (ring != null)
          Positioned.fromRect(
            rect: ring,
            child: IgnorePointer(
              child: _Ring(pulse: _pulse, reduced: reduced),
            ),
          ),
        if (frame.arrowFrom != null && frame.arrowTo != null)
          Positioned.fill(
            key: const ValueKey('tutorial-arrow'),
            child: IgnorePointer(
              child: CustomPaint(
                painter: _ArrowPainter(frame.arrowFrom!, frame.arrowTo!),
              ),
            ),
          ),
        if (!ringOnly)
          Positioned.fromRect(
            rect: frame.card,
            child: KeyedSubtree(
              key: const ValueKey('tutorial-next-action'),
              child: _Card(
                card: card,
                director: widget.director,
                router: widget.router,
                bodyKey: _bodyKey,
              ),
            ),
          ),
        if (banner != null)
          Positioned(
            left: 12,
            right: 12,
            top: frame.hole != null
                ? (frame.hole!.top - 52).clamp(
                    TutorialLayout.chromeTop,
                    frame.hole!.top - 8,
                  )
                : (widget.director.state.inDungeon
                      ? frame.card.top
                      : null),
            bottom: frame.hole != null
                ? null
                : (widget.director.state.inDungeon ? null : 148),
            child: TutorialNextLine(text: banner),
          ),
      ],
    );
  }

  Widget _recoveryStack({
    required String text,
    required Rect? hole,
    required bool reduced,
    required double top,
  }) {
    final lineTop = hole != null
        ? (hole.bottom + 8).clamp(top, top + 200)
        : top;
    return Stack(
      children: [
        if (hole != null)
          Positioned.fromRect(
            rect: hole,
            child: IgnorePointer(
              child: _Ring(pulse: _pulse, reduced: reduced),
            ),
          ),
        Positioned(
          top: lineTop,
          left: 12,
          right: 12,
          child: TutorialNextLine(text: text),
        ),
      ],
    );
  }
}

TutorialAnchor? _anchorNamed(String name) {
  for (final value in TutorialAnchor.values) {
    if (value.name == name) return value;
  }
  return null;
}

/// One short line. No scrim and no OK. The highlighted control is the action.
class TutorialNextLine extends StatelessWidget {
  const TutorialNextLine({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    // The line names the control. It must not take the tap, including when
    // large text makes the line tall enough to cross a building or a tab.
    return IgnorePointer(
      child: DecoratedBox(
        key: const ValueKey('tutorial-next-action'),
        decoration: BoxDecoration(
          color: GameTheme.panel,
          borderRadius: BorderRadius.circular(GameTheme.radiusSm),
          border: Border.all(color: GameTheme.torchHot, width: 2),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Text(text, style: GameTheme.readable()),
        ),
      ),
    );
  }
}

/// Banner inside the cave TRAIN/MARKET sheet. The home overlay sits under that route.
class TutorialRecoveryBanner extends StatelessWidget {
  const TutorialRecoveryBanner({
    super.key,
    required this.director,
    required this.router,
  });

  final GameDirector director;
  final MenuRouter router;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([director, router]),
      builder: (context, _) {
        if (!router.homeGoldSheetOpen) return const SizedBox.shrink();
        final line = TutorialPresenter.recovery(director.state, router: router);
        if (line == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
          child: TutorialNextLine(text: line.text),
        );
      },
    );
  }
}

/// Full-screen dimmer. Each hole stays bright and passes taps, including
/// when the spotlight and the town FARM picker are both open.
class _Scrim extends LeafRenderObjectWidget {
  const _Scrim({super.key, required this.holes});

  final List<Rect> Function() holes;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderScrim(holes);

  @override
  void updateRenderObject(BuildContext context, _RenderScrim renderObject) {
    renderObject.holes = holes;
  }
}

class _RenderScrim extends RenderBox {
  _RenderScrim(this.holes);

  List<Rect> Function() holes;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  bool _open(Offset position) {
    for (final hole in holes()) {
      if (hole.contains(position)) return true;
    }
    return false;
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position) || _open(position)) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final canvas = context.canvas;
    final bounds = offset & size;
    canvas.saveLayer(bounds, Paint());
    canvas.drawRect(
      bounds,
      Paint()..color = GameTheme.scrim.withValues(alpha: 0.55),
    );
    final clear = Paint()..blendMode = BlendMode.clear;
    for (final hole in holes()) {
      if (hole.isEmpty) continue;
      canvas.drawRect(hole.shift(offset), clear);
    }
    canvas.restore();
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
  const _Card({
    required this.card,
    required this.director,
    required this.router,
    required this.bodyKey,
  });

  final TutorialCard card;
  final GameDirector director;
  final MenuRouter router;
  final GlobalKey bodyKey;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          key: const ValueKey('tutorial-card-body'),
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
                Expanded(
                  child: Text(
                    card.text,
                    key: bodyKey,
                    style: GameTheme.readable(color: GameTheme.parchment),
                  ),
                ),
                const SizedBox(height: 48),
              ],
            ),
          ),
        ),
        Positioned(
          left: 12,
          right: 12,
          bottom: 8,
          child: GameButton(
            key: const ValueKey('tutorial-skip'),
            label: 'OK',
            primary: true,
            onPressed: () {
              if (TutorialSteps.isLesson(card.id)) {
                director.dismissTutorialTip(card.id, router: router);
              } else {
                director.acknowledgeTutorialCard(card.id, router: router);
              }
            },
          ),
        ),
      ],
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/game_audio.dart';
import 'chunky_face.dart';
import 'game_button.dart';
import 'game_icon.dart';
import 'game_theme.dart';
import 'web_click_bridge.dart';
import 'shell/tutorial_spot.dart';

/// RUN / TODAY / ACCOUNT scope for section headers and chips.
enum MenuScope { run, today, account }

/// Shared menu chrome — tokens + reusable widgets.
///
/// Visual guide: `docs/UI_THEME.md` (menu sheets ≈ GEAR; hub/HUD are separate families).
/// Colors live on [GameTheme]; this class is widgets + decorations.
abstract final class MenuChrome {
  static const Color scrim = GameTheme.scrim;
  static const Color card = GameTheme.card;
  static const Color cardRaised = GameTheme.cardRaised;
  static const Color sheet = GameTheme.sheet;

  static BorderRadius get panelRadius =>
      BorderRadius.circular(GameTheme.radiusMd);
  static BorderRadius get sheetRadius =>
      const BorderRadius.vertical(top: Radius.circular(GameTheme.radiusLg));

  /// Same top edge as full-height GEAR sheets. Hub used a status-bar
  /// [SafeArea] that left a black strip on immersive phones.
  /// Gesture / status inset. Honors [MediaQueryData.viewPadding] and a test
  /// harness that only sets [MediaQueryData.padding].
  static double systemBottomInset(BuildContext context) {
    final mq = MediaQuery.of(context);
    final pad = mq.padding.bottom;
    final view = mq.viewPadding.bottom;
    return pad > view ? pad : view;
  }

  /// Status bar and camera cutout. [MediaQueryData.padding] drops to 0 while
  /// the immersive bar is hidden; [MediaQueryData.viewPadding] keeps the
  /// cutout. Use the larger one.
  static double systemTopInset(BuildContext context) {
    final mq = MediaQuery.of(context);
    final pad = mq.padding.top;
    final view = mq.viewPadding.top;
    return pad > view ? pad : view;
  }

  /// [top] pushes text and buttons below the cutout. The caller paints the
  /// scene behind this widget, so the cave still reaches the screen edge.
  static Widget playSafeArea({
    required Widget child,
    bool bottom = false,
    bool top = false,
  }) {
    return Builder(
      builder: (context) {
        final topInset = top ? systemTopInset(context) : 0.0;
        return MediaQuery.removePadding(
          context: context,
          removeTop: true,
          child: Padding(
            padding: EdgeInsets.only(top: topInset),
            child: SafeArea(top: false, bottom: bottom, child: child),
          ),
        );
      },
    );
  }

  static BoxDecoration panel({
    BorderRadius? borderRadius,
    bool opaque = false,
  }) {
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: opaque
            ? [GameTheme.panel, GameTheme.stoneDeep]
            : [
                GameTheme.panel.withValues(alpha: 0.94),
                GameTheme.stoneDeep.withValues(alpha: 0.96),
              ],
      ),
      borderRadius: borderRadius ?? panelRadius,
      border: Border.all(
        color: GameTheme.borderLit.withValues(alpha: 0.45),
        width: 1.2,
      ),
      boxShadow: [
        BoxShadow(
          color: GameTheme.torch.withValues(alpha: 0.08),
          blurRadius: 24,
          spreadRadius: 0,
          offset: const Offset(0, 0),
        ),
        const BoxShadow(
          color: GameTheme.shadow,
          blurRadius: 28,
          offset: Offset(0, 14),
        ),
      ],
    );
  }

  static BoxDecoration cardBox({bool selected = false, bool inset = false}) {
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: selected
            ? [
                GameTheme.stoneRaised.withValues(alpha: 0.95),
                GameTheme.stone.withValues(alpha: 0.9),
              ]
            : inset
            ? [GameTheme.panelInset.withValues(alpha: 0.9), card]
            : [cardRaised, card],
      ),
      borderRadius: BorderRadius.circular(GameTheme.radiusSm),
      border: Border.all(
        color: selected
            ? GameTheme.torchHot.withValues(alpha: 0.9)
            : GameTheme.border.withValues(alpha: 0.85),
        width: selected ? 1.5 : 1,
      ),
      boxShadow: selected
          ? [
              BoxShadow(
                color: GameTheme.torch.withValues(alpha: 0.18),
                blurRadius: 10,
              ),
            ]
          : const [
              BoxShadow(
                color: GameTheme.shadowFaint,
                blurRadius: 8,
                offset: Offset(0, 3),
              ),
            ],
    );
  }

  /// Combat HUD chip well (party strip, target, DPS meter).
  static BoxDecoration hudWell({Color? borderColor}) {
    return BoxDecoration(
      color: GameTheme.hudWell,
      borderRadius: BorderRadius.circular(GameTheme.radiusHud),
      border: Border.all(color: borderColor ?? GameTheme.hudWellBorder),
    );
  }

  /// Hub banners / offline row — lighter than menu sheet [cardBox].
  static BoxDecoration hubPanel({bool selected = false}) {
    return BoxDecoration(
      color: GameTheme.panel.withValues(alpha: selected ? 0.62 : 0.52),
      borderRadius: BorderRadius.circular(GameTheme.radiusSm),
      border: Border.all(
        color: selected
            ? GameTheme.torch.withValues(alpha: 0.45)
            : GameTheme.border.withValues(alpha: 0.65),
        width: selected ? 1.4 : 1,
      ),
    );
  }

  /// Portrait well shared by the GEAR doll and the CAMP party.
  static BoxDecoration dollWellDecoration() {
    return BoxDecoration(
      gradient: const RadialGradient(
        center: Alignment(0, 0.55),
        radius: 0.85,
        colors: [
          GameTheme.dollGlow,
          GameTheme.dollBackdropTop,
          GameTheme.dollBackdropBottom,
        ],
        stops: [0.0, 0.45, 1.0],
      ),
      borderRadius: BorderRadius.circular(GameTheme.radiusMd),
      border: Border.all(
        color: GameTheme.borderLit.withValues(alpha: 0.55),
      ),
      boxShadow: [
        BoxShadow(
          color: GameTheme.torch.withValues(alpha: 0.12),
          blurRadius: 16,
        ),
      ],
    );
  }

  static Widget sheetHandle() {
    return Center(
      child: Container(
        width: 44,
        height: 4,
        margin: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(
          color: GameTheme.borderLit.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(99),
        ),
      ),
    );
  }

  /// Bottom-sheet title with the shared close X at the top right: one close
  /// rule for every sheet (audit F069).
  static const Key sheetCloseKey = ValueKey('sheet_close_x');

  static Widget sheetTitleRow(BuildContext context, String title) {
    return Row(
      children: [
        Expanded(child: Text(title, style: GameTheme.section())),
        sheetCloseX(context),
      ],
    );
  }

  /// The shared top-right close X on its own, for sheets with a custom
  /// title row (audit F069).
  static Widget sheetCloseX(BuildContext context) => GameIconButton(
    key: sheetCloseKey,
    label: 'Close',
    glyph: UiGlyph.close,
    size: 16,
    color: GameTheme.parchmentDim,
    onPressed: () => Navigator.maybePop(context),
  );

  /// Dense grey CLOSE for sheet headers (matches overlay scaffolds).
  static Widget sheetClosePill(BuildContext context) {
    return GameButton(
      label: 'CLOSE',
      style: GameButtonStyle.grey,
      expanded: false,
      dense: true,
      onPressed: () => Navigator.maybePop(context),
    );
  }

  /// Section label for dense menus (GEAR / PROGRESS / …).
  static Widget sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 6, bottom: 6, top: 2),
      child: Text(
        text.toUpperCase(),
        style: GameTheme.section(color: GameTheme.scopeAccount.withValues(alpha: 0.9)),
      ),
    );
  }

  /// RUN / TODAY / ACCOUNT scope for POWER and hub section headers.
  static Widget sectionLabelScoped(
    String title, {
    MenuScope? scope,
  }) {
    final tone = scope == null
        ? GameTheme.scopeAccount
        : switch (scope) {
            MenuScope.run => GameTheme.scopeRun,
            MenuScope.today => GameTheme.scopeToday,
            MenuScope.account => GameTheme.scopeAccount,
          };
    return Padding(
      padding: const EdgeInsets.only(left: 6, bottom: 6, top: 2),
      child: Text(
        title.toUpperCase(),
        style: GameTheme.section(color: tone.withValues(alpha: 0.9)),
      ),
    );
  }

  /// Compact +/- for sliders (settings filters, KEY level).
  static Widget stepperButton({
    required String label,
    required String sign,
    VoidCallback? onPressed,
    double size = GameTheme.minTouch,
    bool chunky = false,
  }) {
    final enabled = onPressed != null;
    final glyph = GameIcon.glyph(
      sign == '-' ? UiGlyph.remove : UiGlyph.add,
      size: GameTheme.iconList,
      color: enabled ? GameTheme.parchment : GameTheme.parchmentDim,
    );
    return WebClickScope(
      label: label,
      onPressed: onPressed,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: label,
        onTap: onPressed,
        excludeSemantics: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(GameTheme.radiusSm),
            child: Opacity(
              opacity: enabled ? 1 : 0.4,
              child: chunky
                  // Raised stone face, like the other chunky buttons.
                  ? SizedBox(
                      width: size,
                      height: size,
                      child: ChunkyFace(
                        tone: ChunkyTone.stone,
                        raised: enabled,
                        minHeight: size - 4,
                        padding: EdgeInsets.zero,
                        child: Center(child: glyph),
                      ),
                    )
                  : Container(
                      width: size,
                      height: size,
                      alignment: Alignment.center,
                      decoration: cardBox(inset: true),
                      child: glyph,
                    ),
            ),
          ),
        ),
      ),
    );
  }

  /// Dialog secondary action — ghost GameButton, not Material [TextButton].
  static Widget dialogCancel({
    required String label,
    required VoidCallback onPressed,
  }) {
    return GameButton(
      label: label,
      style: GameButtonStyle.ghost,
      expanded: false,
      onPressed: onPressed,
    );
  }

  /// Tab label that also registers with [WebClickBridge] (CanvasKit playtest).
  static Widget bridgedTab(String label, {required VoidCallback onSelect}) {
    return bridgedTabScoped(label, onSelect: onSelect);
  }

  /// Tab with a tiny RUN / ACCOUNT scope line (POWER pillar clarity).
  static Widget bridgedTabScoped(
    String label, {
    String? scope,
    required VoidCallback onSelect,
  }) {
    final semantics = scope == null ? label : '$label · $scope';
    return Tab(
      child: WebClickScope(
        label: semantics,
        onPressed: onSelect,
        child: Semantics(
          button: true,
          label: semantics,
          onTap: onSelect,
          excludeSemantics: true,
          child: scope == null
              ? Text(label, style: GameTheme.readable())
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label, style: GameTheme.readable()),
                    Text(
                      scope,
                      style: GameTheme.hint(),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  /// Selected tab: the plum "picked" face, same as every other toggle.
  static const BoxDecoration _tabSelectedBox = BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        GameTheme.toggleOnShine,
        GameTheme.toggleOnTop,
        GameTheme.toggleOnBottom,
      ],
      stops: [0, 0.08, 1],
    ),
    borderRadius: BorderRadius.all(Radius.circular(GameTheme.radiusSm - 2)),
  );

  /// GEAR-style inset tab rail (plum face on the selected tab).
  ///
  /// On phone width (or 5+ tabs), scrolls instead of crushing labels.
  static Widget tabRail({
    required TabController controller,
    required List<Widget> tabs,
    ValueChanged<int>? onTap,
    bool? scrollable,
    int? tutorialSpotIndex,
    TutorialAnchor? tutorialSpotAnchor,
  }) {
    List<Widget> railTabs(List<Widget> raw) {
      if (tutorialSpotIndex == null || tutorialSpotAnchor == null) {
        return raw;
      }
      return [
        for (var i = 0; i < raw.length; i++)
          _segmentWithTutorialSpot(
            index: i,
            tutorialSpotIndex: tutorialSpotIndex,
            tutorialSpotAnchor: tutorialSpotAnchor,
            child: raw[i],
          ),
      ];
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        // Always scroll on the shipping phone chrome so labels stay readable.
        final scroll = scrollable ?? true;
        // When a scrolling rail's labels do not fit one row (5 tabs at
        // 1.45), lay them out in full-width rows instead of a rail that
        // cuts the first or last tab ("UESTS"). Every label is whole and
        // nothing shrinks. Fixed rails (scrollable: false) keep the TabBar.
        final rows = scroll
            ? _tabRows(context, tabs, constraints.maxWidth)
            : null;
        final spotted = railTabs(tabs);
        if (rows != null) {
          return _tabGrid(controller, onTap, spotted, rows);
        }
        return Material(
          color: Colors.transparent,
          child: Container(
            decoration: BoxDecoration(
              color: GameTheme.panelInset.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(GameTheme.radiusSm),
              border: Border.all(
                color: GameTheme.border.withValues(alpha: 0.7),
              ),
            ),
            // Scrolling rails fade at both ends, so a tab cut by the edge
            // (5 tabs at 1.45) reads as "more this way", not as clipped.
            child: !scroll
                ? _tabBar(controller, onTap, scroll, spotted)
                : ShaderMask(
                    key: tabRailFadeKey,
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (rect) => const LinearGradient(
                      colors: [
                        Colors.transparent,
                        Colors.white,
                        Colors.white,
                        Colors.transparent,
                      ],
                      stops: [0, 0.03, 0.97, 1],
                    ).createShader(rect),
                    child: _tabBar(controller, onTap, scroll, spotted),
                  ),
          ),
        );
      },
    );
  }

  static const tabRailFadeKey = ValueKey('tab-rail-fade');

  /// The multi-row layout [tabRail] uses when one row cannot hold every
  /// label.
  static const tabGridKey = ValueKey('tab-rail-grid');

  /// Inner horizontal padding of a tab label (TabBar's scroll padding).
  static const double _tabPad = 10;

  /// Text of a rail tab: `Tab(text:)` or a [bridgedTab]'s label.
  static List<String>? _tabTexts(Widget tab) {
    if (tab is! Tab) return null;
    final text = tab.text;
    if (text != null) return [text];
    final child = tab.child;
    if (child is WebClickScope) {
      final inner = child.child;
      if (inner is Semantics) {
        final c = inner.child;
        if (c is Text && c.data != null) return [c.data!];
        if (c is Column) {
          return [
            for (final t in c.children)
              if (t is Text && t.data != null) t.data!,
          ];
        }
      }
    }
    return null;
  }

  /// Tab indices per row when the labels overflow one row of [maxWidth];
  /// null when they fit (or cannot be measured) and the TabBar is kept.
  static List<List<(int, double)>>? _tabRows(
    BuildContext context,
    List<Widget> tabs,
    double maxWidth,
  ) {
    if (!maxWidth.isFinite || tabs.length < 2) return null;
    final scaler = MediaQuery.textScalerOf(context);
    final widths = <double>[];
    for (final t in tabs) {
      final texts = _tabTexts(t);
      if (texts == null || texts.isEmpty) return null;
      var w = 0.0;
      for (final (i, text) in texts.indexed) {
        final painter = TextPainter(
          text: TextSpan(
            text: text,
            style: i == 0 ? GameTheme.readable() : GameTheme.hint(),
          ),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
          maxLines: 1,
        )..layout();
        w = math.max(w, painter.width);
        painter.dispose();
      }
      widths.add(w + 2 * _tabPad);
    }
    // Two px of rail border.
    final room = maxWidth - 2;
    if (widths.fold<double>(0, (a, b) => a + b) <= room) return null;
    final rows = <List<(int, double)>>[];
    var row = <(int, double)>[];
    var used = 0.0;
    for (var i = 0; i < widths.length; i++) {
      if (row.isNotEmpty && used + widths[i] > room) {
        rows.add(row);
        row = <(int, double)>[];
        used = 0;
      }
      row.add((i, widths[i]));
      used += widths[i];
    }
    rows.add(row);
    // Same number of rows, but balanced (5 tabs: 3 + 2, not 4 + 1) when
    // the even split still fits.
    final per = (tabs.length / rows.length).ceil();
    final even = <List<(int, double)>>[
      for (var start = 0; start < tabs.length; start += per)
        [
          for (var i = start; i < math.min(start + per, tabs.length); i++)
            (i, widths[i]),
        ],
    ];
    final evenFits = even.length == rows.length &&
        even.every((r) => r.fold<double>(0, (a, e) => a + e.$2) <= room);
    return evenFits ? even : rows;
  }

  static Widget _tabGrid(
    TabController controller,
    ValueChanged<int>? onTap,
    List<Widget> tabs,
    List<List<(int, double)>> rows,
  ) {
    return AnimatedBuilder(
      key: tabGridKey,
      animation: controller,
      builder: (context, _) {
        Widget cell(int i) {
          final selected = controller.index == i;
          void select() {
            controller.animateTo(i);
            onTap?.call(i);
          }

          return Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: select,
              borderRadius: BorderRadius.circular(GameTheme.radiusSm - 2),
              child: Ink(
                decoration: selected ? _tabSelectedBox : null,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: GameTheme.primaryTouch,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: _tabPad),
                    child: Center(
                      child: DefaultTextStyle.merge(
                        style: GameTheme.readable(
                          color: selected
                              ? GameTheme.toggleOnText
                              : GameTheme.parchmentDim,
                        ),
                        softWrap: false,
                        child: Semantics(
                          selected: selected,
                          child: tabs[i],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        return Material(
          color: Colors.transparent,
          child: Container(
            decoration: BoxDecoration(
              color: GameTheme.panelInset.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(GameTheme.radiusSm),
              border: Border.all(
                color: GameTheme.border.withValues(alpha: 0.7),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final row in rows)
                  Row(
                    children: [
                      // Share the row by label width, so the longest
                      // label gets the most room.
                      for (final (i, w) in row)
                        Expanded(flex: w.round(), child: cell(i)),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  static Widget _tabBar(
    TabController controller,
    ValueChanged<int>? onTap,
    bool scroll,
    List<Widget> tabs,
  ) {
    return TabBar(
              controller: controller,
              onTap: onTap,
              isScrollable: scroll,
              tabAlignment: scroll ? TabAlignment.start : TabAlignment.fill,
              labelPadding: EdgeInsets.symmetric(
                horizontal: scroll ? 10 : 2,
              ),
              labelStyle: GameTheme.readable(),
              unselectedLabelStyle: GameTheme.readable(),
              indicatorSize: TabBarIndicatorSize.tab,
              indicator: _tabSelectedBox,
              labelColor: GameTheme.toggleOnText,
              unselectedLabelColor: GameTheme.parchmentDim,
              dividerColor: Colors.transparent,
              tabs: tabs,
            );
  }

  /// Compact exclusive choices in one row (spend ×1 / 5% / …).
  ///
  /// Prefer this over a Wrap of [chip]s — InkWell chips expand to the Wrap's
  /// max width and stack full-width on phone.
  /// "Can buy" dot on segment [i] of [segmented].
  static Key segmentDotKey(int i) => ValueKey('segment-dot-$i');

  /// Padlock in place of segment [i]'s icon when [segmented] is locked.
  static Key segmentLockKey(int i) => ValueKey('segment-lock-$i');

  /// Segment pick plus the soft tab click (1.16 J1). The pick runs first so
  /// its own cue wins the shared UI gap in [GameAudio.play].
  static void _segmentTap(ValueChanged<int> onSelect, int i) {
    onSelect(i);
    GameAudio.uiTab();
  }

  static Widget segmented({
    required List<String> labels,
    required int selectedIndex,
    required ValueChanged<int> onSelect,
    bool dense = false,
    List<String>? icons,
    double? maxHeight,
    List<bool>? dots,
    bool locked = false,
    int? tutorialSpotIndex,
    TutorialAnchor? tutorialSpotAnchor,
  }) {
    assert(labels.isNotEmpty);
    assert(dots == null || dots.length == labels.length);
    if (icons != null) {
      assert(icons.length == labels.length);
    }
    return Builder(
      builder: (context) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final touchFloor = dense && icons != null
            ? GameTheme.primaryTouch
            : GameTheme.minTouch;
        final wanted = touchFloor * (scale < 1 ? 1.0 : scale);
        final cap = maxHeight;
        // The chunky rim sits outside the 44 dp tap rows.
        final full = wanted + 2 * GameTheme.chunkyRim;
        final height = cap == null || cap >= full
            ? full
            : (cap < 36 ? 36.0 : cap);
        return Container(
      height: height,
      // Chunky well: dark rim and a hard shadow. The picked segment is
      // the rose toggle face (one meaning per color, see [ChunkyTone]).
      decoration: BoxDecoration(
        color: GameTheme.panelInset.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(GameTheme.radiusSm),
        border: Border.all(
          color: GameTheme.buyGreyEdge,
          width: GameTheme.chunkyRim,
        ),
        boxShadow: const [
          BoxShadow(
            color: GameTheme.chunkyShadow,
            offset: Offset(0, GameTheme.chunkyDepth),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        // Stretch so each segment's tap area and rose face fill the
        // whole 44+ dp well, not just the icon + label band.
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0)
              Container(
                width: 1,
                color: GameTheme.border.withValues(alpha: 0.45),
              ),
            Expanded(
              child: _segmentWithTutorialSpot(
                index: i,
                tutorialSpotIndex: tutorialSpotIndex,
                tutorialSpotAnchor: tutorialSpotAnchor,
                child: WebClickScope(
                  label: labels[i],
                  onPressed: () => _segmentTap(onSelect, i),
                  child: Semantics(
                    button: true,
                    selected: i == selectedIndex,
                    label: locked
                        ? '${labels[i]}, locked'
                        : dots?[i] == true
                        ? '${labels[i]}, can buy'
                        : labels[i],
                    onTap: () => _segmentTap(onSelect, i),
                    excludeSemantics: true,
                    child: Material(
                      color: Colors.transparent,
                      child: Ink(
                    decoration: i == selectedIndex
                        ? const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                GameTheme.toggleOnShine,
                                GameTheme.toggleOnTop,
                                GameTheme.toggleOnBottom,
                              ],
                              stops: [0, 0.08, 1],
                            ),
                          )
                        : null,
                    child: InkWell(
                      onTap: () => _segmentTap(onSelect, i),
                      child: icons == null
                          ? Center(
                              child: Text(
                                labels[i],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GameTheme.readable(color: i == selectedIndex
                                      ? GameTheme.toggleOnText
                                      : GameTheme.parchmentDim),
                              ),
                            )
                          : Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: Row(
                                children: [
                                  if (locked)
                                    GameIcon.glyph(
                                      UiGlyph.lock,
                                      key: segmentLockKey(i),
                                      size: dense ? 14 : 16,
                                      color: GameTheme.parchmentDim,
                                    )
                                  else
                                    GameIcon.asset(
                                      icons[i],
                                      size: dense ? 16 : GameTheme.iconList,
                                    ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      labels[i],
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GameTheme.readable(color: i == selectedIndex
                                            ? GameTheme.toggleOnText
                                            : GameTheme.parchmentDim),
                                    ),
                                  ),
                                  // Gold dot: something here is affordable.
                                  if (dots?[i] == true) ...[
                                    const SizedBox(width: 4),
                                    Container(
                                      key: segmentDotKey(i),
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: GameTheme.torchHot,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: GameTheme.chunkyShadow,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                    ),
                    ),
                  ),
                ),
              ),
            ),
            ),
          ],
        ],
      ),
    );
      },
    );
  }

  static Widget _segmentWithTutorialSpot({
    required int index,
    required int? tutorialSpotIndex,
    required TutorialAnchor? tutorialSpotAnchor,
    required Widget child,
  }) {
    if (tutorialSpotIndex == index && tutorialSpotAnchor != null) {
      return TutorialSpot(id: tutorialSpotAnchor, child: child);
    }
    return child;
  }

  /// List / mission / shop row — same well as GEAR inset cards.
  static BoxDecoration listCard({
    bool selected = false,
    bool inset = false,
    bool elevated = false,
    Color? borderColor,
  }) {
    final base = cardBox(selected: selected, inset: inset);
    if (!elevated && borderColor == null) return base;
    return base.copyWith(
      border: Border.all(
        color: borderColor ??
            (elevated
                ? GameTheme.borderLit.withValues(alpha: 0.35)
                : GameTheme.border.withValues(alpha: 0.85)),
        width: selected ? 1.5 : 1.1,
      ),
      boxShadow: elevated
          ? [
              BoxShadow(
                color: GameTheme.torch.withValues(alpha: 0.06),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ]
          : base.boxShadow,
    );
  }

  /// Small pill of information (HUD counters, stat tiles, filters).
  ///
  /// One shape for the whole game — before this there were eight hand-rolled
  /// chips that drifted apart in padding, radius and font size.
  static Widget chip({
    required String label,
    String? icon,
    String? value,
    bool selected = false,
    bool stacked = false,
    Color? tone,
    VoidCallback? onTap,
    double minWidth = 0,
  }) {
    final labelStyle = GameTheme.hint(color: stacked ? GameTheme.parchmentDim : (tone ?? GameTheme.torchHot));
    final valueStyle = GameTheme.readable(color: tone ?? GameTheme.torchHot);
    final parts = <Widget>[
      if (icon != null) ...[
        GameIcon.asset(icon, size: 14),
        SizedBox(width: stacked ? 0 : 4, height: stacked ? 3 : 0),
      ],
      Text(label, style: labelStyle),
      if (value != null) ...[
        SizedBox(width: stacked ? 0 : 6, height: stacked ? 3 : 0),
        Text(value, style: valueStyle),
      ],
    ];
    final body = Container(
      constraints: BoxConstraints(
        minWidth: minWidth,
        minHeight: onTap == null ? 0 : GameTheme.minTouch,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: stacked ? 10 : 6,
        vertical: stacked ? 8 : 4,
      ),
      alignment: Alignment.center,
      decoration: onTap == null
          ? cardBox(selected: selected, inset: stacked)
          : cardBox(selected: selected, inset: stacked).copyWith(
              // Tappable chips read as pressable: hard drop shadow.
              boxShadow: const [
                BoxShadow(color: GameTheme.chunkyShadow, offset: Offset(0, 2)),
              ],
            ),
      child: stacked
          ? Column(mainAxisSize: MainAxisSize.min, children: parts)
          : Row(mainAxisSize: MainAxisSize.min, children: parts),
    );
    if (onTap == null) return body;
    // IntrinsicWidth: Material/InkWell otherwise expand to max width inside Wrap.
    return WebClickScope(
      label: value == null ? label : '$label $value',
      onPressed: onTap,
      child: Semantics(
        button: true,
        selected: selected,
        label: value == null ? label : '$label $value',
        onTap: onTap,
        excludeSemantics: true,
        child: IntrinsicWidth(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(GameTheme.radiusSm),
              child: body,
            ),
          ),
        ),
      ),
    );
  }

  /// Tab-owned status (QUESTS claim hint, GUIDE What's New) — not global META noise.
  static Widget tabBanner(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        text,
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: GameTheme.hint(color: GameTheme.torchHot),
      ),
    );
  }

  /// Low-emphasis navigation (hub shortcuts, “see KEY”).
  static Widget textLink({
    required String label,
    VoidCallback? onPressed,
  }) {
    final enabled = onPressed != null;
    return WebClickScope(
      label: label,
      onPressed: onPressed,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: label,
        onTap: onPressed,
        excludeSemantics: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(GameTheme.radiusSm),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: GameTheme.minTouch),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                child: Center(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: GameTheme.readable(
                      color: enabled
                          ? GameTheme.torchHot
                          : GameTheme.parchmentDim,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// One `label … value` line (offline summary, forge costs, compare sheets).
  static Widget statRow({
    required String label,
    required String value,
    Color? tone,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: GameTheme.hint(),
            ),
          ),
          Text(
            value,
            style: GameTheme.readable(color: tone ?? GameTheme.torchHot),
          ),
        ],
      ),
    );
  }

  /// Themed AlertDialog shell for confirm/import flows.
  ///
  /// [scrollable] keeps the actions pinned and scrolls the body. AlertDialog's
  /// own scrollable flag measures text at an unbounded width, so a wrapped
  /// line paints under the buttons.
  static Widget dialog({
    required String title,
    required Widget content,
    required List<Widget> actions,
    bool scrollable = false,
  }) {
    if (scrollable) {
      return _scrollingDialog(title: title, content: content, actions: actions);
    }
    return Builder(
      builder: (context) {
        final cutout = systemTopInset(context);
        final top = cutout > 24 ? cutout : 24.0;
        return AlertDialog(
      insetPadding: EdgeInsets.fromLTRB(20, top, 20, 24),
      backgroundColor: sheet,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: panelRadius,
        side: BorderSide(
          color: GameTheme.borderLit.withValues(alpha: 0.55),
          width: 1.2,
        ),
      ),
      title: Text(title, style: GameTheme.title()),
      content: content,
      actionsAlignment: MainAxisAlignment.end,
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      actions: actions,
    );
      },
    );
  }

  static Widget _scrollingDialog({
    required String title,
    required Widget content,
    required List<Widget> actions,
  }) {
    return Builder(
      builder: (context) {
        final cutout = systemTopInset(context);
        final top = cutout > 24 ? cutout : 24.0;
        return Dialog(
      backgroundColor: sheet,
      surfaceTintColor: Colors.transparent,
      insetPadding: EdgeInsets.fromLTRB(20, top, 20, 24),
      clipBehavior: Clip.hardEdge,
      shape: RoundedRectangleBorder(
        borderRadius: panelRadius,
        side: BorderSide(
          color: GameTheme.borderLit.withValues(alpha: 0.55),
          width: 1.2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: GameTheme.title()),
            const SizedBox(height: 12),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                physics: const ClampingScrollPhysics(),
                children: [content],
              ),
            ),
            const SizedBox(height: 8),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              spacing: 8,
              overflowSpacing: 8,
              children: actions,
            ),
          ],
        ),
      ),
    );
      },
    );
  }

  /// Square pixel toggle thumb (settings rows) — not Material Switch.
  static Widget toggleMark({required bool value}) {
    // A real switch, not a 20 px box: 52x30 stadium, amber when on
    // (audit F085).
    return AnimatedContainer(
      key: toggleMarkKey,
      duration: const Duration(milliseconds: 140),
      width: 52,
      height: 30,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: value
            ? GameTheme.torch.withValues(alpha: 0.55)
            : GameTheme.stone.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: value ? GameTheme.torchHot : GameTheme.border,
          width: value ? 1.5 : 1,
        ),
      ),
      alignment: value ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: value ? GameTheme.torchHot : GameTheme.parchmentDim,
          shape: BoxShape.circle,
          boxShadow: const [
            BoxShadow(color: GameTheme.chunkyShadow, offset: Offset(0, 1)),
          ],
        ),
      ),
    );
  }

  static const Key toggleMarkKey = ValueKey('toggle-mark');

  /// Discrete horizontal slider (text scale / bag filters).
  static Widget slider({
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
    ValueChanged<double>? onChangeEnd,
    String? label,
    String? semanticsValue,
  }) {
    return _MenuSlider(
      value: value,
      min: min,
      max: max,
      divisions: divisions,
      onChanged: onChanged,
      onChangeEnd: onChangeEnd,
      label: label,
      semanticsValue: semanticsValue,
    );
  }

  /// Expand/collapse block — replaces Material ExpansionTile in menus.
  /// ▸ / ▾ beside SHOW / HIDE on a [fold].
  static const Key foldChevronKey = ValueKey('fold-chevron');
  static const Key foldHeaderKey = ValueKey('menu-fold-header');

  static Widget fold({
    required String title,
    String? subtitle,
    required List<Widget> children,
    bool initiallyExpanded = false,
    String expandLabel = 'SHOW',
    String collapseLabel = 'HIDE',
  }) {
    return _MenuFold(
      title: title,
      subtitle: subtitle,
      initiallyExpanded: initiallyExpanded,
      expandLabel: expandLabel,
      collapseLabel: collapseLabel,
      children: children,
    );
  }
}

class _MenuSlider extends StatelessWidget {
  const _MenuSlider({
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
    this.onChangeEnd,
    this.label,
    this.semanticsValue,
  });

  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;
  final String? label;
  final String? semanticsValue;

  void _setFromLocal(double localX, double width) {
    if (width <= 0) return;
    final t = (localX / width).clamp(0.0, 1.0);
    final raw = min + t * (max - min);
    final step = (max - min) / divisions;
    final snapped = (raw / step).round() * step;
    onChanged(snapped.clamp(min, max));
  }

  @override
  Widget build(BuildContext context) {
    final t = ((value - min) / (max - min)).clamp(0.0, 1.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final pct = ((value - min) / (max - min) * 100).round().clamp(0, 100);
        return Semantics(
          slider: true,
          label: label ?? 'Slider',
          value: semanticsValue ?? '$pct percent',
          child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _setFromLocal(d.localPosition.dx, w),
          onHorizontalDragUpdate: (d) => _setFromLocal(d.localPosition.dx, w),
          onHorizontalDragEnd: (_) => onChangeEnd?.call(value),
          onTapUp: (_) => onChangeEnd?.call(value),
          child: SizedBox(
            height: GameTheme.minTouch,
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                Container(
                  height: 8,
                  decoration: BoxDecoration(
                    color: GameTheme.stone.withValues(alpha: 0.95),
                    borderRadius:
                        BorderRadius.circular(GameTheme.radiusHud),
                    border: Border.all(color: GameTheme.border),
                  ),
                ),
                FractionallySizedBox(
                  widthFactor: t,
                  child: Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: GameTheme.torch.withValues(alpha: 0.85),
                      borderRadius:
                          BorderRadius.circular(GameTheme.radiusHud),
                    ),
                  ),
                ),
                Positioned(
                  left: (w - 16) * t,
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      color: GameTheme.torchHot,
                      borderRadius:
                          BorderRadius.circular(GameTheme.radiusHud),
                      border: Border.all(color: GameTheme.borderLit),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        );
      },
    );
  }
}

class _MenuFold extends StatefulWidget {
  const _MenuFold({
    required this.title,
    required this.children,
    this.subtitle,
    this.initiallyExpanded = false,
    this.expandLabel = 'SHOW',
    this.collapseLabel = 'HIDE',
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;
  final bool initiallyExpanded;
  final String expandLabel;
  final String collapseLabel;

  @override
  State<_MenuFold> createState() => _MenuFoldState();
}

class _MenuFoldState extends State<_MenuFold> {
  late bool _open = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => setState(() => _open = !_open),
            borderRadius: BorderRadius.circular(GameTheme.radiusSm),
            child: ConstrainedBox(
              key: MenuChrome.foldHeaderKey,
              constraints: const BoxConstraints(minHeight: GameTheme.minTouch),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            widget.title,
                            style:
                                GameTheme.section(color: GameTheme.torchHot),
                          ),
                        ),
                        Text(
                          _open ? widget.collapseLabel : widget.expandLabel,
                          style: GameTheme.hint(color: GameTheme.parchmentDim),
                        ),
                        // ▸ closed, ▾ open (audit F087).
                        const SizedBox(width: 4),
                        RotatedBox(
                          key: MenuChrome.foldChevronKey,
                          quarterTurns: _open ? 1 : 0,
                          child: const GameIcon.glyph(
                            UiGlyph.next,
                            size: 10,
                            color: GameTheme.parchmentDim,
                          ),
                        ),
                      ],
                    ),
                    if (widget.subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        widget.subtitle!,
                        style:
                            GameTheme.hint(color: GameTheme.parchmentDim),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        if (_open) ...widget.children,
      ],
    );
  }
}

import 'package:flutter/material.dart';
import '../../core/game_director.dart';
import '../../core/menu_alerts.dart';
import '../../core/menu_router.dart';
import '../../core/meta_systems.dart';
import 'shell_layout.dart';
import '../game_theme.dart';
import '../kenney_button.dart';
import '../menu_chrome.dart';
import '../meta/achievements_overlay.dart';
import '../meta/codex_overlay.dart';
import '../guides_overlay.dart';
import 'craft_overlay.dart';
import 'jobs_overlay.dart';
import 'settings_overlay.dart';
import 'shell_common.dart';
import 'tutorial_sheet_lesson.dart';

/// MORE list: INFO / Settings / Credits plus QUESTS / Craft as tabs (like GEAR).
class MoreList extends StatefulWidget {
  /// MORE → CREDITS. Studio name, owned art — not a third-party pack credit.
  static const creditsBody =
      'Idle Party\n\n'
      'Cognifox Studio\n\n'
      'Sprites and world art: Idle Party\n\n'
      'Made for portrait phones.';

  static const creditsKey = ValueKey('more-credits');

  const MoreList({
    super.key,
    required this.director,
    required this.section,
    required this.onSectionChanged,
    required this.onOpenWhatsNew,
    required this.onClose,
    this.initialInfoPane = 0,
    this.showSectionRail = true,
    this.showPatchNotes = true,
    this.router,
  });

  /// Home: the MENU grid already lists every section, so the sheet shows its
  /// title + BACK only, no second rail of sections (audit F044).
  final bool showSectionRail;

  /// Home: PATCH NOTES is its own MENU tile (F044 / F099).
  final bool showPatchNotes;

  final GameDirector director;
  final MoreSection section;
  final ValueChanged<MoreSection> onSectionChanged;
  final VoidCallback onOpenWhatsNew;
  final VoidCallback onClose;

  /// 0 guide, 1 codex, 2 trophies. The hub CODEX button asks for 1.
  final int initialInfoPane;

  final MenuRouter? router;

  @override
  State<MoreList> createState() => _MoreListState();
}

class _MoreListState extends State<MoreList> with TickerProviderStateMixin {
  late final FlexTabs _tabs;
  int _infoPane = 0;

  @override
  void initState() {
    super.initState();
    _infoPane = widget.initialInfoPane;
    final sections = MenuRouter.visibleMoreSections(widget.director.state);
    var chrome = widget.section;
    if (!sections.contains(chrome)) chrome = MoreSection.info;
    final initial = sections.indexOf(chrome).clamp(0, sections.length - 1);
    _tabs = FlexTabs(
      vsync: this,
      length: sections.length,
      initialIndex: initial,
      onChanged: (i) {
        final next = MenuRouter.visibleMoreSections(widget.director.state);
        if (i >= 0 && i < next.length) {
          widget.onSectionChanged(next[i]);
        }
        setState(() {});
      },
    );
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.director.state;
    final sections = MenuRouter.visibleMoreSections(s);
    var section = widget.section;
    if (!sections.contains(section)) {
      section = MoreSection.info;
    }
    final alert = MenuAlerts.moreAlert(s);
    _tabs.syncToId(sections, section);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showSectionRail)
          MenuChrome.tabRail(
            controller: _tabs.controller,
            onTap: (i) {
              if (i >= 0 && i < sections.length) {
                widget.onSectionChanged(sections[i]);
              }
              setState(() {});
            },
            tabs: [
              for (var i = 0; i < sections.length; i++)
                MenuChrome.bridgedTab(
                  sections[i].rowLabel,
                  onSelect: () {
                    _tabs.controller.animateTo(i);
                    widget.onSectionChanged(sections[i]);
                    setState(() {});
                  },
                ),
            ],
          ),
        if (!alert.isQuiet && section == MoreSection.info)
          MenuChrome.tabBanner(alert.reason),
        const SizedBox(height: 8),
        Expanded(child: _body(context, section)),
      ],
    );
  }

  Widget _body(BuildContext context, MoreSection section) {
    final d = widget.director;
    Widget lessonLine() {
      final router = widget.router;
      if (router == null) return const SizedBox.shrink();
      return TutorialSheetLessonLine(director: d, router: router);
    }

    return switch (section) {
      MoreSection.info => _infoBody(d),
      MoreSection.settings => SettingsOverlay(
        director: d,
        onClose: widget.onClose,
      ),
      MoreSection.credits => const _CreditsPane(),
      MoreSection.craft => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          lessonLine(),
          Expanded(child: CraftOverlay(director: d)),
        ],
      ),
      MoreSection.quests => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
            child: lessonLine(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 12),
              child: JobsOverlay(director: d),
            ),
          ),
        ],
      ),
    };
  }

  Widget _infoBody(GameDirector d) {
    final s = d.state;
    final showCodex = MenuTabs.showCodex(s);
    final panes = showCodex
        ? const ['GUIDE', 'CODEX', 'TROPHIES']
        : const ['GUIDE'];
    final pane = _infoPane.clamp(0, panes.length - 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showPatchNotes && MenuTabs.showWhatsNew(s)) ...[
          GameButton(
            label: 'PATCH NOTES',
            style: GameButtonStyle.grey,
            dense: true,
            onPressed: widget.onOpenWhatsNew,
          ),
          const SizedBox(height: 8),
        ],
        if (showCodex) ...[
          MenuChrome.segmented(
            labels: panes,
            selectedIndex: pane,
            onSelect: (i) => setState(() => _infoPane = i),
          ),
          const SizedBox(height: 8),
        ],
        Expanded(
          child: switch (pane) {
            1 => CodexOverlay(director: d),
            2 => AchievementsOverlay(director: d),
            _ => GuidesOverlay(state: s),
          },
        ),
      ],
    );
  }
}

/// MORE → CREDITS grouped in cards, with the version and the open-source
/// licences (polish7 P045). Same words as [MoreList.creditsBody].
class _CreditsPane extends StatelessWidget {
  const _CreditsPane();

  static const _groups = <(String, String)>[
    ('GAME', 'Idle Party'),
    ('MADE BY', 'Cognifox Studio'),
    ('ART', 'Sprites and world art: Idle Party'),
    ('BUILT FOR', 'Made for portrait phones.'),
  ];

  @override
  Widget build(BuildContext context) {
    return ListView(
      key: MoreList.creditsKey,
      padding: ShellLayout.listPadding,
      children: [
        for (final g in _groups)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: ShellLayout.card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MenuChrome.sectionLabel(g.$1),
                  const SizedBox(height: 2),
                  Text(
                    g.$2,
                    style: GameTheme.readable(color: GameTheme.parchment),
                  ),
                ],
              ),
            ),
          ),
        Text(
          'Version ${MetaSystems.currentVersion}',
          textAlign: TextAlign.center,
          style: GameTheme.hint(color: GameTheme.parchmentDim),
        ),
        const SizedBox(height: 6),
        GameButton(
          label: 'LICENSES',
          style: GameButtonStyle.grey,
          dense: true,
          tip: 'Open-source licences used by the app',
          onPressed: () => showLicensePage(
            context: context,
            applicationName: 'Idle Party',
            applicationVersion: MetaSystems.currentVersion,
          ),
        ),
      ],
    );
  }
}

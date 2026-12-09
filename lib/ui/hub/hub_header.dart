import 'package:flutter/material.dart';
import '../../core/game_logic.dart';
import '../../assets/custom_assets.dart';
import '../cave_atmosphere.dart';
import '../game_icon.dart';
import '../game_theme.dart';
import '../kenney_button.dart';
import '../menu_chrome.dart';
import '../shell/wallet_strip.dart';
import '../web_click_bridge.dart';

class HubSceneBackdrop extends StatelessWidget {
  const HubSceneBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        CaveAtmosphere.fullBleedScene(
          CustomAssets.hubScene,
          alignment: const Alignment(0, -0.08),
        ),
        CaveAtmosphere.readabilityScrim(top: 0.38, bottom: 0.42),
      ],
    );
  }
}

class HubOfflineBanner extends StatelessWidget {
  const HubOfflineBanner({
    super.key,
    required this.text,
    required this.onDismiss,
    this.compact = false,
  });

  final String text;
  final VoidCallback onDismiss;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Open offline summary',
      onTap: onDismiss,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: GameTheme.minTouch),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onDismiss,
            borderRadius: BorderRadius.circular(GameTheme.radiusSm),
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 8 : 12,
                vertical: compact ? 6 : 10,
              ),
              decoration: MenuChrome.hubPanel(),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GameTheme.hint(color: GameTheme.mossLit),
                    ),
                  ),
                  Text(
                    'OPEN SUMMARY',
                    style: GameTheme.section(color: GameTheme.parchmentDim),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Calm Play-store update row. English copy only.
class HubPlayUpdateBanner extends StatelessWidget {
  const HubPlayUpdateBanner({
    super.key,
    required this.onUpdate,
    required this.onLater,
    this.compact = false,
  });

  final VoidCallback onUpdate;
  final VoidCallback onLater;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Update on Google Play',
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(
          compact ? 8 : 10,
          compact ? 5 : 8,
          compact ? 8 : 10,
          compact ? 5 : 8,
        ),
        decoration: MenuChrome.hubPanel(selected: true),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'UPDATE ON GOOGLE PLAY',
              textAlign: TextAlign.center,
              style: GameTheme.hint(color: GameTheme.mossLit),
            ),
            const SizedBox(height: 4),
            Text(
              'A newer Idle Party is ready.',
              textAlign: TextAlign.center,
              style: GameTheme.hint(color: GameTheme.parchmentDim),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: GameButton(
                    label: 'LATER',
                    style: GameButtonStyle.grey,
                    expanded: true,
                    onPressed: onLater,
                    tip: 'Hide until a newer Play build',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: GameButton(
                    label: 'GET UPDATE',
                    style: GameButtonStyle.brown,
                    expanded: true,
                    onPressed: onUpdate,
                    tip: 'Open Google Play',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Keys and copy for the INCOME sheet.
abstract final class HubIncomeSheetKeys {
  static const multiplier = ValueKey('hub-income-multiplier');

  /// Where the gold comes from and what it is for (polish7 P034).
  static const String howLine =
      'Gold flows while the party fights, even when you are away. '
      'Spend it at TRAIN, CAMP, and STORE.';
}

Future<void> showHubIncomeSheet(
  BuildContext context, {
  required String incomeLine,
  required String multiplierLine,
  required String displayTitle,
  required String willRank,
  required int collectionScore,
}) async {
  WebClickBridge.pushLayer();
  try {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: MenuChrome.scrim,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Material(
            color: MenuChrome.sheet,
            borderRadius: MenuChrome.sheetRadius,
            clipBehavior: Clip.antiAlias,
            child: MenuChrome.playSafeArea(
              bottom: true,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    MenuChrome.sheetHandle(),
                    Row(
                      children: [
                        Expanded(
                          child: Text('INCOME', style: GameTheme.title()),
                        ),
                        MenuChrome.sheetCloseX(ctx),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      incomeLine,
                      textAlign: TextAlign.center,
                      style: GameTheme.readable(color: GameTheme.mossLit),
                    ),
                    if (multiplierLine.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        multiplierLine,
                        key: HubIncomeSheetKeys.multiplier,
                        textAlign: TextAlign.center,
                        style: GameTheme.hint(color: GameTheme.parchmentDim),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      HubIncomeSheetKeys.howLine,
                      textAlign: TextAlign.center,
                      style: GameTheme.hint(color: GameTheme.parchmentDim),
                    ),
                    if (willRank.isNotEmpty &&
                        (displayTitle.isNotEmpty || collectionScore > 0)) ...[
                      const SizedBox(height: 6),
                      Text(
                        displayTitle.isEmpty
                            ? '$willRank · $collectionScore'
                            : '$willRank · $displayTitle',
                        textAlign: TextAlign.center,
                        style: GameTheme.hint(color: GameTheme.parchmentDim),
                      ),
                    ],
                    // One exit per sheet: the title-row X (polish7 P002).
                    const SizedBox(height: 4),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  } finally {
    WebClickBridge.popLayer();
  }
}

class HubHeader extends StatelessWidget {
  const HubHeader({
    super.key,
    required this.ascensionLevel,
    required this.gold,
    required this.essence,
    required this.willRank,
    required this.collectionScore,
    required this.displayTitle,
    required this.onOpenSettings,
    this.onOpenAscend,
    required this.incomeLine,
    required this.multiplierLine,
    this.dimIncome = false,
    this.plainChrome = false,
    this.showEssence = true,
    this.huntHint,
    this.blessingStacks = 0,
    this.showBlessingStacks = false,
    this.hubGoldRate,
  });

  final int ascensionLevel;
  final int gold;
  final int essence;
  final String willRank;
  final int collectionScore;
  final String displayTitle;
  final VoidCallback onOpenSettings;

  /// Opens the Ascend confirm. The pill looks like a control, so it is one.
  final VoidCallback? onOpenAscend;
  final String incomeLine;
  final String multiplierLine;
  final bool dimIncome;
  final bool plainChrome;
  final bool showEssence;

  /// Short tonight-hunt tag (TODAY title) for AL-max pill.
  final String? huntHint;

  /// Ascend Blessing stacks for KEEP one-liner.
  final int blessingStacks;

  /// Hide Blessing until ESSENCE / KEEP is unlocked.
  final bool showBlessingStacks;

  /// Compact +g/m next to gold; null hides the suffix.
  final String? hubGoldRate;

  /// Short AL-cap pill: tease the tonight hunt — never "MAX" (not game over).
  static String alCapPillLabel({
    required int ascensionLevel,
    String? huntHint,
    int blessingStacks = 0,
    bool showBlessingStacks = false,
  }) {
    final hunt = (huntHint != null && huntHint.isNotEmpty)
        ? huntHint
        : 'next hunt';
    final bless = showBlessingStacks && blessingStacks > 0
        ? ' · Blessing ×$blessingStacks'
        : '';
    return 'AL $ascensionLevel · $hunt$bless';
  }

  void _openIncome(BuildContext context) {
    showHubIncomeSheet(
      context,
      incomeLine: incomeLine,
      multiplierLine: multiplierLine,
      displayTitle: displayTitle,
      willRank: willRank,
      collectionScore: collectionScore,
    );
  }

  String _alPillLabel() {
    if (plainChrome) return '';
    if (ascensionLevel < GameLogic.maxAscensionLevel) {
      return 'AL $ascensionLevel';
    }
    return HubHeader.alCapPillLabel(
      ascensionLevel: ascensionLevel,
      huntHint: huntHint,
      blessingStacks: blessingStacks,
      showBlessingStacks: showBlessingStacks,
    );
  }

  /// Full AL line for the reader. The painted pill stays short so it fits.
  String _alPillSemantics() {
    if (plainChrome) return '';
    if (ascensionLevel < GameLogic.maxAscensionLevel) {
      final bless = showBlessingStacks && blessingStacks > 0
          ? ', Blessing ×$blessingStacks'
          : '';
      return 'Rebirth, AL $ascensionLevel$bless';
    }
    return 'Rebirth, ${_alPillLabel()}';
  }

  /// Gold, essence, the AL pill, and Settings share one phone row.
  /// A narrow slot uses the dense wallet instead of shrinking the glyphs.
  Widget _slot(Widget child, {required double maxWidth}) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: 64),
      child: Align(alignment: Alignment.centerLeft, child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rateSuffix = !dimIncome ? hubGoldRate : null;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final bounded = width.isFinite;
        // Settings is a 44dp target. The pill keeps enough for "AL 3".
        const settings = GameTheme.minTouch;
        const gap = 6.0;
        const pillSlot = 96.0;
        final reserve = plainChrome ? settings : settings + gap + pillSlot;
        final walletMax = bounded
            ? (width - reserve).clamp(0.0, width)
            : width;
        final wallet = WalletStrip(
          gold: gold,
          essence: essence,
          dense: bounded && walletMax < 220,
          showEssence: showEssence,
          goldRateSuffix: rateSuffix,
          onGoldRateTap: rateSuffix != null ? () => _openIncome(context) : null,
        );
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (bounded) _slot(wallet, maxWidth: walletMax) else wallet,
            if (!plainChrome) ...[
              const SizedBox(width: gap),
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: Semantics(
                      label: _alPillSemantics(),
                      button: onOpenAscend != null,
                      excludeSemantics: true,
                      child: InkWell(
                        onTap: onOpenAscend,
                        borderRadius: BorderRadius.circular(GameTheme.radiusSm),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 6,
                          ),
                          child: HubStatPill(
                            icon: UiIcon.ascend,
                            caption: 'Rebirth',
                            label: _alPillLabel(),
                          ),
                        ),
                      ),
                    ),
                ),
              ),
            ] else
              const Spacer(),
            GameIconButton(
              label: 'Settings',
              asset: UiIcon.settings,
              size: 18,
              onPressed: onOpenSettings,
            ),
          ],
        );
      },
    );
  }
}

class HubStatPill extends StatelessWidget {
  const HubStatPill({
    super.key,
    required this.icon,
    required this.label,
    this.caption,
  });
  final String icon;
  final String label;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        GameIcon.asset(icon, size: 14),
        const SizedBox(width: 4),
        if (caption != null) ...[
          Flexible(
            child: Text(
              caption!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GameTheme.hint(color: GameTheme.parchmentDim),
            ),
          ),
          const SizedBox(width: 3),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GameTheme.readable(color: GameTheme.parchment),
          ),
        ),
      ],
    );
  }
}

/// Painted campaign map with tappable zone markers (saga / idle path style).

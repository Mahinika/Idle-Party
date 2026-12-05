import 'package:flutter/material.dart';

import '../../core/game_director.dart';
import '../../core/game_logic.dart';
import '../../core/game_state.dart';
import '../../core/gear/gear_scorer.dart';
import '../../core/market_listings_service.dart';
import '../../core/market_service.dart';
import '../../models/hero.dart';
import '../../models/loot.dart';
import '../../models/market_listing.dart';
import '../chunky_face.dart';
import '../equipment_icon.dart';
import '../game_icon.dart';
import '../game_theme.dart';
import '../kenney_button.dart';
import '../menu_chrome.dart';
import '../web_click_bridge.dart';
import 'home/nav_clearance.dart';
import 'power_upgrade_row.dart';
import 'shell_common.dart';
import 'shell_layout.dart';
import 'tutorial_sheet_lesson.dart';
import '../../core/menu_router.dart';

/// GOLD → MARKET — few controls: flask, upgrades/all, tap listing to buy.
class MarketOverlay extends StatefulWidget {
  const MarketOverlay({
    super.key,
    required this.director,
    this.router,
    this.inlineUnderFight = false,
    this.expandedTrackList = false,
    this.controlsInHeader = false,
    this.upgradesOnly,
    this.onUpgradesOnlyChanged,
  });
  final GameDirector director;
  final MenuRouter? router;
  final bool inlineUnderFight;
  final bool expandedTrackList;

  /// SPLIT under the fight: flasks, filter and reroll sit in the panel
  /// header ([MarketHeaderControls]) so the list shows listings only and
  /// the first one stays above the fold at the 1.45 text cap.
  final bool controlsInHeader;

  /// Filter owned by the host (with [controlsInHeader]). Null keeps it
  /// local, starting on upgrades.
  final bool? upgradesOnly;
  final ValueChanged<bool>? onUpgradesOnlyChanged;

  @override
  State<MarketOverlay> createState() => _MarketOverlayState();
}

class _MarketOverlayState extends State<MarketOverlay> {
  /// Start on upgrades — the usual reason to open MARKET.
  bool _localUpgradesOnly = true;

  bool get _upgradesOnly => widget.upgradesOnly ?? _localUpgradesOnly;

  void _setUpgradesOnly(bool value) {
    final host = widget.onUpgradesOnlyChanged;
    if (host != null) {
      host(value);
    } else {
      setState(() => _localUpgradesOnly = value);
    }
  }

  @override
  void initState() {
    super.initState();
    // Listing refresh notifies the director. Doing that here marks the shell
    // dirty in the middle of this build, so the tutorial line never lands.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.director.ensureMarketListings();
    });
  }

  bool get _boundedList => widget.inlineUnderFight || widget.expandedTrackList;

  @override
  Widget build(BuildContext context) {
    final director = widget.director;
    final state = director.state;
    if (_boundedList) {
      return _boundedMarketBody(context, state, director);
    }
    return SingleChildScrollView(
      child: _fullBody(context, state, director, compactControls: true),
    );
  }

  Widget _boundedMarketBody(
    BuildContext context,
    GameState state,
    GameDirector director,
  ) {
    final listings = _sortedFilteredListings(state);
    // Controls scroll with the listings: at 1.45 the wrapped chip rows can
    // not push the fixed panel past its bottom.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              ShellLayout.sheetHorizontal,
              0,
              ShellLayout.sheetHorizontal,
              8 + NavClearance.of(context),
            ),
            children: [
              if (widget.router != null)
                TutorialSheetLessonLine(
                  director: director,
                  router: widget.router!,
                ),
              if (!widget.controlsInHeader) ...[
                _marketTopControls(state, director, compact: true),
                ShellLayout.gap(4),
                _filterChips(state, director),
                ShellLayout.gap(4),
              ] else
                ShellLayout.gap(2),
              ...listings.isEmpty
                  ? [
                      ShellLayout.hint(
                        _upgradesOnly
                            ? 'No upgrades in stock.'
                            : 'No listings.',
                        maxLines: 2,
                      ),
                      if (_upgradesOnly) ...[
                        const SizedBox(height: 8),
                        GameButton(
                          label: 'ALL GEAR',
                          style: GameButtonStyle.grey,
                          dense: true,
                          expanded: false,
                          onPressed: () => _setUpgradesOnly(false),
                        ),
                      ] else ...[
                        const SizedBox(height: 8),
                        GameButton(
                          label: 'REROLL',
                          style: GameButtonStyle.grey,
                          dense: true,
                          expanded: false,
                          onPressed:
                              state.gold >=
                                  GameLogic.marketListingsPaidRefreshCost(state)
                              ? director.refreshMarketListings
                              : null,
                        ),
                      ],
                    ]
                  : [
                      for (final listing in listings)
                        _listingCard(state, director, listing),
                    ],
            ],
          ),
        ),
      ],
    );
  }

  /// UPGRADES / ALL GEAR plus the reroll chip. A [Wrap], never a sideways
  /// scroll: at 1.45 the reroll price takes its own line instead of being
  /// cut at the edge.
  Widget _filterChips(GameState state, GameDirector director) {
    final upgradeCount = state.marketListings
        .where((l) => _upgradeHeroName(state, l) != null)
        .length;
    // The filter is one toggle on its own row; the reroll is a buy button
    // under it, not a third chip that wraps with the filters (polish7 P022).
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MenuChrome.segmented(
          dense: true,
          labels: [
            upgradeCount > 0 ? 'UPGRADES · $upgradeCount' : 'UPGRADES',
            'ALL GEAR',
          ],
          selectedIndex: _upgradesOnly ? 0 : 1,
          onSelect: (i) => _setUpgradesOnly(i == 0),
        ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: _rerollChip(state, director),
        ),
      ],
    );
  }

  /// Paid reroll while listings are on cooldown, "Fresh stock" otherwise.
  Widget _rerollChip(GameState state, GameDirector director) {
    final refreshCost = GameLogic.marketListingsPaidRefreshCost(state);
    final freeReady = MarketListingsService.refreshRemainingMs(state) <= 0;
    if (freeReady) {
      return _marketFlaskChip(label: 'Fresh stock', tone: GameTheme.mossLit);
    }
    // A real buy button with the gold icon, not a filter-looking chip
    // (polish7 P022). Gold when affordable, grey when short.
    final can = state.gold >= refreshCost;
    return GameButton(
      label: 'Reroll ${formatGold(refreshCost)}',
      icon: UiIcon.gold,
      dense: true,
      expanded: false,
      style: can ? GameButtonStyle.gold : GameButtonStyle.grey,
      tip: can ? null : 'Need ${formatGold(refreshCost - state.gold)} more',
      onPressed: can ? director.refreshMarketListings : null,
    );
  }

  Widget _marketTopControls(
    GameState state,
    GameDirector director, {
    required bool compact,
  }) {
    final flaskCost = GameLogic.marketFlaskCost(state);
    final bandageCost = GameLogic.marketBandageCost(state);
    final refreshCost = GameLogic.marketListingsPaidRefreshCost(state);
    final freeReady = MarketListingsService.refreshRemainingMs(state) <= 0;
    final canFlask = state.gold >= flaskCost;
    final canBandage = state.gold >= bandageCost;
    final canReroll = state.gold >= refreshCost;

    if (compact) {
      final wrap = Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _marketFlaskChip(
            label: canFlask
                ? 'Flask ${formatGold(flaskCost)}'
                : 'Flask need ${formatGold(flaskCost)}',
            selected: canFlask,
            onTap: canFlask ? director.buyMarketFlask : null,
          ),
          _marketFlaskChip(
            label: 'Buy 3 flasks · ${formatGold(flaskCost * 3)}',
            onTap: state.gold >= flaskCost * 3
                ? () => director.buyMarketFlasks()
                : null,
          ),
          _marketFlaskChip(
            label: 'Bandage ${formatGold(bandageCost)}',
            onTap: canBandage ? director.buyMarketBandage : null,
          ),
        ],
      );
      return wrap;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (freeReady)
          ShellLayout.hint('Listings fresh', maxLines: 1)
        else ...[
          GameButton(
            label: 'REROLL · ${formatGold(refreshCost)}',
            style: GameButtonStyle.grey,
            dense: true,
            onPressed: canReroll ? director.refreshMarketListings : null,
          ),
          ShellLayout.gap(4),
          ShellLayout.hint(
            'Free refresh in ${MarketListingsService.formatRefreshRemaining(state)}',
            maxLines: 1,
          ),
        ],
        ShellLayout.gap(10),
        GameButton(
          label: canFlask
              ? 'BUY FLASK · ${formatGold(flaskCost)}'
              : 'FLASK · NEED ${formatGold(flaskCost)}',
          tip: 'Heals the whole party when HP is low (auto in AFK).',
          dense: true,
          style: canFlask ? GameButtonStyle.gold : GameButtonStyle.grey,
          primary: canFlask,
          onPressed: canFlask ? director.buyMarketFlask : null,
        ),
        ShellLayout.gap(6),
        ShellLayout.secondaryActionRow(
          children: [
            GameButton(
              label: 'BUY 3 · ${formatGold(flaskCost * 3)}',
              style: GameButtonStyle.grey,
              dense: true,
              onPressed: state.gold >= flaskCost * 3
                  ? () => director.buyMarketFlasks()
                  : null,
            ),
            GameButton(
              label: 'BANDAGE · ${formatGold(bandageCost)}',
              style: GameButtonStyle.grey,
              dense: true,
              onPressed: canBandage ? director.buyMarketBandage : null,
            ),
          ],
        ),
      ],
    );
  }

  Widget _fullBody(
    BuildContext context,
    GameState state,
    GameDirector director, {
    required bool compactControls,
  }) {
    final listings = _sortedFilteredListings(state);
    final upgradeCount = state.marketListings
        .where((l) => _upgradeHeroName(state, l) != null)
        .length;
    final refreshCost = GameLogic.marketListingsPaidRefreshCost(state);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: ShellLayout.sheetHorizontal,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.router != null)
            TutorialSheetLessonLine(
              director: director,
              router: widget.router!,
            ),
          _marketTopControls(state, director, compact: compactControls),
          if (!compactControls) ...[
            ShellLayout.gap(6),
            ShellLayout.hint(
              '${_marketHealCount(state)} · Flask: party heal · Bandage: one hero most hurt',
              maxLines: 2,
            ),
          ],
          ShellLayout.gap(8),
          if (compactControls)
            _filterChips(state, director)
          else
            Row(
              children: [
                MenuChrome.chip(
                  label: upgradeCount > 0
                      ? 'UPGRADES · $upgradeCount'
                      : 'UPGRADES',
                  selected: _upgradesOnly,
                  onTap: () => _setUpgradesOnly(true),
                ),
                const SizedBox(width: 6),
                MenuChrome.chip(
                  label: 'ALL GEAR',
                  selected: !_upgradesOnly,
                  onTap: () => _setUpgradesOnly(false),
                ),
              ],
            ),
          ShellLayout.gap(8),
          ShellLayout.hint(
            'Fills an empty slot. UPGRADE is stronger than what is worn.',
            maxLines: 2,
          ),
          ShellLayout.gap(6),
          if (listings.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                children: [
                  const GameIcon.asset(
                    UiIcon.shop,
                    size: 36,
                    color: GameTheme.parchmentDim,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _upgradesOnly
                        ? 'No upgrades in stock.'
                        : 'The market is empty.',
                    textAlign: TextAlign.center,
                    style: GameTheme.readable(color: GameTheme.parchmentDim),
                  ),
                  if (_upgradesOnly) ...[
                    const SizedBox(height: 8),
                    GameButton(
                      label: 'ALL GEAR',
                      style: GameButtonStyle.grey,
                      dense: true,
                      expanded: false,
                      onPressed: () => _setUpgradesOnly(false),
                    ),
                  ] else ...[
                    const SizedBox(height: 8),
                    GameButton(
                      label: 'REROLL',
                      style: GameButtonStyle.grey,
                      dense: true,
                      expanded: false,
                      onPressed: state.gold >= refreshCost
                          ? director.refreshMarketListings
                          : null,
                    ),
                  ],
                ],
              ),
            )
          else
            for (final listing in listings)
              _listingCard(state, director, listing),
          if (listings.isNotEmpty) ...[
            ShellLayout.gap(8),
            ShellLayout.hint(
              'Tap a listing to buy · this-run gear only',
              maxLines: 2,
            ),
          ],
        ],
      ),
    );
  }

  List<MarketListing> _sortedFilteredListings(GameState state) {
    final list = [
      for (final listing in state.marketListings)
        if (!_upgradesOnly || _upgradeHeroName(state, listing) != null) listing,
    ];
    list.sort((a, b) {
      final aUp = _upgradeHeroName(state, a) != null;
      final bUp = _upgradeHeroName(state, b) != null;
      if (aUp != bUp) return aUp ? -1 : 1;
      final aAfford = state.gold >= a.priceGold;
      final bAfford = state.gold >= b.priceGold;
      if (aUp && aAfford != bAfford) return aAfford ? -1 : 1;
      return a.priceGold.compareTo(b.priceGold);
    });
    return list;
  }

  Widget _listingCard(
    GameState state,
    GameDirector director,
    MarketListing listing,
  ) {
    final item = listing.item;
    final upgradeHero = _upgradeHeroName(state, listing);
    final isUpgrade = upgradeHero != null;
    final isGapFill =
        !isUpgrade && MarketListingsService.isGapFillListing(state, listing);
    final canBuy = state.gold >= listing.priceGold;
    final showUpgradeBadge = isUpgrade && canBuy;
    final price = formatGold(listing.priceGold);
    final ilvl = item.effectiveItemLevel;
    final compare = isUpgrade ? _wornCompare(state, listing) : null;
    // "now › next": what is worn today, then the listing in green.
    final (String subtitle, String? next) = isUpgrade
        ? (compare != null
              ? ('$upgradeHero · ${compare.now}', compare.next)
              : ('$upgradeHero · upgrade', null))
        : isGapFill
        ? ('Fills empty slot · ${_slotLabel(listing.slot)}', 'i$ilvl')
        : ('${_slotLabel(listing.slot)} · iLvl $ilvl', null);
    final rim = rarityBorderColor(item.rarity);
    void buy() => director.buyMarketListing(listing.id);

    return Semantics(
      button: true,
      label: canBuy ? 'Buy ${item.name}, $price' : '${item.name}, need $price',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: canBuy
            ? buy
            : () => director.showToast('Need $price', life: 1.6),
        child: PowerUpgradeRow(
          accent: rim.withValues(alpha: 0.85),
          selected: showUpgradeBadge || isGapFill,
          dense: true,
          leading: UpgradeIconTile(
            accent: rim,
            child: EquipmentIcon(item: item, size: 30),
          ),
          title: item.name,
          // Two lines, so "Guard Clo…" reads whole (polish7 P023).
          titleLines: 2,
          // Keep the UPGRADE tag when broke; "Need Ng more" sits under it
          // (audit F067). The gold face and the plum rim stay buy-only.
          tag: isUpgrade
              ? 'UPGRADE'
              : isGapFill
              ? 'EMPTY SLOT'
              : null,
          subtitle: subtitle,
          gainNext: next,
          detail: null,
          trailing: ExcludeSemantics(
            child: PowerUpgradePriceChip(
              label: price,
              primary: showUpgradeBadge,
              onPressed: canBuy ? buy : null,
              caption: PowerUpgradePriceChip.needMoreCaption(
                cost: listing.priceGold,
                have: state.gold,
                format: formatGold,
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _slotLabel(EquipmentSlot slot) {
    return switch (slot) {
      EquipmentSlot.offHand => 'OFF',
      EquipmentSlot.ring || EquipmentSlot.ring2 => 'RING',
      EquipmentSlot.trinket || EquipmentSlot.trinket2 => 'CHARM',
      _ => slot.name.toUpperCase(),
    };
  }

  static String? _upgradeHeroName(GameState state, MarketListing listing) {
    if (listing.targetHeroIndex >= 0 &&
        listing.targetHeroIndex < state.heroes.length) {
      final hero = state.heroes[listing.targetHeroIndex];
      final cmp = GearScorer.compareForHeroSlot(
        hero,
        listing.item,
        listing.slot,
        pairingStash: state.gearStash,
      );
      if (cmp.isUpgrade) return hero.shownName;
    }
    for (final hero in state.heroes) {
      final cmp = GearScorer.compareForHeroSlot(
        hero,
        listing.item,
        listing.slot,
        pairingStash: state.gearStash,
      );
      if (cmp.isUpgrade) return hero.shownName;
    }
    return null;
  }

  /// Worn vs listing for the hero the listing upgrades: ("i5", "i9 · +37").
  ({String now, String next})? _wornCompare(
    GameState state,
    MarketListing listing,
  ) {
    PartyHero? hero;
    if (listing.targetHeroIndex >= 0 &&
        listing.targetHeroIndex < state.heroes.length) {
      hero = state.heroes[listing.targetHeroIndex];
    } else {
      for (final h in state.heroes) {
        final cmp = GearScorer.compareForHeroSlot(
          h,
          listing.item,
          listing.slot,
          pairingStash: state.gearStash,
        );
        if (cmp.isUpgrade) {
          hero = h;
          break;
        }
      }
    }
    if (hero == null) return null;
    final cmp = GearScorer.compareForHeroSlot(
      hero,
      listing.item,
      listing.slot,
      pairingStash: state.gearStash,
    );
    if (!cmp.isUpgrade) return null;
    final wornIlvl = hero.itemIn(listing.slot)?.effectiveItemLevel;
    final ilvl = listing.item.effectiveItemLevel;
    final gain = cmp.powerDelta > 0 ? ' · +${cmp.powerDelta}' : '';
    return (
      now: wornIlvl != null ? 'i$wornIlvl' : 'empty',
      next: 'i$ilvl$gain',
    );
  }

  Widget _marketFlaskChip({
    required String label,
    bool selected = false,
    VoidCallback? onTap,
    Color? tone,
  }) {
    // IntrinsicWidth: a disabled chip is a centred box that would fill the
    // whole Wrap line.
    return IntrinsicWidth(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: GameTheme.minTouch),
        child: MenuChrome.chip(
          label: label,
          selected: selected,
          onTap: onTap,
          tone: tone,
        ),
      ),
    );
  }

  static String _marketHealCount(GameState state) {
    var flasks = 0;
    var bandages = 0;
    void tally(EquipmentItem? c) {
      if (c == null || c.slot != EquipmentSlot.consumable) return;
      if (MarketService.isBandageConsumable(c)) {
        bandages++;
      } else {
        flasks++;
      }
    }

    for (final h in state.heroes) {
      tally(h.itemIn(EquipmentSlot.consumable));
    }
    for (final g in state.gearStash) {
      tally(g);
    }
    return 'Have ${_marketCount(flasks, 'flask', 'flasks')} · '
        '${_marketCount(bandages, 'bandage', 'bandages')}';
  }

  static String _marketCount(int n, String one, String many) =>
      '$n ${n == 1 ? one : many}';
}

/// MARKET controls for the SPLIT panel header, next to FORGE / CAMP /
/// MARKET (where FORGE shows ×1 / ×10 / MAX): a flask dropdown chip
/// (flask, three flasks, bandage, and the UPGRADES / ALL GEAR filter) and
/// the reroll chip ("Reroll 27k"). Both are 48x48 dp taps and never
/// scroll sideways.
class MarketHeaderControls extends StatelessWidget {
  const MarketHeaderControls({
    super.key,
    required this.director,
    required this.upgradesOnly,
    required this.onUpgradesOnlyChanged,
  });

  final GameDirector director;
  final bool upgradesOnly;
  final ValueChanged<bool> onUpgradesOnlyChanged;

  /// "27k" past 9,999 gold, "8,500g" under it. The full price is in the
  /// semantics label and the dropdown.
  static String compactGold(int gold) =>
      gold >= 10000 ? formatCount(gold) : formatGold(gold);

  @override
  Widget build(BuildContext context) {
    final state = director.state;
    final refreshCost = GameLogic.marketListingsPaidRefreshCost(state);
    final freeReady = MarketListingsService.refreshRemainingMs(state) <= 0;
    final canReroll = state.gold >= refreshCost;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Flasks get their own sheet; the UPG / ALL filter is a header chip
        // that flips in place (audit F047).
        _chip(
          key: flaskKey,
          label: 'Flasks',
          onTap: () => _openMenu(context),
          // The flask says what it is, not a bare red icon (polish7 P024).
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const GameIcon.asset(UiIcon.flask, size: 18),
              const SizedBox(width: 2),
              Text(
                flaskCaption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GameTheme.hint(color: GameTheme.parchment),
              ),
            ],
          ),
        ),
        const SizedBox(width: 4),
        _chip(
          key: filterKey,
          label: 'Filter',
          value: upgradesOnly ? 'Showing upgrades' : 'Showing all gear',
          onTap: () => onUpgradesOnlyChanged(!upgradesOnly),
          child: Text(
            upgradesOnly ? filterUpgradesShort : filterAllShort,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GameTheme.hint(color: GameTheme.toggleOnAccent),
          ),
        ),
        const SizedBox(width: 4),
        if (freeReady)
          _chip(
            label: 'Fresh stock',
            child: Text(
              'Fresh',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GameTheme.hint(color: GameTheme.mossLit),
            ),
          )
        else
          _chip(
            key: rerollKey,
            label: canReroll
                ? 'Reroll ${formatGold(refreshCost)}'
                : 'Reroll ${formatGold(refreshCost)}. '
                      'Need ${formatGold(refreshCost - state.gold)} more',
            onTap: canReroll ? director.refreshMarketListings : null,
            // Gold = can pay now; grey = short. Same rule as every buy.
            tone: canReroll ? ChunkyTone.gold : ChunkyTone.grey,
            // At big text "Reroll" stacks over the price instead of being
            // dropped, so the chip still says what it does (polish7 P024).
            child: Builder(
              builder: (context) {
                final ink = GameTheme.hint(
                  color: ChunkyFace.textOn(
                    canReroll ? ChunkyTone.gold : ChunkyTone.grey,
                  ),
                );
                final price = Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const GameIcon.asset(UiIcon.gold, size: 14),
                    const SizedBox(width: 3),
                    Text(
                      compactGold(refreshCost),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ink,
                    ),
                  ],
                );
                if (MediaQuery.textScalerOf(context).scale(1) > 1.2) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Reroll',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ink.copyWith(height: 1.0),
                      ),
                      price,
                    ],
                  );
                }
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Reroll ',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ink,
                    ),
                    price,
                  ],
                );
              },
            ),
          ),
      ],
    );
  }

  /// Chip text for the active filter.
  static const String filterUpgradesShort = 'UPG';
  static const Key rerollKey = ValueKey('market-reroll');
  static const Key flaskKey = ValueKey('market-flask');
  static const Key filterKey = ValueKey('market-filter');
  static const String filterAllShort = 'ALL';

  /// Caption beside the flask icon (polish7 P024).
  static const String flaskCaption = 'Flask';

  Widget _chip({
    Key? key,
    required String label,
    required Widget child,
    String? value,
    VoidCallback? onTap,
    ChunkyTone tone = ChunkyTone.stone,
  }) {
    final face = ChunkyFace(
      key: key,
      tone: tone,
      raised: onTap != null,
      minWidth: GameTheme.chunkyFace,
      minHeight: GameTheme.chunkyFace,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: child,
    );
    return WebClickScope(
      label: label,
      onPressed: onTap,
      child: Semantics(
        button: onTap != null,
        enabled: onTap != null,
        label: label,
        value: value,
        onTap: onTap,
        excludeSemantics: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(GameTheme.radiusSm),
            child: TapPad(
              minWidth: GameTheme.primaryTouch,
              minHeight: GameTheme.primaryTouch,
              child: face,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openMenu(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ListenableBuilder(
        listenable: director,
        builder: (ctx, _) {
          final state = director.state;
          final flaskCost = GameLogic.marketFlaskCost(state);
          final bandageCost = GameLogic.marketBandageCost(state);
          final canFlask = state.gold >= flaskCost;
          void run(VoidCallback action) {
            action();
            Navigator.pop(ctx);
          }

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewPaddingOf(ctx).bottom,
            ),
            child: Material(
              color: GameTheme.sheet,
              borderRadius: MenuChrome.sheetRadius,
              child: SingleChildScrollView(
                padding: ShellLayout.sheetPadding,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    MenuChrome.sheetHandle(),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'MARKET · flasks',
                            style: GameTheme.section(),
                          ),
                        ),
                        MenuChrome.sheetClosePill(ctx),
                      ],
                    ),
                    ShellLayout.gap(4),
                    // Two lines so a wrap never starts with a lone "·".
                    ShellLayout.hint(
                      _MarketOverlayState._marketHealCount(state),
                      maxLines: 1,
                    ),
                    ShellLayout.hint(
                      'Flask: party heal · Bandage: one hero most hurt',
                      maxLines: 2,
                    ),
                    ShellLayout.gap(8),
                    GameButton(
                      label: canFlask
                          ? 'BUY FLASK · ${formatGold(flaskCost)}'
                          : 'FLASK · NEED ${formatGold(flaskCost)}',
                      dense: true,
                      style: canFlask
                          ? GameButtonStyle.gold
                          : GameButtonStyle.grey,
                      primary: canFlask,
                      onPressed: canFlask
                          ? () => run(director.buyMarketFlask)
                          : null,
                    ),
                    ShellLayout.gap(6),
                    GameButton(
                      label: 'BUY 3 · ${formatGold(flaskCost * 3)}',
                      style: GameButtonStyle.grey,
                      dense: true,
                      onPressed: state.gold >= flaskCost * 3
                          ? () => run(() => director.buyMarketFlasks())
                          : null,
                    ),
                    ShellLayout.gap(6),
                    GameButton(
                      label: 'BANDAGE · ${formatGold(bandageCost)}',
                      style: GameButtonStyle.grey,
                      dense: true,
                      onPressed: state.gold >= bandageCost
                          ? () => run(director.buyMarketBandage)
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

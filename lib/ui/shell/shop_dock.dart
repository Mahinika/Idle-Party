import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/ad_boost.dart';
import '../../core/app_analytics.dart';
import '../../core/game_director.dart';
import '../../core/menu_alerts.dart';
import '../../core/remote_tune.dart';
import '../../core/shop_billing.dart';
import '../../core/shop_catalog.dart';
import '../../core/shop_hub_offer.dart';
import '../../core/home_layout.dart';
import '../../core/nav_copy.dart';
import '../../core/shop_store.dart';
import '../game_icon.dart';
import '../game_theme.dart';
import '../kenney_button.dart';
import '../menu_chrome.dart';
import '../shell/shell_layout.dart';
import 'home/home_nav_bar.dart';
import '../redeem_coupon_dialog.dart';

/// Bottom-tab SHOP: real-money catalog via Play Billing.
class ShopDock extends StatefulWidget {
  const ShopDock({super.key, required this.director, this.homeCompact = false});

  /// Price line while Play has no price for a pack.
  static const String noPrice = '—';

  /// Store line while Play billing is not connected (polish7 P058).
  static const String needsPlayLine =
      'Waiting for Google Play — packs show prices once it connects.';

  /// True for a store line that waits on Play: it gets the one-row banner
  /// with RETRY (audit F026, polish7 P058).
  static bool isWaitingLine(String line) =>
      line == needsPlayLine || line.startsWith('Waiting for');

  /// A card's note in place of a dead UNAVAILABLE button (polish7 P058).
  static const String needsPlay = 'Needs Google Play';

  /// The one-row "Waiting for Play billing" banner.
  static const Key billingBannerKey = ValueKey('shop-billing-banner');

  /// Widget/golden tests only — bypasses Play catalog when set.
  @visibleForTesting
  static String goldenTestPriceLabel = '';

  @visibleForTesting
  static String rowTag(
    ShopCatalogItem item, {
    bool cinderPouchDoubled = false,
  }) => _ShopRow.tag(item, cinderPouchDoubled: cinderPouchDoubled);

  final GameDirector director;

  /// Home sheet: one pick + expand (matches SPLIT forge).
  final bool homeCompact;

  /// One-line SHOP header. It no longer lists pack names: the cards below
  /// already do, and the header named packs that were not on the card list
  /// (1.16, approved by Robert). Text only; the shelf is unchanged.
  static String _paidShelfSummary({Set<String>? playListed}) {
    final names = ShopCatalog.shelf(playListed: playListed);
    if (playListed != null && names.isNotEmpty) return 'Paid packs are below.';
    return 'Paid packs show below once Play connects.';
  }

  static String conveniencePolicyLead({
    required bool showEssence,
    HomeLayout layout = HomeLayout.classic,
    Set<String>? playListed,
  }) {
    final scrolls = layout == HomeLayout.home
        ? 'Free tickets are in SCROLLS.'
        : 'SCROLLS tickets live on the hub.';
    final lead = '$scrolls ${_paidShelfSummary(playListed: playListed)}';
    return layout == HomeLayout.home ? lead : NavCopy.playerText(lead, layout);
  }

  static String conveniencePolicyBody({
    required bool showEssence,
    HomeLayout layout = HomeLayout.classic,
    Set<String>? playListed,
  }) {
    final essenceBit = showEssence ? ' Essence is under ESSENCE.' : '';
    final paid = _paidShelfSummary(playListed: playListed);
    final scrolls = layout == HomeLayout.home
        ? 'Free tickets are in SCROLLS.'
        : 'Free tickets are SCROLLS on the hub.';
    final raw =
        '$scrolls $paid '
        'Bag space and pet errands use gold or Cinders in GEAR'
        '${showEssence ? ' and ESSENCE' : ''} — not real money. '
        'Gold is under GOLD.$essenceBit';
    return NavCopy.playerText(raw, layout);
  }

  /// SHOP blurb. ESSENCE is named only when that tab exists.
  static String convenienceLine({
    required bool showEssence,
    HomeLayout layout = HomeLayout.classic,
  }) {
    final essenceBit = showEssence ? ' Essence is under ESSENCE.' : '';
    if (layout == HomeLayout.home) {
      return 'SCROLLS tickets: fight rail. Paid packs list here once Play connects. '
          'Bag space and pet errands use gold or Cinders in PARTY'
          '${showEssence ? ' and ESSENCE' : ''} — not real money. '
          'Gold buys TRAIN, CAMP and STORE under the fight.$essenceBit';
    }
    final raw =
        'Free tickets are SCROLLS on the hub. '
        'Paid packs are here once Play is connected. '
        'Bag space and pet errands use gold or Cinders in GEAR'
        '${showEssence ? ' and ESSENCE' : ''} — not real money. '
        'Gold is under GOLD.$essenceBit';
    return NavCopy.playerText(raw, layout);
  }

  @override
  State<ShopDock> createState() => _ShopDockState();
}

class _ShopDockState extends State<ShopDock> {
  final Set<String> _productViewsLogged = {};
  List<String> _pendingProductViewLog = const [];

  @override
  void initState() {
    super.initState();
    unawaited(AppAnalytics.storeView());
    unawaited(_refresh());
    widget.director.addListener(_scheduleProductViewLog);
  }

  @override
  void dispose() {
    widget.director.removeListener(_scheduleProductViewLog);
    super.dispose();
  }

  void _scheduleProductViewLog() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _logProductViewsOnce());
  }

  void _logProductViewsOnce() {
    if (!mounted) return;
    final catalogOk = ShopStore.productsReady;
    if (!catalogOk) return;
    final playListed = {
      for (final item in ShopCatalog.offered)
        if (ShopStore.storeLists(item.id)) item.id,
    };
    final items = RemoteTune.pin(
      ShopCatalog.shelf(playListed: playListed, state: widget.director.state),
    );
    final ids = [for (final item in items) item.id];
    if (listEquals(ids, _pendingProductViewLog)) return;
    _pendingProductViewLog = ids;
    for (final id in ids) {
      if (_productViewsLogged.add(id)) {
        unawaited(AppAnalytics.storeProductView(id));
      }
    }
  }

  Future<void> _refresh() async {
    await ShopStore.refreshProducts();
    if (mounted) setState(() {});
  }

  void _buy(ShopCatalogItem item) {
    unawaited(
      widget.director.buyShopItem(item.id).then((_) {
        if (mounted) setState(() {});
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.director,
      builder: (context, _) {
        final state = widget.director.state;
        final storeOk = ShopBilling.billingReady && ShopStore.storeAvailable;
        final catalogOk = ShopStore.productsReady;
        final storeLine = storeOk
            ? (catalogOk
                  ? 'Prices come from Google Play.'
                  : 'Waiting for Play catalog…')
            : ShopDock.needsPlayLine;
        final playListed = ShopStore.productsReady
            ? {
                for (final item in ShopCatalog.offered)
                  if (ShopStore.storeLists(item.id)) item.id,
              }
            : null;
        final items = RemoteTune.pin(
          ShopCatalog.shelf(playListed: playListed, state: state),
        );
        _scheduleProductViewLog();
        final featured = ShopHubOffer.featuredItem(state);
        final showFeatured =
            featured != null &&
            (_priceReady(featured) || ShopBilling.isOwned(state, featured));
        // One line on top; the full policy is in "How the shop works"
        // (audit F027).
        final hint = ShopDock.conveniencePolicyLead(
          showEssence: MenuTabs.showCamp(state),
          layout: state.homeLayout,
          playListed: playListed,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _page(
                hint: hint,
                storeLine: storeLine,
                items: items,
                featured: showFeatured ? featured : null,
                showAccountActions: true,
              ),
            ),
          ],
        );
      },
    );
  }

  /// Play's localized price. Never the catalog's hardcoded label.
  String _priceLabel(ShopCatalogItem item) {
    final test = ShopDock.goldenTestPriceLabel;
    if (test.isNotEmpty) return test;
    final live = ShopStore.storePriceLabel(item.id)?.trim();
    // The button already says UNAVAILABLE; the price line is a dash
    // (audit F071).
    if (live == null || live.isEmpty) return ShopDock.noPrice;
    return live;
  }

  bool _priceReady(ShopCatalogItem item) {
    if (ShopDock.goldenTestPriceLabel.isNotEmpty) return true;
    final live = ShopStore.storePriceLabel(item.id)?.trim();
    return live != null && live.isNotEmpty;
  }

  Widget _page({
    required String hint,
    required String storeLine,
    required List<ShopCatalogItem> items,
    ShopCatalogItem? featured,
    bool showAccountActions = false,
    bool showAllPacksToggle = false,
    VoidCallback? onToggleAllPacks,
  }) {
    final state = widget.director.state;
    final navClear = HomeNavBar.fightOverhang(context) + GameTheme.primaryTouch;
    return ListView(
      padding: ShellLayout.listPadding.copyWith(
        bottom: ShellLayout.listPadding.bottom + navClear,
      ),
      children: [
        if (showAllPacksToggle && onToggleAllPacks != null)
          ShellLayout.sheetLink(
            label: 'Show picks only',
            onTap: onToggleAllPacks,
          ),
        ShellLayout.hint(hint, maxLines: 2),
        ShellLayout.gap(4),
        MenuChrome.fold(
          title: 'How the shop works',
          initiallyExpanded: false,
          children: [
            ShellLayout.hint(
              ShopDock.conveniencePolicyBody(
                showEssence: MenuTabs.showCamp(state),
                layout: state.homeLayout,
                playListed: ShopStore.productsReady
                    ? {
                        for (final item in ShopCatalog.offered)
                          if (ShopStore.storeLists(item.id)) item.id,
                      }
                    : null,
              ),
              maxLines: 8,
            ),
          ],
        ),
        if (featured != null) ...[
          ShellLayout.gap(6),
          MenuChrome.sectionLabelScoped('FEATURED', scope: MenuScope.today),
          ShellLayout.gap(4),
          Text(
            ShopHubOffer.countdownLine(state),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GameTheme.hint(color: GameTheme.torchHot),
          ),
          ShellLayout.gap(6),
          _ShopRow(
            item: featured,
            owned: ShopBilling.isOwned(state, featured),
            priceLabel: _priceLabel(featured),
            available:
                _priceReady(featured) ||
                ShopCatalog.shelfAlwaysIds.contains(featured.id),
            cinderPouchDoubled: state.metaDepth.cinderPouchDoubled,
            compact: false,
            featuredPrimary: true,
            titleOverride: ShopHubOffer.featuredTitle(featured),
            layout: state.homeLayout,
            onBuy: () => _buy(featured),
          ),
          ShellLayout.blockGapWidget(),
        ],
        if (storeLine.isNotEmpty &&
            !(ShopDock.isWaitingLine(storeLine) &&
                ShopDock.goldenTestPriceLabel.isNotEmpty)) ...[
          ShellLayout.gap(4),
          if (ShopDock.isWaitingLine(storeLine)) ...[
            // One compact row, not a full-width RETRY above the products
            // (audit F026). Products below show "—" until Play answers.
            DecoratedBox(
              key: ShopDock.billingBannerKey,
              decoration: MenuChrome.listCard(inset: true),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 2, 2, 2),
                child: Row(
                  children: [
                    if (!ShopStore.productsReady &&
                        ShopBilling.billingReady) ...[
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(child: ShellLayout.hint(storeLine, maxLines: 2)),
                    GameButton(
                      label: 'RETRY',
                      style: GameButtonStyle.ghost,
                      dense: true,
                      expanded: false,
                      onPressed: _refresh,
                    ),
                  ],
                ),
              ),
            ),
          ] else
            ShellLayout.hint(storeLine, maxLines: 2),
          const SizedBox(height: 10),
        ],
        ...() {
          final catalog = _catalogItems(items, featured);
          return [
            for (var i = 0; i < catalog.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              _ShopRow(
                item: catalog[i],
                owned: ShopBilling.isOwned(state, catalog[i]),
                priceLabel: _priceLabel(catalog[i]),
                available: _priceReady(catalog[i]),
                cinderPouchDoubled: state.metaDepth.cinderPouchDoubled,
                compact:
                    catalog[i].kind == ShopOfferKind.permScroll &&
                    catalog[i].permMask != AdBoost.permAll,
                layout: state.homeLayout,
                onBuy: () => _buy(catalog[i]),
              ),
            ],
          ];
        }(),
        if (showAccountActions) ...[
          ShellLayout.blockGapWidget(),
          ShellLayout.secondaryActionRow(
            children: [
              GameButton(
                label: 'RESTORE',
                style: GameButtonStyle.grey,
                dense: true,
                onPressed: widget.director.restoreShopPurchases,
              ),
              GameButton(
                label: 'REDEEM CODE',
                style: GameButtonStyle.grey,
                dense: true,
                onPressed: () =>
                    showRedeemCouponDialog(context, widget.director),
              ),
            ],
          ),
        ],
      ],
    );
  }

  List<ShopCatalogItem> _catalogItems(
    List<ShopCatalogItem> items,
    ShopCatalogItem? featured,
  ) {
    if (featured == null) return items;
    return items.where((i) => i.id != featured.id).toList(growable: false);
  }
}

class _ShopRow extends StatelessWidget {
  const _ShopRow({
    required this.item,
    required this.owned,
    required this.priceLabel,
    required this.available,
    required this.onBuy,
    this.compact = false,
    this.titleOverride,
    this.featuredPrimary = false,
    this.layout = HomeLayout.classic,
    this.cinderPouchDoubled = false,
  });

  final ShopCatalogItem item;
  final bool owned;
  final String priceLabel;
  final bool available;
  final VoidCallback? onBuy;
  final bool compact;
  final String? titleOverride;
  final bool featuredPrimary;
  final HomeLayout layout;
  final bool cinderPouchDoubled;

  static String? assetFor(ShopCatalogItem item) {
    if (item.permMask == AdBoost.permAll) return UiIcon.star;
    if (item.kind == ShopOfferKind.adFree) return UiIcon.heart;
    if (item.kind == ShopOfferKind.vipPass) return UiIcon.star;
    if (item.kind == ShopOfferKind.longAway) return UiIcon.campfire;
    if (item.kind == ShopOfferKind.starterPack) return UiIcon.chest;
    if (item.kind == ShopOfferKind.monthPass) return UiIcon.tome;
    if (item.kind == ShopOfferKind.supporterQol) return UiIcon.trophy;
    if (item.kind == ShopOfferKind.boostHours) return UiIcon.flask;
    if (item.kind == ShopOfferKind.cinders) return UiIcon.gold;
    if (item.kind == ShopOfferKind.seasonPass) return UiIcon.star;
    return switch (item.permMask) {
      AdBoost.permAtk => UiIcon.sword,
      AdBoost.permGold => UiIcon.gold,
      AdBoost.permXp => UiIcon.tome,
      AdBoost.permMove => UiIcon.boots,
      AdBoost.permLoot => UiIcon.chest,
      AdBoost.permSpeed => UiIcon.wand,
      AdBoost.permRest => UiIcon.campfire,
      _ => null,
    };
  }

  static String shortTitle(ShopCatalogItem item) {
    const prefix = 'Forever Scroll of ';
    if (item.name.startsWith(prefix)) {
      return 'Forever ${item.name.substring(prefix.length)}';
    }
    return item.name;
  }

  static String tag(ShopCatalogItem item, {bool cinderPouchDoubled = false}) {
    return switch (item.kind) {
      ShopOfferKind.boostHours =>
        '+${item.boostHours}h${item.oneTime ? ' · once' : ''}',
      ShopOfferKind.adFree => 'permanent',
      ShopOfferKind.vipPass => 'not for sale yet',
      ShopOfferKind.longAway => 'offline · 16h cave · 24h chest',
      ShopOfferKind.starterPack => '48h after first boss · once',
      ShopOfferKind.monthPass => '30 days · no auto-renew',
      ShopOfferKind.supporterQol =>
        '+${item.bagSlots} bag · +${item.boostHours}h · once',
      ShopOfferKind.cinders =>
        cinderPouchDoubled ? '8 Cinders' : 'First buy ×2 (16)',
      ShopOfferKind.seasonPass => 'combat · offline · month bonus',
      ShopOfferKind.permScroll =>
        item.permMask == AdBoost.permAll
            ? 'permanent · all seven · cheaper than each'
            : '${_permEffect(item.permMask)} · permanent',
    };
  }

  static void _showPackDetails(
    BuildContext context,
    String title,
    String body,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: GameTheme.sheet,
        title: Text(title, style: GameTheme.section(color: GameTheme.torchHot)),
        content: SingleChildScrollView(
          child: Text(
            body,
            style: GameTheme.hint(color: GameTheme.parchmentDim),
          ),
        ),
        actions: [
          GameButton(
            label: 'CLOSE',
            style: GameButtonStyle.grey,
            expanded: false,
            dense: true,
            onPressed: () => Navigator.of(ctx).pop(),
          ),
        ],
      ),
    );
  }

  static String _permEffect(int mask) => switch (mask) {
    AdBoost.permAtk => '+${AdBoost.attackPercent}% ATK',
    AdBoost.permGold => '×${AdBoost.goldMul} gold',
    AdBoost.permXp => '+${AdBoost.xpPercent}% XP',
    AdBoost.permMove => '+${AdBoost.movePercent}% walk',
    AdBoost.permLoot => '+${AdBoost.lootFindPercent}% find',
    AdBoost.permSpeed => '+${AdBoost.speedPercent}% haste',
    AdBoost.permRest => 'Welcome Back ×${AdBoost.awayGoldMul}',
    _ => 'always on',
  };

  @override
  Widget build(BuildContext context) {
    final mark = assetFor(item);
    final highlighted = featuredPrimary || RemoteTune.highlights(item);
    final canBuy = !owned && available && onBuy != null;
    final buyLabel = owned
        ? 'OWNED'
        : available
        ? (featuredPrimary ? 'BUY NOW' : 'BUY')
        : 'UNAVAILABLE';
    final cardTitle = titleOverride ?? shortTitle(item);
    final detailBody = NavCopy.playerText(item.description, layout);
    final semanticsLabel = owned
        ? '$cardTitle · owned'
        : '$cardTitle · $priceLabel · $detailBody';
    final useShelfBullets = !compact && item.shelfBullets.isNotEmpty && !owned;
    return Semantics(
      button: canBuy || owned,
      label: semanticsLabel,
      child: Container(
        padding: EdgeInsets.all(compact ? 8 : 10),
        decoration: MenuChrome.listCard(selected: owned || highlighted),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (mark != null) ...[
                  GameIcon.asset(
                    mark,
                    size: ShellLayout.shellIconSize + 2,
                    color: owned ? GameTheme.torchHot : null,
                  ),
                  const SizedBox(width: GameTheme.clusterGap),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        titleOverride ?? shortTitle(item),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GameTheme.readable(color: GameTheme.torchHot),
                      ),
                      // No lone "—" when Play has no price (polish7 P058).
                      if (owned || priceLabel != ShopDock.noPrice)
                        Text(
                          priceLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GameTheme.section(
                            color: GameTheme.parchmentDim,
                          ),
                        ),
                    ],
                  ),
                ),
                if (useShelfBullets)
                  GameButton(
                    label: 'INFO',
                    style: GameButtonStyle.ghost,
                    expanded: false,
                    dense: true,
                    onPressed: () =>
                        _showPackDetails(context, cardTitle, detailBody),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            if (useShelfBullets) ...[
              for (final line in item.shelfBullets)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    '• $line',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GameTheme.hint(color: GameTheme.parchmentDim),
                  ),
                ),
            ] else ...[
              Text(
                tag(item, cinderPouchDoubled: cinderPouchDoubled),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GameTheme.hint(color: GameTheme.mossLit),
              ),
              if (!compact) ...[
                const SizedBox(height: 4),
                Text(
                  detailBody,
                  style: GameTheme.hint(color: GameTheme.parchmentDim),
                ),
              ],
            ],
            const SizedBox(height: 8),
            if (featuredPrimary && canBuy)
              GameButton(
                label: buyLabel,
                style: GameButtonStyle.go,
                primary: true,
                onPressed: onBuy,
              )
            else
              Align(
                alignment: Alignment.centerRight,
                child: GameButton(
                  label: buyLabel,
                  tip: owned
                      ? 'Already on this save'
                      : available
                      ? null
                      : 'Google Play has not listed this pack',
                  style: GameButtonStyle.grey,
                  expanded: false,
                  dense: true,
                  onPressed: canBuy ? onBuy : null,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

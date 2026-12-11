import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/ad_boost.dart';
import 'package:idle_party/core/remote_tune.dart';
import 'package:idle_party/core/shop_catalog.dart';
import 'package:idle_party/core/wisp_gift.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_flags.dart';

void main() {
  tearDown(RemoteTune.reset);

  test('shipped defaults match the lantern and leave the bundle lit', () {
    expect(RemoteTune.defaultDailyCap, WispGift.releaseDailyCap);
    expect(RemoteTune.defaultFirstDelaySec * 1000, WispGift.releaseFirstDelayMs);
    expect(RemoteTune.defaultIntervalSec * 1000, WispGift.releaseIntervalMs);
    expect(RemoteTune.defaultVisibleSec * 1000, WispGift.releaseVisibleMs);
    expect(RemoteTune.wispFromRemote, isFalse);
    expect(WispGift.intervalMs, 20 * 1000);

    final bundle = ShopCatalog.byId['perm_scrolls_all']!;
    expect(bundle.permMask, AdBoost.permAll);
    expect(RemoteTune.highlights(bundle), isTrue);
    expect(RemoteTune.pin(ShopCatalog.extraPacks), ShopCatalog.extraPacks);
  });

  test('out of range and unknown shop ids stay on the shipped game', () {
    RemoteTune.apply(
      dailyCap: 0,
      firstDelaySec: 1,
      intervalSec: 99999,
      visibleSec: 2,
      shopFeaturedId: 'not_a_sku',
      fromRemote: true,
    );

    expect(RemoteTune.wispDailyCap, RemoteTune.defaultDailyCap);
    expect(RemoteTune.wispFirstDelayMs, RemoteTune.defaultFirstDelaySec * 1000);
    expect(RemoteTune.wispIntervalMs, RemoteTune.defaultIntervalSec * 1000);
    expect(RemoteTune.wispVisibleMs, RemoteTune.defaultVisibleSec * 1000);
    expect(RemoteTune.shopFeaturedId, isEmpty);
    expect(RemoteTune.wispFromRemote, isFalse);
    expect(WispGift.firstDelayMs, 20 * 1000);
  });

  test('a published lantern cap and interval replace the shipped cadence', () {
    RemoteTune.apply(intervalSec: 120, dailyCap: 3, fromRemote: true);

    expect(RemoteTune.wispFromRemote, isTrue);
    expect(RemoteTune.wispIntervalMs, 120 * 1000);
    expect(RemoteTune.wispDailyCap, 3);
    // A published number turns off the debug fast loop, so it lands.
    expect(WispGift.intervalMs, 120 * 1000);
    expect(WispGift.dailyCap, 3);
  });

  test('lantern cap and interval accept only the allowed range', () {
    RemoteTune.apply(dailyCap: 1, intervalSec: 60, fromRemote: true);
    expect(RemoteTune.wispDailyCap, 1);
    expect(RemoteTune.wispIntervalMs, 60 * 1000);

    RemoteTune.apply(dailyCap: 12, intervalSec: 3600, fromRemote: true);
    expect(RemoteTune.wispDailyCap, 12);
    expect(RemoteTune.wispIntervalMs, 3600 * 1000);

    RemoteTune.apply(dailyCap: 13, intervalSec: 59, fromRemote: true);
    expect(RemoteTune.wispDailyCap, RemoteTune.defaultDailyCap);
    expect(RemoteTune.wispIntervalMs, RemoteTune.defaultIntervalSec * 1000);
    expect(RemoteTune.wispFromRemote, isFalse);
  });

  test('the published template (8 / 480) is the shipped game', () {
    RemoteTune.apply(dailyCap: 8, intervalSec: 480, fromRemote: true);
    expect(RemoteTune.wispFromRemote, isFalse);
    expect(WispGift.dailyCap, 1000000);
  });

  test('a non-remote apply never leaves the debug fast loop', () {
    RemoteTune.apply(dailyCap: 3, intervalSec: 120);
    expect(RemoteTune.wispDailyCap, 3);
    expect(RemoteTune.wispFromRemote, isFalse);
  });

  test('feature flags default on and can turn off', () {
    expect(RemoteTune.firstClimbAutoContinue, isTrue);
    expect(RemoteTune.firstClimbPlayNow, isTrue);
    expect(RemoteTune.welcomeBackFirstReturnShort, isTrue);
    expect(RemoteTune.townEnabled, isTrue);
    expect(RemoteTune.townSquareActive(false), isTrue);
    RemoteTune.apply(firstClimbAutoContinue: false);
    expect(RemoteTune.firstClimbAutoContinue, isFalse);
    RemoteTune.reset();
    expect(RemoteTune.firstClimbAutoContinue, isTrue);
    expect(RemoteTune.townEnabled, isTrue);
    expect(RemoteTune.readBool('off', true), isFalse);
    expect(RemoteTune.readBool(1, false), isTrue);
    expect(
      RemoteTune.featureFlag('0', shippedDefault: true),
      isFalse,
    );
    expect(
      RemoteTune.featureFlag(null, shippedDefault: true),
      isTrue,
    );
  });

  test('town_enabled defaults on and can disable town square', () {
    expect(RemoteTune.defaultTownEnabled, isTrue);
    expect(RemoteTune.defaults[RemoteTune.keyTownEnabled], isTrue);
    RemoteTune.apply(townEnabled: false);
    expect(RemoteTune.townEnabled, isFalse);
    expect(RemoteTune.townSquareActive(false), isFalse);
    expect(RemoteTune.townSquareActive(true), isFalse);
    RemoteTune.reset();
    expect(RemoteTune.townEnabled, isTrue);
  });

  test('a shop id lights that row and pins it first', () {
    RemoteTune.apply(shopFeaturedId: 'supporter_qol', fromRemote: true);

    expect(RemoteTune.wispFromRemote, isFalse);
    expect(WispGift.intervalMs, 20 * 1000);
    final supporter = ShopCatalog.byId['supporter_qol']!;
    final bundle = ShopCatalog.byId['perm_scrolls_all']!;
    expect(RemoteTune.highlights(supporter), isTrue);
    expect(RemoteTune.highlights(bundle), isFalse);
    expect(RemoteTune.pin(ShopCatalog.extraPacks).first.id, 'supporter_qol');
    expect(
      RemoteTune.pin(ShopCatalog.foreverBundle).first.id,
      'perm_scrolls_all',
    );
  });

  test('lpc_heroes_enabled drives LPC in debug; release is always on', () {
    expect(RemoteTune.lpcHeroesEnabled, isFalse);
    if (kReleaseMode) {
      expect(LpcWarriorPaperdollFlags.fightEnabled, isTrue);
      expect(LpcWarriorPaperdollFlags.enabled, isTrue);
      return;
    }
    expect(LpcWarriorPaperdollFlags.fightEnabled, isFalse);
    expect(LpcWarriorPaperdollFlags.enabled, isFalse);
    RemoteTune.apply(lpcHeroesEnabled: true);
    expect(LpcWarriorPaperdollFlags.fightEnabled, isTrue);
    expect(LpcWarriorPaperdollFlags.enabled, isTrue);
    RemoteTune.reset();
    expect(LpcWarriorPaperdollFlags.fightEnabled, isFalse);
    expect(LpcWarriorPaperdollFlags.enabled, isFalse);
  });
}

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/shop_store.dart';
import 'package:idle_party/core/shop_store_io.dart' as shop_io;
import 'package:in_app_purchase/in_app_purchase.dart';

/// Clipboard import with Play Billing on. The Play replay grants a purchase,
/// and that grant queues its own save turn. Before the fix the import awaited
/// the replay inside its own save turn, so neither turn finished and every
/// later save waited forever.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const timeout = Duration(seconds: 5);

  PurchaseDetails adFreeRow(String id) => PurchaseDetails(
    purchaseID: id,
    productID: 'ad_free',
    verificationData: PurchaseVerificationData(
      localVerificationData: id,
      serverVerificationData: id,
      source: 'google_play',
    ),
    transactionDate: '0',
    status: PurchaseStatus.purchased,
  );

  tearDown(() async {
    shop_io.debugFakePastPurchases = null;
    await ShopStore.dispose();
  });

  test('import with a Play purchase does not lock the save queue', () async {
    final now = DateTime.utc(2026, 12, 7, 12);
    final device = GameLogic.createInitialState(now: now);
    final pasted = device.copyWith(gold: 4242);
    expect(device.metaDepth.adFree, isFalse);

    final director = GameDirector.preview();
    addTearDown(director.dispose);
    director.debugHoldSave(device);

    // Billing is up with nothing owed yet, as on a fresh boot.
    shop_io.debugFakePastPurchases = const [];
    await director.debugWarmupShopStore();
    expect(ShopStore.storeAvailable, isTrue);

    // Play now reports a purchase that the replay after import will grant.
    shop_io.debugFakePastPurchases = [adFreeRow('order-clip-1')];

    final ok = await director
        .importSaveJson(GameLogic.exportSaveJson(pasted))
        .timeout(timeout);
    expect(ok, isTrue);
    expect(director.state.gold, 4242);

    // The replay runs after the import turn and its grant lands.
    final deadline = DateTime.now().add(timeout);
    while (!director.state.metaDepth.grantedShopPurchaseIds.contains(
      'order-clip-1',
    )) {
      if (DateTime.now().isAfter(deadline)) {
        fail('the replayed Play grant never saved');
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(director.state.metaDepth.adFree, isTrue);

    // A later save is not stuck behind the import.
    final flushed = await director.flushLifecycleWallet().timeout(timeout);
    expect(flushed, isTrue);
  });
}

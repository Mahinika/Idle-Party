import 'package:flutter/foundation.dart';

import 'crash_report.dart';

import 'shop_store_stub.dart' if (dart.library.io) 'shop_store_io.dart' as impl;

/// Play Billing facade for bottom-tab SHOP.
///
/// No-op on web / tests / when Billing is unavailable (sideload).
abstract final class ShopStore {
  static bool get storeAvailable => impl.storeAvailable;

  static bool get productsReady => impl.productsReady;

  /// Localized Play price, or null if the SKU is not in the store response.
  static String? storePriceLabel(String productId) =>
      impl.storePriceLabel(productId);

  /// Play amount and ISO currency, or null if that SKU is not loaded.
  static ({double value, String currency})? storePrice(String productId) =>
      impl.storePrice(productId);

  /// True when Play returned this product. False while the catalog is still
  /// loading, or when this build cannot ask Play.
  static bool storeLists(String productId) => impl.storeLists(productId);

  /// Listen to [purchaseStream], query past purchases, then product details.
  /// [onGranted] finishes (and the save is flushed) before a consumable is
  /// consumed. [purchaseId] is the Play order id or purchase token.
  static Future<void> warmup({
    required Future<bool> Function({
      required String productId,
      required String purchaseId,
      required bool restored,
      bool recovered,
    })
    onGranted,
    void Function(String message)? onMessage,
  }) => impl.warmup(onGranted: onGranted, onMessage: onMessage);

  /// Start a buy sheet. Returns an error toast, or null if the sheet opened.
  /// A Billing call that throws (client disconnected, item already owned)
  /// is reported and becomes a toast instead of an uncaught error.
  static Future<String?> buy(String productId) =>
      guardStoreBuy(() => impl.buy(productId));

  static const buyFailedMessage = 'Could not open the buy sheet. Try again.';

  @visibleForTesting
  static Future<String?> guardStoreBuy(Future<String?> Function() start) async {
    try {
      return await start();
    } catch (e, st) {
      CrashReport.recordNonFatal(e, st, reason: 'shop_store:buy');
      if (kDebugMode) debugPrint('ShopStore buy failed: $e\n$st');
      return buyFailedMessage;
    }
  }

  /// Re-fetch Play product details (SHOP open / after Console activation).
  static Future<void> refreshProducts() => impl.refreshProducts();

  /// Restore non-consumables (ad-free, supporter, Long Away, starter).
  static Future<String?> restore() => impl.restore();

  /// After a clipboard import dropped pasted Play flags, ask Play again.
  /// Calls [restore] and the past-purchase query. No-op when Billing is off.
  static Future<void> replayAfterClipboardImport() =>
      impl.replayAfterClipboardImport();

  @visibleForTesting
  static int get debugClipboardRestoreCalls => impl.debugClipboardRestoreCalls;

  /// Ask Play again for a purchase whose grant could not be saved earlier
  /// in this session (it stays unacknowledged until then). No-op otherwise.
  static Future<void> retryUnsavedPurchases() => impl.retryUnsavedPurchases();

  @visibleForTesting
  static int get debugRetryUnsavedCalls => impl.debugRetryUnsavedCalls;

  static Future<void> dispose() => impl.disposeStore();
}

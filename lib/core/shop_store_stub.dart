bool storeAvailable = false;
bool productsReady = false;

String? storePriceLabel(String productId) => null;

({double value, String currency})? storePrice(String productId) => null;

bool storeLists(String productId) => false;

Future<void> warmup({
  required Future<bool> Function({
    required String productId,
    required String purchaseId,
    required bool restored,
    bool recovered,
  })
  onGranted,
  void Function(String message)? onMessage,
}) async {}

Future<String?> buy(String productId) async =>
    'Play Billing needs a Play Store install.';

Future<String?> restore() async => 'Play Billing needs a Play Store install.';

int debugClipboardRestoreCalls = 0;

Future<void> replayAfterClipboardImport() async {
  debugClipboardRestoreCalls++;
}

int debugRetryUnsavedCalls = 0;

Future<void> retryUnsavedPurchases() async {
  debugRetryUnsavedCalls++;
}

Future<void> refreshProducts() async {}

Future<void> disposeStore() async {}

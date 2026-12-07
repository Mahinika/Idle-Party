import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/shop_store_io.dart' as store;
import 'package:in_app_purchase/in_app_purchase.dart';

/// Finished purchase settles do not stay in memory (review #22).
void main() {
  test('a settled purchase leaves no tail behind', () async {
    PurchaseDetails pending(String id) => PurchaseDetails(
      purchaseID: id,
      productID: 'cinder_pouch',
      verificationData: PurchaseVerificationData(
        localVerificationData: '',
        serverVerificationData: '',
        source: 'google_play',
      ),
      transactionDate: null,
      status: PurchaseStatus.pending,
    );

    await store.debugHandlePurchases([pending('GPA.1'), pending('GPA.2')]);
    expect(store.debugSettleTailCount, 0);
  });
}

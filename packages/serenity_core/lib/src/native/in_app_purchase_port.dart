import 'package:in_app_purchase/in_app_purchase.dart';

import '../supporter/in_app_purchase_supporter_store.dart';

/// Adapter: [BillingPort] on the `in_app_purchase` plugin.
class InAppPurchasePort implements BillingPort {
  const InAppPurchasePort();
  InAppPurchase get _iap => InAppPurchase.instance;
  @override
  Future<bool> isAvailable() => _iap.isAvailable();
  @override
  Future<ProductDetailsResponse> query(Set<String> ids) =>
      _iap.queryProductDetails(ids);
  @override
  Stream<List<PurchaseDetails>> get purchases => _iap.purchaseStream;
  @override
  Future<bool> buy(PurchaseParam p) => _iap.buyNonConsumable(purchaseParam: p);
  @override
  Future<void> complete(PurchaseDetails p) => _iap.completePurchase(p);
  @override
  Future<void> restore() => _iap.restorePurchases();
}

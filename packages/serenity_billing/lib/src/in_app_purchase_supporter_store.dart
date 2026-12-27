import 'dart:async';

import 'package:flutter/services.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:serenity_core/serenity_core.dart';

import 'native/in_app_purchase_port.dart';

/// The calls [InAppPurchaseSupporterStore] makes on `in_app_purchase`.
abstract interface class BillingPort {
  Future<bool> isAvailable();
  Future<ProductDetailsResponse> query(Set<String> ids);
  Stream<List<PurchaseDetails>> get purchases;
  Future<bool> buy(PurchaseParam param);
  Future<void> complete(PurchaseDetails purchase);
  Future<void> restore();
}

/// [SupporterStore] on `in_app_purchase` (Play Billing Library, StoreKit):
/// product `<appId>.supporter`, non-consumable. Listens to the purchase
/// stream from construction, so a purchase that finished while the app was
/// closed is still acknowledged. Untested against a real store until the
/// store accounts exist (PLT-13b).
class InAppPurchaseSupporterStore implements SupporterStore {
  InAppPurchaseSupporterStore({
    required String appId,
    BillingPort port = const InAppPurchasePort(),
  }) : productId = '$appId.supporter',
       _port = port {
    _subscription = _port.purchases.listen(
      _onPurchases,
      onError: (Object e, StackTrace s) {
        Log.warn('Purchase stream error', e, s);
        _updates.add(PurchaseUpdate.failed);
      },
    );
  }

  final String productId;
  final BillingPort _port;
  final _updates = StreamController<PurchaseUpdate>.broadcast();
  late final StreamSubscription<List<PurchaseDetails>> _subscription;
  ProductDetails? _details;

  /// It sells the supporter product, even while the store is unreachable.
  @override
  bool get sellsNothing => false;

  @override
  Stream<PurchaseUpdate> get updates => _updates.stream;

  @override
  Future<Result<SupporterProduct>> loadProduct() async {
    try {
      if (!await _port.isAvailable()) {
        return const Result.error(StoreUnavailable('store not available'));
      }
      final response = await _port.query({productId});
      final error = response.error;
      if (error != null) {
        Log.warn('Product query failed: ${error.code}');
        return Result.error(StoreUnavailable(error.code));
      }
      for (final d in response.productDetails) {
        if (d.id == productId) {
          _details = d;
          return Result.ok(SupporterProduct(id: d.id, price: d.price));
        }
      }
      Log.warn('The store has no supporter product');
      return const Result.error(StoreUnavailable('product not found'));
    } on PlatformException catch (e, s) {
      Log.warn('Product query failed', e, s);
      return Result.error(StoreUnavailable(e.code), s);
    }
  }

  @override
  Future<Result<void>> buy(SupporterProduct product) async {
    final details = _details;
    if (details == null || details.id != product.id) {
      return const Result.error(StoreUnavailable('product not loaded'));
    }
    try {
      if (await _port.buy(PurchaseParam(productDetails: details))) {
        return const Result.ok(null);
      }
      return const Result.error(StoreUnavailable('purchase not started'));
    } on PlatformException catch (e, s) {
      Log.warn('Purchase failed to start', e, s);
      return Result.error(e, s);
    }
  }

  @override
  Future<Result<void>> restore() async {
    try {
      await _port.restore();
      return const Result.ok(null);
    } on PlatformException catch (e, s) {
      Log.warn('Restore failed', e, s);
      return Result.error(e, s);
    }
  }

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      if (p.productID != productId) {
        Log.info('Ignored a purchase of another product');
        continue;
      }
      if (p.pendingCompletePurchase) {
        try {
          await _port.complete(p); // acknowledges on Play
        } on PlatformException catch (e, s) {
          Log.warn('Completing a purchase failed', e, s);
        }
      }
      _updates.add(switch (p.status) {
        PurchaseStatus.pending => PurchaseUpdate.pending,
        PurchaseStatus.purchased => PurchaseUpdate.purchased,
        PurchaseStatus.restored => PurchaseUpdate.restored,
        PurchaseStatus.canceled => PurchaseUpdate.cancelled,
        PurchaseStatus.error => PurchaseUpdate.failed,
      });
    }
  }

  @override
  Future<void> dispose() async {
    await _subscription.cancel();
    await _updates.close();
  }
}

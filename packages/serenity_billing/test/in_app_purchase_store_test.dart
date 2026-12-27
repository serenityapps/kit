import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:serenity_billing/serenity_billing.dart';
import 'package:serenity_core/serenity_core.dart';

const _id = 'org.serenityapps.units.supporter';

ProductDetails _product(String id) => ProductDetails(
  id: id,
  title: 'Supporter',
  description: 'One-time',
  price: r'R$ 9,90',
  rawPrice: 9.9,
  currencyCode: 'BRL',
);

PurchaseDetails _purchase(
  PurchaseStatus status, {
  String id = _id,
  bool complete = false,
}) => PurchaseDetails(
  productID: id,
  verificationData: PurchaseVerificationData(
    localVerificationData: '',
    serverVerificationData: '',
    source: 'test',
  ),
  transactionDate: null,
  status: status,
)..pendingCompletePurchase = complete;

/// No real store: every call is scripted and recorded.
class _Port implements BillingPort {
  bool available = true;
  ProductDetailsResponse? response;
  Object? throwOnQuery;
  bool buyStarts = true;
  Object? throwOnBuy;
  Object? throwOnRestore;
  Object? throwOnComplete;
  final completed = <PurchaseDetails>[];
  final bought = <PurchaseParam>[];
  int restores = 0;
  final stream = StreamController<List<PurchaseDetails>>.broadcast();

  Future<void> close() => stream.close();

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<ProductDetailsResponse> query(Set<String> ids) async {
    if (throwOnQuery case final e?) throw e;
    return response ??
        ProductDetailsResponse(
          productDetails: [_product('other'), _product(_id)],
          notFoundIDs: const [],
        );
  }

  @override
  Stream<List<PurchaseDetails>> get purchases => stream.stream;

  @override
  Future<bool> buy(PurchaseParam param) async {
    if (throwOnBuy case final e?) throw e;
    bought.add(param);
    return buyStarts;
  }

  @override
  Future<void> complete(PurchaseDetails purchase) async {
    if (throwOnComplete case final e?) throw e;
    completed.add(purchase);
  }

  @override
  Future<void> restore() async {
    if (throwOnRestore case final e?) throw e;
    restores++;
  }
}

void main() {
  late _Port port;
  late InAppPurchaseSupporterStore store;

  setUp(() {
    port = _Port();
    store = InAppPurchaseSupporterStore(
      appId: 'org.serenityapps.units',
      port: port,
    );
  });

  tearDown(() async {
    await store.dispose();
    await port.close();
  });

  test('it sells the supporter product, even offline', () {
    expect(store.sellsNothing, isFalse);
  });

  test('product id and local price come from the store', () async {
    expect(store.productId, _id);
    final loaded = await store.loadProduct();
    final product = (loaded as Ok<SupporterProduct>).value;
    expect(product.id, _id);
    expect(product.price, r'R$ 9,90');
  });

  test('unavailable store, query error, missing product, exception', () async {
    port.available = false;
    expect(await store.loadProduct(), isA<Error<SupporterProduct>>());
    port.available = true;
    port.response = ProductDetailsResponse(
      productDetails: const [],
      notFoundIDs: const [_id],
      error: IAPError(source: 'play', code: 'offline', message: 'no network'),
    );
    final failed = await store.loadProduct() as Error<SupporterProduct>;
    expect(failed.error.toString(), contains('offline'));
    port.response = ProductDetailsResponse(
      productDetails: [_product('other')],
      notFoundIDs: const [_id],
    );
    expect(await store.loadProduct(), isA<Error<SupporterProduct>>());
    port.throwOnQuery = PlatformException(code: 'BILLING_UNAVAILABLE');
    expect(await store.loadProduct(), isA<Error<SupporterProduct>>());
  });

  test('buy needs the loaded product and starts the flow', () async {
    const product = SupporterProduct(id: _id, price: 'x');
    expect(await store.buy(product), isA<Error<void>>());
    await store.loadProduct();
    expect(
      await store.buy(const SupporterProduct(id: 'other', price: 'x')),
      isA<Error<void>>(),
    );
    expect(await store.buy(product), isA<Ok<void>>());
    expect(port.bought.single.productDetails.id, _id);
    port.buyStarts = false;
    expect(await store.buy(product), isA<Error<void>>());
    port.throwOnBuy = PlatformException(code: 'ITEM_ALREADY_OWNED');
    expect(await store.buy(product), isA<Error<void>>());
  });

  test('restore asks the store', () async {
    expect(await store.restore(), isA<Ok<void>>());
    expect(port.restores, 1);
    port.throwOnRestore = PlatformException(code: 'x');
    expect(await store.restore(), isA<Error<void>>());
  });

  test('maps every status, completes pending ones, ignores others', () async {
    final updates = <PurchaseUpdate>[];
    store.updates.listen(updates.add);
    port.stream.add([
      _purchase(PurchaseStatus.pending),
      _purchase(PurchaseStatus.purchased, complete: true),
      _purchase(PurchaseStatus.restored, complete: true),
      _purchase(PurchaseStatus.canceled),
      _purchase(PurchaseStatus.error),
      _purchase(PurchaseStatus.purchased, id: 'other.product'),
    ]);
    await pumpEventQueue();
    expect(updates, [
      PurchaseUpdate.pending,
      PurchaseUpdate.purchased,
      PurchaseUpdate.restored,
      PurchaseUpdate.cancelled,
      PurchaseUpdate.failed,
    ]);
    expect(port.completed, hasLength(2));
  });

  test('a failed acknowledgement still reports; stream errors fail', () async {
    final updates = <PurchaseUpdate>[];
    store.updates.listen(updates.add);
    port.throwOnComplete = PlatformException(code: 'x');
    port.stream.add([_purchase(PurchaseStatus.purchased, complete: true)]);
    port.stream.addError(StateError('closed'));
    await pumpEventQueue();
    expect(updates, [PurchaseUpdate.purchased, PurchaseUpdate.failed]);
  });
}

import 'dart:async';

import '../architecture/result.dart';
import '../supporter/supporter_store.dart';

/// A [SupporterStore] for tests: no store, no purchase flow. [product] is
/// what [loadProduct] gives (null = unavailable); push store answers with
/// [emit]. Calls are recorded in [calls].
class FakeSupporterStore implements SupporterStore {
  FakeSupporterStore({
    this.product = const SupporterProduct(
      id: 'org.serenityapps.test.supporter',
      price: 'US\$ 2.99',
    ),
    this.sellsNothing = false,
  });

  SupporterProduct? product;

  @override
  bool sellsNothing;

  /// When set, [buy] and [restore] fail with it.
  Exception? error;

  /// `load`, `buy`, `restore`, in call order.
  final List<String> calls = [];

  final _updates = StreamController<PurchaseUpdate>.broadcast(sync: true);

  /// Sends [update] as if the store reported it.
  void emit(PurchaseUpdate update) => _updates.add(update);

  @override
  Stream<PurchaseUpdate> get updates => _updates.stream;

  @override
  Future<Result<SupporterProduct>> loadProduct() async {
    calls.add('load');
    final p = product;
    return p == null
        ? const Result.error(StoreUnavailable('fake: no product'))
        : Result.ok(p);
  }

  @override
  Future<Result<void>> buy(SupporterProduct product) => _call('buy');

  @override
  Future<Result<void>> restore() => _call('restore');

  Future<Result<void>> _call(String name) async {
    calls.add(name);
    final e = error;
    return e == null ? const Result.ok(null) : Result.error(e);
  }

  @override
  Future<void> dispose() => _updates.close();
}

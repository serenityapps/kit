import '../architecture/result.dart';
import 'supporter_store.dart';

/// The [SupporterStore] of an app that sells no supporter purchase, and
/// core's default (kit ADR 0008). It has no product and so no price, so the
/// supporter card never shows ("never without a store price", PLATFORM
/// §7.5); it [sellsNothing], so Support and rate shows one calm "this app is
/// free" line and Rate, with no purchase row and no Restore. No store, no
/// billing library, no network.
///
/// An app that sells the purchase passes serenity_billing's
/// `InAppPurchaseSupporterStore` instead.
class NoStoreSupporterStore implements SupporterStore {
  const NoStoreSupporterStore();

  static const _none = StoreUnavailable('this app sells no supporter purchase');

  @override
  bool get sellsNothing => true;

  @override
  Future<Result<SupporterProduct>> loadProduct() async =>
      const Result.error(_none);

  @override
  Future<Result<void>> buy(SupporterProduct product) async =>
      const Result.error(_none);

  @override
  Future<Result<void>> restore() async => const Result.error(_none);

  @override
  Stream<PurchaseUpdate> get updates => const Stream.empty();

  @override
  Future<void> dispose() async {}
}

import 'package:flutter/foundation.dart';

import '../architecture/result.dart';

/// The supporter product as the store describes it (PLATFORM §7.5).
@immutable
final class SupporterProduct {
  const SupporterProduct({required this.id, required this.price});

  /// `org.serenityapps.<name>.supporter`.
  final String id;

  /// The store's localized price string ("R$ 9,90"); never hard-coded.
  final String price;
}

/// What the store reported about the supporter purchase.
enum PurchaseUpdate {
  /// Waiting for the user or the payment method (e.g. cash at a shop).
  pending,

  /// Bought just now.
  purchased,

  /// Found by a restore.
  restored,

  /// The user closed the store's sheet.
  cancelled,

  /// The store reported an error.
  failed,
}

/// The store can't be reached or has no product: the card waits and Support
/// and rate says so.
final class StoreUnavailable implements Exception {
  const StoreUnavailable(this.reason);

  final String reason;

  @override
  String toString() => 'StoreUnavailable: $reason';
}

/// The one-time, non-consumable supporter purchase. No receipt server: the
/// purchase unlocks nothing, so the device's word is enough.
abstract interface class SupporterStore {
  /// True only for a store that offers no supporter product at all (core's
  /// `NoStoreSupporterStore`): Support and rate then shows a calm "this app
  /// is free" line instead of a purchase row and Restore. A real store
  /// answers false, also while it is offline or the product isn't set up.
  bool get sellsNothing;

  /// Asks the store for the product and its local price.
  Future<Result<SupporterProduct>> loadProduct();

  /// Starts the purchase; the outcome arrives on [updates].
  Future<Result<void>> buy(SupporterProduct product);

  /// Asks for earlier purchases; each one found arrives on [updates] as
  /// [PurchaseUpdate.restored]. Finding nothing sends nothing.
  Future<Result<void>> restore();

  /// Updates about the supporter product, already acknowledged with the
  /// store where it needs that (Play cancels unacknowledged purchases).
  Stream<PurchaseUpdate> get updates;

  Future<void> dispose();
}

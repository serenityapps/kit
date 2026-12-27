import 'package:flutter/foundation.dart';

/// Whether the store's supporter product can be bought right now.
enum SupportAvailability {
  /// The store is being asked for the product and its price.
  loading,

  /// The product and its local price are known.
  available,

  /// The store can't be reached or has no product (offline, no store app,
  /// product not set up).
  unavailable,
}

/// How the last purchase or restore ended, for the line under the buttons.
enum SupportOutcome { purchased, restored, nothingToRestore, cancelled, failed }

/// What Settings → Support and rate needs from the supporter purchase:
/// the state to show and the two store actions. A [Listenable], so the
/// screen updates while the store answers. Core's supporter controller
/// implements it on a `SupporterStore` (PLT-13b); tests use a fake.
abstract interface class SupportActions implements Listenable {
  /// The app offers no supporter purchase (its store is core's
  /// `NoStoreSupporterStore`): the screen shows no purchase row and no
  /// Restore, only that the app is free, and Rate.
  bool get sellsNothing;

  SupportAvailability get availability;

  /// The store's local price string, e.g. "US$ 2.99"; set when
  /// [availability] is [SupportAvailability.available]. Never hard-coded.
  String? get price;

  /// The user owns the supporter purchase.
  bool get isSupporter;

  /// A purchase or restore is waiting for the store.
  bool get pending;

  /// How the last [support] or [restore] ended; null before either.
  SupportOutcome? get lastOutcome;

  /// Asks the store for the product again (opening the screen calls it when
  /// the product isn't available yet).
  Future<void> refresh();

  /// Starts the one-time purchase.
  Future<void> support();

  /// Asks the store for earlier purchases.
  Future<void> restore();
}

/// The supporter purchase on the app stores, opt in (kit ADR 0008):
/// [InAppPurchaseSupporterStore], a `SupporterStore` on `in_app_purchase`
/// (Play Billing Library on Android, StoreKit on iOS). Only an app that
/// sells the supporter purchase depends on this package; every other app
/// keeps core's `NoStoreSupporterStore`, so the Play Billing Library and its
/// permissions never reach it.
library;

export 'src/in_app_purchase_supporter_store.dart';

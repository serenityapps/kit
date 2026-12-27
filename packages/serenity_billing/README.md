# serenity_billing

Opt-in supporter purchase for serenityapps (PLATFORM §7.5, kit ADR 0008). Capability layer: imports core only.

- `InAppPurchaseSupporterStore`: core's `SupporterStore` on `in_app_purchase` 3.3.2 (Play Billing Library on
  Android, StoreKit on iOS). Product `<appId>.supporter`, non-consumable, the store's local price; purchases are
  completed (acknowledged on Play) as they arrive; other products are ignored. Reaches the plugin through
  `BillingPort` (`lib/src/native/in_app_purchase_port.dart`).

Only an app that sells the supporter purchase lists this package. It brings the Play Billing Library, which adds
`com.android.vending.BILLING`, `INTERNET` and `ACCESS_NETWORK_STATE` to the release manifest and pulls Google
transport libraries into the Android build; that app answers for them (data safety, `build-android` checks).
Every other app keeps core's default `NoStoreSupporterStore`: no price, so no supporter card, and no billing code.

```dart
final supporter = SupporterController(
  store: InAppPurchaseSupporterStore(appId: 'org.serenityapps.units'),
  prefs: prefs,
  clock: clock,
);
```

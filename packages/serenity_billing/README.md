# serenity_billing

Opt-in supporter purchase for serenityapps (PLATFORM §7.5, kit ADR 0008). Capability layer: imports core only.

- `InAppPurchaseSupporterStore`: core's `SupporterStore` on `in_app_purchase` 3.3.2 (Play Billing Library on
  Android, StoreKit on iOS). Product `<appId>.supporter`, non-consumable, the store's local price; purchases are
  completed (acknowledged on Play) as they arrive; other products are ignored. Reaches the plugin through
  `BillingPort` (`lib/src/native/in_app_purchase_port.dart`).

Only an app that sells the supporter purchase lists this package. It brings the Play Billing Library 9.1.0, which
adds `com.android.vending.BILLING`, `INTERNET` and `ACCESS_NETWORK_STATE` to the release manifest and pulls Google
transport, Firebase encoder and Play services modules into the Android build. The maintainer kept billing on
2026-12-27 ("Keep billing, reword text", kit ADR 0008), so the platform accounts for it once this package is in the
app's `pubspec.lock`: `serenity_tool sync` derives the three permissions into the managed manifest block,
`build-android` lets exactly those modules through under `com.android.billingclient:billing` (`policy.yaml
forbidden_native.allowed_via`), and `serenity_tool store` replaces "No data tracking" in the Play listing with a line
saying that the purchase goes through Google Play, whose billing library sends diagnostics to Google. Add it in its
own PR after the app is on a kit that has the exception (the workflow takes it only when base and head both list it).
Every other app keeps core's default `NoStoreSupporterStore`: no price, so no supporter card, and no billing code.

```dart
final supporter = SupporterController(
  store: InAppPurchaseSupporterStore(appId: 'org.serenityapps.units'),
  prefs: prefs,
  clock: clock,
);
```

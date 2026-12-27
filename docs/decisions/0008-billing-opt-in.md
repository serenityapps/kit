# 0008. The supporter purchase is an opt-in package, `serenity_billing`

Status: proposed, 2026-12-27 (kit PR; the maintainer hasn't yet chosen how apps sell the supporter purchase)

## Context
PLT-13b put `InAppPurchaseSupporterStore` and the `in_app_purchase` dependency in `serenity_core`, so every app got
them. `in_app_purchase` 3.3.2 resolves `in_app_purchase_android` 0.5.5, which brings Google Play Billing Library
9.1.0. That library adds `INTERNET`, `ACCESS_NETWORK_STATE` and `com.android.vending.BILLING` to the merged
manifest and pulls `com.google.android.datatransport`, Firebase encoders and `com.google.android.gms` artifacts into
`releaseRuntimeClasspath`. Those groups are in `policy.yaml` `forbidden_native.android`, so the shared
`build-android` checks fail (forbidden-native grep, no `INTERNET` in release), and the apps' "no data collected, no
network" promise (ANTI-FEATURES 19) no longer holds for an app that merely depends on core. PLATFORM §3.3 left this
"verify in PLT-13b"; the answer is that a forbidden group does appear.

Every way the maintainer may choose to handle the supporter purchase (no purchase at all, a donation link, store
billing in some apps, a Gradle `exclude` plus a Play test purchase per §3.3) needs billing to be something an app
opts into, not something core forces on all of them.

## Decision
- New capability package `packages/serenity_billing` (PLATFORM §1 layer 4: imports core, ui and foundation only;
  no other capability package imports it). It holds `InAppPurchaseSupporterStore`, its `BillingPort` and the
  adapter in `lib/src/native/`, and is the only kit package that depends on `in_app_purchase`.
- `serenity_core` keeps the store-agnostic parts: `SupporterStore`, `SupporterProduct`, `PurchaseUpdate`,
  `StoreUnavailable`, `SupporterController`, `SupportPromptPolicy`, `SupportPromptSlot`, the Support and rate
  screen, and `FakeSupporterStore`. It gains `NoStoreSupporterStore`, the default store of `SupporterController`:
  no product, so no price, so the card never shows (§7.5 "never without the store's price").
- `serenity_versions` lists `serenity_billing` with the other members (import-everything test). The kit lock still
  resolves `in_app_purchase` and friends, so an app that opts in gets the one blessed version.
- No change to `policy.yaml`: `forbidden_native` stays as it is (§3.3: never drop a group), and `serenity_*`
  packages need no allowlist entry. Whether the opt-in app then needs the §3.3 Gradle `exclude` or a
  `forbidden_native` decision is the maintainer's choice, made in that app's PR.

## Consequences
- An app that depends only on core resolves no `in_app_purchase*`, `json_annotation` or Play Billing Library
  (checked with `flutter pub deps` on a core-only app); its release manifest has no billing or network permission.
- An app that sells the purchase adds `serenity_billing` (same kit `ref`) and passes
  `InAppPurchaseSupporterStore(appId: …)` to `SupporterController`. It owns the billing permissions, the Data
  safety answer (Q16) and the `build-android` result for them.
- With the default store, Settings → Support and rate shows its "store isn't available" line, Rate and Restore
  (which reports a failure). A dedicated "this app sells nothing" state, if the maintainer wants one, is a later
  core change with new strings.
- Migration: `import 'package:serenity_billing/serenity_billing.dart'` for `InAppPurchaseSupporterStore` and
  `BillingPort`; `SupporterController(store: …)` is now optional.

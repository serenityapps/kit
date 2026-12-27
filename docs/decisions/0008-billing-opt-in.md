# 0008. The supporter purchase is an opt-in package, `serenity_billing`

Status: accepted, 2026-12-27. The maintainer chose to keep Play Billing and reword the store text (his words:
"Keep billing, reword text").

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
- `forbidden_native` keeps every group (§3.3: never drop a group), and `serenity_*` packages need no allowlist entry.

## Maintainer's choice (2026-12-27): keep billing, reword the text
The options were the §3.3 Gradle `exclude` (unproven: billing may not run without its transport and Play services
modules), no purchase at all, or keeping Play Billing and saying honestly what it does. The maintainer chose the last:
"Keep billing, reword text". So, for an app whose `pubspec.lock` has `serenity_billing` (the one opt-in signal;
nothing in `serenity.yaml` can disagree with it):
- **Native dependencies.** `policy.yaml forbidden_native.allowed_via` holds one narrow exception: the eleven modules
  Play Billing Library 9.1.0 pulls (`com.google.android.datatransport:transport-api`, `-backend-cct`, `-runtime`;
  `com.google.firebase:firebase-encoders`, `-json`, `-proto`; `com.google.android.gms:play-services-base`,
  `-basement`, `-location`, `-places-placereport`, `-tasks`), with `parent: com.android.billingclient:billing` and
  `requires: serenity_billing`. `build-android` (serenityapps/workflows) lets a listed module through only where
  `com.android.billingclient:billing` is above it in `releaseRuntimeClasspath`, only in such an app, and only when the
  base and the head kit both list it (base ∩ head, the counterpart of the base ∪ head lists, so a PR can't add an
  exception that judges itself). The same module anywhere else, and every other module of those groups (analytics,
  ads, measurement), still fails. `serenity_tool check` fails an entry with another parent or opt-in, no decision
  file, a whole group, or a module no forbidden group covers.
- **Permissions.** `serenity_tool sync` derives `com.android.vending.BILLING`, `INTERNET` and
  `ACCESS_NETWORK_STATE` into the managed manifest block, so the `build-android` aapt2 diff expects them; `check`
  fails while the manifest differs and when `serenity.yaml` lists one of them itself. The Dart network scan and
  `network: false` are unchanged: app and kit code still never open a connection; only Google's library does.
- **Store text.** `serenity_tool store` drops "No data tracking" from the Play listing of such an app and says
  instead that we collect no data and that the optional purchase goes through Google Play, whose billing library sends
  diagnostics to Google (en, pt-BR, es). App Store listings keep "No data tracking" (StoreKit, and Apple rejects
  naming another platform). "Purchases optional" appears only for apps that sell the purchase.
- **Build.** Gradle runs on Java 21 in `build-android` and `integration-test`: AGP 9.3's release lint crashes on
  Java 17 with `in_app_purchase_android` (`NoSuchMethodError: List.removeLast`).

## Consequences
- An app that depends only on core resolves no `in_app_purchase*`, `json_annotation` or Play Billing Library
  (checked with `flutter pub deps` on a core-only app); its release manifest has no billing or network permission.
- An app that sells the purchase adds `serenity_billing` (same kit `ref`) and passes
  `InAppPurchaseSupporterStore(appId: …)` to `SupporterController`, in its own PR after a kit bump that brings this
  exception (base ∩ head). Its Data safety answer (Q16, `docs/store-answers.md`) has to
  account for Play Billing's diagnostics.
- A billing update that pulls another module of a forbidden group fails `build-android` until a kit PR names that
  module here, with the maintainer's say-so.
- With the default store, Settings → Support and rate shows its "store isn't available" line, Rate and Restore
  (which reports a failure). A dedicated "this app sells nothing" state, if the maintainer wants one, is a later
  core change with new strings.
- Migration: `import 'package:serenity_billing/serenity_billing.dart'` for `InAppPurchaseSupporterStore` and
  `BillingPort`; `SupporterController(store: …)` is now optional.

# Changelog

One changelog for every kit package; all packages share one version.

## 0.3.0 (unreleased)

### workflows pin
- `workflows_sha` and `kit.yml` move to workflows 95c2446: build-android size, permission, exported-component and forbidden-native checks; emulator integration tests.


### Migration
- design-system (`serenity_ui` 0.2.0) and app-core (`serenity_core` 0.2.0) imported with their history into `packages/`.
- `serenity_core` now depends on `serenity_ui` by path, so the two can no longer drift apart.
- New empty members: `serenity_time`, `serenity_text`; resolution probe `serenity_versions`.
- Billing is opt in (kit ADR 0008): `InAppPurchaseSupporterStore` and `BillingPort` moved from `serenity_core` to the new `serenity_billing`; import `package:serenity_billing/serenity_billing.dart` for them. `SupporterController(store:)` is optional and defaults to `NoStoreSupporterStore`.
- Every package: Flutter 3.50.4, Dart `^3.14.0`, version 0.3.0.
- CI: `workflows_sha` (kit.yml and `policy.yaml`) moves to workflows `6b278c7`: `ci.yml` now runs `serenity_tool check` and `policy` at the root against the head and the base branch, and tests only the members `each --changed` selects on PRs (PLT-15b).

### serenity_tool
- New pure-Dart dev CLI package (PLT-4a).
- Managed `analysis_options.yaml` follows ENGINEERING §2 again: includes `package:very_good_analysis/analysis_options.yaml`, `discarded_futures` and `unawaited_futures` are errors, `public_member_api_docs` off, `**/*.g.dart` excluded. New `sync.yaml dev_dependencies: [very_good_analysis]`: `sync` adds a missing one to the app's `dev_dependencies` (sorted, `^` + the kit lock version from `serenity_versions`), `check` fails with `managed-dev-dependency` while it is missing. The generated `lib/background_entrypoints.dart` keeps its relative import with a reasoned `ignore_for_file: always_use_package_imports` (app names vary).
- `check`: platform part of PLATFORM §3.2. Flutter/SDK match, one kit SHA for every `serenity_*` dependency, app lock against the kit lock, direct and dev dependency allowlists, workflow SHAs, `dependency_overrides` against `override_exceptions`, `network: true` against `network_apps`, `network_dependency_exceptions`, forbidden packages and offline licence scan over the whole lock; kit mode at the kit root; `--base-kit` for the dual-SHA rule.
- `assets [--write]` (PLT-12a): every file under `assets/` and `testing/fixtures/` (app, or each kit member) needs an `assets/ASSETS.yaml` entry with all fields, the right SHA-256 (pure-Dart SHA-256, no `crypto` dependency) and an allowed licence (ENGINEERING §13.3; OFL-1.1 only for fonts, CC-BY-4.0 only for art; `AND`/`OR` expressions); entries must name existing files; the NOTICE "third-party assets" block must equal the generated one (`--write` rewrites it). `check` runs it too.
- Managed `l10n.yaml` is strict (PLATFORM §7.10, ENGINEERING §10, units UNT-5): `required-resource-attributes: true` (every key needs its `@key` entry), `untranslated-messages-file: build/untranslated.json`, `use-escaping: true`. Migration: a straight `'` in an ARB message must be written `''` (or use `’`); `{`/`}` that aren't placeholders must be quoted.

### serenity_test
- New dev package (PLT-11). `testGoldens`, `goldenVariants()` (light, dark, light at 2× text, high-contrast dark; optional right-to-left), `tabletVariant()`, `expectGolden`; goldens tagged `golden`.
- `loadSerenityFonts()`: bundled Roboto (Apache-2.0) as the test font, so goldens show real text and match on every Linux machine at the pinned Flutter version.
- `pumpSerenity`, `applyVariant`, `setAccessibility` (screen reader, reduce motion, bold text, high contrast); `expectAccessible` (tap targets, labels, contrast).
- `launchApp` / `relaunch(tester, advance:)`: unmount, dispose, advance `FakeClock`, re-open the key-value stores through the real `SharedPreferencesWithCache` over a file-backed `FilePreferencesPlatform`.
- `expectPrefKeyContract(key, samples:, corrupt:)`.
- `loadSerenityFonts()` also loads serenity_ui's Lucide icon font, so icons show in goldens (PLT-12a). Its Roboto files are recorded in `assets/ASSETS.yaml`.
- Screen goldens capture the whole app, overlays included (PLT-12b).
- Component goldens scroll, so a component taller than the screen at 2× text is captured whole (PLT-12h).
- Re-exports the core and time fakes; depends on the SDK's `integration_test` (adds `flutter_driver`, `webdriver`, `sync_http` and friends to the kit lock as dev-only transitives, ARC-04).
- `relaunch()` (fix): the old launch now goes inactive → hidden → paused → detached and the new one detached → resumed, so `AppLifecycleListener` no longer asserts on paused → resumed; the unmount and the new launch's first build run in forced frames (frames are off while paused/detached), so a relaunch builds fresh `State` objects instead of reusing the old launch's after resume.

### serenity_ui
- `SerenityTypography.withFontFamily`; `debugSerenityFontFamily` test hook read by `SerenityThemeData.resolve` (PLT-11).
- Goldens for the existing components: button, list tile, number field, scaffold (four variants and right-to-left; scaffold on a tablet) (PLT-11, replaces B10).
- W1 tokens (PLT-12a): colour roles `success`, `warning`, `scrim`, `gaugeTrack`, `gaugeNeedle`, `chartSeries1..4` in all four schemes (contrast-tested: text roles 4.5:1 / 7:1, graphics 3:1 / 4.5:1), `SerenityMotion` (100/200/300 ms, standard curve, `of(context, d)` gives zero when reduce motion is on), `SerenityIconSize` (20/24/32), `SerenityStroke`, `SerenityElevation` (flat, sheet), `SerenityTypography.numeric` (48/72/96, tabular figures).
- `SerenityColors`, `SerenityTypography` and `SerenityThemeData` compare by value (G13).
- `SerenityIcons`: 27 Lucide icons (lucide-static 1.96.0, ISC; Feather-derived icons MIT) as `const IconData` from a subset font `assets/fonts/lucide.ttf`; arrows and chevrons mirror in right-to-left. `tool/lucide_subset.py` regenerates font and class. Recorded in `assets/ASSETS.yaml`.
- `PressableFeedback` (PLT-12b): the one interaction layer of tappable components: ≥48 target, one semantics node (label, enabled, focusable, selected/toggled, tap and long-press actions with hints), Enter/Space activation, pressed overlay in colour alpha; `FocusRing` (3 px focus-colour ring).
- `SerenityIconButton` (PLT-12b): icon-only button with a required label (D13), tooltip bubble on long press and hover, optional toggled state shown by a filled circle as well as colour.
- `SerenityButton` draws its disabled state in muted colours instead of `Opacity` (G14) and is built on `PressableFeedback`; `SerenityApp` hides the debug banner.
- `SegmentedControl<T>` (PLT-12c): 2–3 options as segments; switches to a vertical list of `SerenityRadioRow`s when any label doesn't fit on one line at the current width and text scale (measured with `TextPainter`, `SegmentedControl.fits`). Segments are selected nodes in a mutually exclusive group; radio rows are checked/unchecked.
- `SerenityChip` (PLT-12c): toggle chip (check mark + filled background), optional × button, and a menu of `SerenityChipAction`s opened by long press or by a trailing "more" button (tap alternative), also listed as custom semantics actions for screen readers; closes on pick, tap outside or Escape. All labels are parameters. `PressableFeedback` gains `checked`, `inMutuallyExclusiveGroup` and `customActions`.
- `SerenityToast.show` (PLT-12d): bottom message with an optional action (Undo) and a close button; stays max(6 s, the platform's recommended timeout passed by the app) on an injected `Clock`, and has no timer at all while a screen reader is on (also when it turns on mid-way); announced politely without taking focus; a new toast replaces the one showing; `SerenityToastHandle.dismiss`.
- `InlineTip` (PLT-12d, D04): tip next to its control with a one-tap × (`closeLabel`); the app stores that it was closed.
- `announcePolitely(context, message)`: polite screen-reader announcement for the current view.
- Depends on `serenity_time` by path (for `Clock`).
- `BigReadout` (PLT-12e, UX-07/D29): value + unit in tabular figures (`ReadoutSize` 48/72/96), scaled down to fit; one semantics node reading `spokenValue`, never a live region; an Announce button while a screen reader is on; `AnnounceChanges.off | band | always` (`band` on app-defined band changes, `always` on values settled for `settle`), at most one announcement per 2 s with a trailing throttle that reads only the latest value; `decorate` wraps the value part.
- `CopyableValue` (PLT-12e): one-tap copy through the app's `onCopy`, then a check mark and `copiedLabel` for 2 s (injected `Clock`) and a polite announcement; `onCopy: null` disables copying; more copy forms (`MenuEntry` records) on long press or a trailing "more" button, and as screen-reader actions. The chip menu moved into a shared internal `MenuPanel`.
- `SerenitySheet.show<T>` (PLT-12f): titled bottom sheet over the scrim (max 90 % height, scrolls, max width 600), closed by ×, scrim tap, back or Escape (null result), slides up unless reduce motion is on; a named route scope for screen readers.
- `SerenityDialog.show<T>` with `SerenityDialogAction`s (PLT-12f): outcome-named buttons (one primary), × / scrim / back close with null so closing never picks an outcome; fades in unless reduce motion is on. Both run on `SerenityModalRoute`.
- `SettingsRow` (PLT-12g): `.toggle` (whole row toggles; switch shows state by thumb side and a check mark, not colour alone), `.choice` (current value + chevron; the app opens a sheet), `.link` (chevron, or external-link icon), `.value` (read-only, optionally tappable); one semantics node per row reading title, subtitle and value; the value takes at most half the row and wraps.
- `SettingsRow` at large text: when a word of the title wouldn't fit beside the value (measured with `TextPainter` at the current text scale, the value at its one-line width up to half the row), the value goes under the title instead of breaking the title mid-word ("Appearan-ce" in the 2× settings golden). Golden `settings_rows_long`; core's `settings.light-2x` updated.
- `SectionHeader` (PLT-12g): group title, a heading for screen readers.
- `SerenitySearchField` (PLT-12g): magnifier, hint (also the screen-reader label), clear button (`clearLabel`) while it has text, search action; 48 dp tall.
- `SupportCard` (PLT-12h, §7.5): presentational supporter card; every label from core (price included), equal outlined buttons of the same width with none pre-focused, no Rate button without `onRate` (iOS, CR-04), announced once politely, never takes focus.
- `EmptyState` (sentence + optional way forward) and `ErrorState` (cause + next step, a live region) (PLT-12h).
- `SerenityApp.appearance` (`SerenityAppearance.system | light | dark`, PLT-13a): Settings → Appearance overrides the system's brightness; high contrast still follows the system. `SerenityScaffold.leading` puts a widget (a Back button) before the title.
- `SerenityNumberField` free-text input (units F3 gap): `input: NumberFieldInput.free` is now the default and takes any one-line text up to 64 characters ("1,234.5", "1 1/2", "−2", a pasted "5 km") with the numeric keyboard, leaving parsing to the app (`LocaleNumberParser`); `NumberFieldInput.strict` keeps the old digits-and-one-separator filter. Autocorrect, suggestions, smart dashes and smart quotes are off in both modes. An app that relied on the old filter passes `input: NumberFieldInput.strict`.
- `sync` v1 (PLT-14b): managed whole files from the new `templates/app`, the `build.gradle.kts` SDK block, the manifest permission and component blocks (derived permissions, exported components), the MainActivity base class, the Info.plist block, `PrivacyInfo.xcprivacy` from the capability table, the Podfile with iOS compile switches, `lib/background_entrypoints.dart`; environment from `platform.yaml`; lock seeding from the kit lock. `--kit <sha>` refuses SHAs off kit main and downgrades (PLT-15b rules). Idempotent.
- `kit-ancestry`: local twin of the CI kit ancestry step.
- `store` (PLT-16f, replaces G20): length checks for Play (title 30, short 80, full 4000) and the App Store (name 2–30, subtitle 30, description 4000, keywords 100 bytes, keywords > 2 characters), title lint (no promotional words), org block from the new `templates/store`, fastlane metadata for both stores and `store/review-note.md`; `check` runs it when `store/listing.yaml` exists.
- `check`: managed files must equal what `sync` writes; a listed permission another key derives fails (ARC-12).
- `check`/`policy --base-kit`: the base run takes the version set (`platform.yaml`, lock, `workflows_sha`, templates) from the head kit, so kit bumps pass both runs; `--versions-from <dir>` does the same for a run of the base kit's own tool.
- `SerenityScaffold` Back button (units picker gap): on a route that can pop (`impliesAppBarDismissal`) and with no `leading`, the scaffold puts a `SerenityIconButton` with the right-to-left-mirrored arrow before the title, labelled `backLabel` or the nearest `SerenityBackLabel`, calling `Navigator.maybePop`. New `SerenityApp.backLabel: (context) => …` provides the label to every route. A pushed scaffold with no label and no `leading` fails an assert. Golden `scaffold_back` (four variants + right-to-left). Migration: an app on `SerenityApp` (not core's `SerenityShell`) passes `backLabel`, or its pushed screens fail the assert in tests.

### serenity_core
- `KeyValueStore` reshaped (PLT-9a): raw `get` plus setters that return `Future<Result<void>>`; the typed getters are gone. `KeyValueStoreOpener` opens the three stores (`backedUp`, `deviceLocal`, `session`) on `SharedPreferencesWithCache` (shared_preferences 2.5.6). Until PLT-20, `deviceLocal` and `session` share the backed-up file under their own key prefixes; session state is cleared at cold start when its last write is over an hour old.
- `PrefKey<T>`, `PrefStore`, `Prefs` (`read` falls back and logs on missing or corrupt values, `write`, `remove`) and codecs `PrefCodec.boolean`/`integer`/`float64`/`string`, `EnumByNameCodec`, `JsonPrefCodec`. Keys are `<appKey>.v<N>.<name>` with a lowerCamelCase name.
- `PickedFile` (path, name, mime, length).
- `SupportPromptController` takes `Prefs`; its keys are now `<app>.v1.supportUsageMs`, `supportPromptShown` and `supportPromptChoice`, and its writes return `Result`.
- New test library `package:serenity_core/testing.dart`: `MemoryKeyValueStore` (moved here), `MemoryKeyValueBackend`, `memoryKeyValueStores()`, `memoryPrefs()`.
- `IdGenerator` (`uuidV4()`) and `SecureIdGenerator` (RFC 4122 v4 from `Random.secure()`, no `uuid` package).
- `package:serenity_core/testing.dart`: `SeededIdGenerator` for deterministic ids in tests.
- Depends on `serenity_time` by path and re-exports `Clock` and `SystemClock`.
- `ShareService` / `SystemShareService` (PLT-9c, share_plus 13.3.1): `shareText`, `shareFile`, `shareFiles` with `ShareFile.bytes`/`.path`, an optional iPad `origin`, returning `Result<ShareOutcome>`.
- `ClipboardService` / `SystemClipboardService`: write-only `copy(text, {sensitive})`. The `sensitive` flag goes to the `serenityapps/clipboard` channel; until core's native handler lands (PLT-20) it falls back to a plain copy and logs that.
- `SafeLauncher` (url_launcher 6.3.3, external app only): `https`/`market`/`mailto` by default, `http`/`tel`/`sms`/`geo` only when a call allows them, every other scheme refused; `tel:`/`sms:` service codes refused; untrusted links need a confirm callback unless `confirmed: true`. Refusals are `LinkRefused(LinkRefusal)`; `SafeLauncher.check` and `isServiceCode` let a screen pick Open or Copy only.
- `testing.dart`: `FakeShareService`, `FakeClipboardService`, `FakeUrlLauncherPort`.
- Settings shell (PLT-13a, replaces B2): `SettingsScreen` (app sections first, then core's rows Appearance, Haptics only when `Haptics.available`, Support and rate, Help and about; at most 8 app rows, asserted in debug; `SettingsScreen.route`), `ShellServices`, `SettingsSection`, `SerenityShell` (root `SerenityApp` following `AppearanceSettings`, with core's and the widgets localizations), `SettingsButton` (the labelled gear), `AppearanceSettings` (`<app>.v1.appearance`), `AboutInfo` (version from `--dart-define=SERENITY_VERSION`), `HelpTip`.
- Shell screens: `SupportAndRateScreen` ("Support · <price> once" from the store's price, "Rate on Google Play" (Play app, then web) or "Rate on the App Store" (review page; hidden until the app has an App Store id), "Restore purchase", outcome line) on the new `SupportActions` interface (`SupportAvailability`, `SupportOutcome`; PLT-13b implements it); `HelpAndAboutScreen` (Help and tips, version, "This app collects no data", Apache 2.0, source code, Open-source licences, Privacy, Diagnostics); `TipsScreen`; `PrivacyScreen`; `LicencesScreen` (`ThirdPartyAsset` credits from `assets/third_party_assets.json`, then every `LicenseRegistry` package with its text; `LicenceSources`); `DiagnosticsScreen` (the in-memory `Log` buffer and a Copy button; nothing collected or sent); `ShellPage` (Back button), `ShellParagraph`, `pushShellPage`.
- `CoreLocalizations`: core's shared strings in en, pt (Brazilian) and es (Latin American), from `l10n/core_*.arb` with descriptions; generated by `tool/gen_l10n.sh` into `lib/src/l10n/` and committed. Depends on `flutter_localizations` (SDK) and `intl`.
- `testing.dart`: `FakeSupportActions`.
- Supporter purchase and card (PLT-13b, replaces B3): `SupporterStore` (`loadProduct`, `buy`, `restore`, `updates`; `SupporterProduct`, `PurchaseUpdate`, `StoreUnavailable`) and `InAppPurchaseSupporterStore` (in_app_purchase 3.3.2: product `<appId>.supporter`, non-consumable, the store's local price, purchases completed (acknowledged on Play) as they arrive, other products ignored; untested against a real store until the store accounts exist) over a thin `BillingPort`; `SupporterController` (`SupportActions` for Support and rate and the card; supporter remembered in backed-up `<app>.v1.supporter`; a restore that finds nothing reports it after 5 s); `SupportPromptPolicy` (§7.5: ≥10 min total use, ≥3rd session, ≥2 distinct days, never the install day, never to supporters, never without the store's price, `cardEnabled: false` for `supporter.card: false`; `markShown` retires the card as "No thanks", so it shows in one session only); `SupportPromptSlot` (the app's slot and `isIdle`; `SupportCard` with "Support · <price> once", "Rate on Google Play" on Android only (CR-04), "No thanks"); `openStoreRating`, `ratesOnAppStore`. `UsageTracker` now counts sessions (cold start, or back after 30 min in the background) and use for the policy.
- `SupportPromptSlot` asks for the store's price the first time the policy allows the card, not only when the slot is first built: on a cold start the launch's session is counted after the first build, so the price was never asked for in that visit and the card couldn't show. Asked once per visit, in a microtask (the check can run during a build).
- Removed `SupportNotice`, `SupportNoticeStrings` and `SupportPromptController` (the old once-ever notice with its "I don't want to support" button, ANTI-FEATURES 10); `SupportChoice` is now `support | rate | declined`. Pref keys `supportUsageMs`, `supportPromptShown` and `supportPromptChoice` keep their names.
- `testing.dart`: `FakeSupporterStore`.
- `UsageTracker.checkpoint()` no longer drops the time its write takes: timing restarts at the instant the recorded stretch ends, not after the write lands. A checkpoint still pending when the app went to the background no longer restarts timing there (that counted background time and hid the next session); in the background a checkpoint only waits for earlier writes.
- Adds in_app_purchase 3.3.2 with in_app_purchase_android 0.5.5 (Play Billing Library `com.android.billingclient:billing:9.1.0`), in_app_purchase_storekit 0.4.17+1, in_app_purchase_platform_interface 1.4.1 and json_annotation 4.12.0 to the lock (BSD-3, flutter.dev / google.dev).
- `SerenityShell` passes `backLabel: CoreLocalizations.back` to `SerenityApp`, so every pushed `SerenityScaffold` gets a localized Back button.
- Billing out of core (kit ADR 0008): `InAppPurchaseSupporterStore`, `BillingPort` and the `in_app_purchase` dependency moved to `serenity_billing`, so an app on core alone resolves no `in_app_purchase*`, `json_annotation` or Play Billing Library (no `BILLING`/`INTERNET` permission, no Google transport libraries). New `NoStoreSupporterStore` (no product, so no price and no card, §7.5) is the default store of `SupporterController`.
- Calm Support and rate for an app that sells nothing (PLATFORM §7.5): new `SupporterStore.sellsNothing` and `SupportActions.sellsNothing` (true only for `NoStoreSupporterStore`; real stores, also offline, answer false). The screen then shows one line, `supportFreeApp` ("This app is free, with no ads and no tracking.", en/pt/es), and Rate where it applies; no purchase row, no "store isn't available" line, no Restore, and no store call. `SupporterController` reports such a store as unavailable without asking it. `FakeSupporterStore` and `FakeSupportActions` take `sellsNothing` (default false). Implementers of `SupporterStore` must add the getter.

### serenity_billing
- New capability package (kit ADR 0008): `InAppPurchaseSupporterStore` over `BillingPort` on in_app_purchase 3.3.2 (moved unchanged from core). Only apps that sell the supporter purchase depend on it.
- `InAppPurchaseSupporterStore.sellsNothing` is false.

### serenity_text
- `LocaleNumberParser`: forgiving, locale-aware number entry (grouping and decimal per locale, spaces, apostrophes,
  Unicode minus, fractions "3/4", "1 1/2", "½", exponents) returning `NumberOk(value, readAs, ignoredSuffix)` or
  `NumberInvalid(reason)`; "1,000" in en now reads 1000 (units read it as 1), "5 km" reads 5 with suffix "km".
- `SignificantFormatter` + `DigitPrecision` (auto: up to 10 significant digits, scientific below 1e-6 and from 1e15;
  fixed: n decimals), `foldForSearch`, `stableHash` (FNV-1a 64), `RegionDefaults` (first weekday, measurement,
  paper, distance, volume; CLDR 48).

### serenity_time
- `Clock` (`now`, `stopwatch`, `timer`, `periodic`) and `SystemClock`, the only place that calls `DateTime.now()`, `Stopwatch()`, `Timer()` and `Timer.periodic()`.
- `package:serenity_time/testing.dart`: `FakeClock`; `elapse(Duration)` moves wall time, its stopwatches and its pending timers together. Pure Dart, no `fake_async` (foundation packages may only depend on `intl`, `timezone`, `meta`).
- `policy` (PLT-4b): layer rules incl. layer 3.5, Material/Cupertino imports, network APIs and `banned_entry_points`, time sources outside `SystemClock`, literal pref keys and `PrefKey` names, `lib/src/native/` ports (20 lines, no branches) and no coverage-ignore comments, public type name clashes with `package:flutter/widgets.dart` and across kit libraries, and the import-everything test.
- `each [--changed [--base <ref>]] [--list] <cmd>` (PLT-4c): runs a command in every workspace member; `--changed` picks members whose files changed since the merge base, or that depend on one through `path:` dependencies.

### serenity_versions
- `test/import_everything_test.dart` imports every kit library plus `package:flutter/widgets.dart`; dev dependencies on every member for it.
- `ScreenAwake` / `WakelockScreenAwake` (PLT-9d, on core's `serenityapps/screen` channel; native handlers in PLT-20, no wakelock_plus because it pulls `http`): `keepOnWhile(ValueListenable<bool>)` returns a hold; the screen stays on while any undisposed hold is active.
- `Haptics` / `SystemHaptics`: `selection`, `success`, `warning`, `error`, `tick` on Flutter's `HapticFeedback`; silent unless the app's `haptics` flag (`available`) is set and the user's switch (`<app>.v1.haptics`, on by default) is on.
- `LiveSource` and `LiveSourceLifecycle`: runs a source only while wanted and in the foreground; stops on `paused`/`hidden`/`detached`, restarts on `resumed`, ignores `inactive`, debounces changes (300 ms default) on an injected timer.
- `testing.dart`: `FakeHaptics`, `FakeScreenAwake`, `FakeLiveSource`.

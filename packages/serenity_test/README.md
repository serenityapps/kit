# serenity_test

Test harness for serenityapps apps and the kit. **Dev dependency only.** See `roadmap/specs/PLATFORM.md` §2.3.

- **Goldens:** `testGoldens(description, build, file: …)` defines one test per variant and compares with
  `goldens/<file>.<variant>.png`. `goldenVariants()` gives the four required variants (light, dark, light at 2×
  text, high-contrast dark; `rtl: true` adds right-to-left), `tabletVariant()` the one tablet size. Tagged `golden`.
- **Fonts:** goldens draw text in a bundled copy of Roboto (Apache-2.0, `assets/fonts/`), loaded by
  `loadSerenityFonts()` in `setUpAll` (`testGoldens` registers it). It sets `debugSerenityFontFamily`, so every
  `serenity_ui` style uses it. Apps ship the system font; Roboto exists only in tests, so images are identical on every
  Linux machine at the pinned Flutter version. Goldens are generated and compared on Linux only.
- **Pump:** `pumpSerenity(tester, widget, variant:, locale:)` pumps a real `SerenityApp` with the variant's view size,
  brightness, high contrast and text scale (reset when the test ends); `applyVariant` and `setAccessibility`
  (`screenReader`, `reduceMotion`, …) set them alone.
- **Accessibility:** `expectAccessible(tester)`: Android and iOS tap targets, labelled tap targets, text contrast.
- **Word-safe text:** `expectWordSafe(tester, widget, textScale: 2, width: 320, locale:)` pumps at that text scale on a
  phone that wide (act on it with `act:`) and calls `expectNoBrokenWords(tester, within:)`, which fails when a line of
  text breaks inside a word, text is cut or overflows its box, or a layout overflowed. Run it once per shipped locale.
- **Relaunch:** `launchApp(tester, compose)` then `relaunch(tester, advance:)` kills and restarts the app: paused,
  unmount, disposers, `FakeClock` advanced, stores re-opened through the real `KeyValueStoreOpener` and
  `SharedPreferencesWithCache` from a JSON file in the test's temp directory (`FilePreferencesPlatform`).
- **Pref keys:** `expectPrefKeyContract(key, samples:, corrupt:)`.
- **Fakes:** re-exports `package:serenity_core/testing.dart` and `package:serenity_time/testing.dart`.
- Depends on the SDK's `integration_test`, so apps' integration tests resolve from the kit lock.

Still to come: database re-open in `relaunch` (with `serenity_db`), `FakeSupporterStore` and the other fakes PLATFORM
§2.3 lists as their packages land.

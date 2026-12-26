# Changelog

One changelog for every kit package; all packages share one version.

## 0.3.0 (unreleased)

### Migration
- design-system (`serenity_ui` 0.2.0) and app-core (`serenity_core` 0.2.0) imported with their history into `packages/`.
- `serenity_core` now depends on `serenity_ui` by path, so the two can no longer drift apart.
- New empty members: `serenity_time`, `serenity_text`; resolution probe `serenity_versions`.
- Every package: Flutter 3.50.4, Dart `^3.14.0`, version 0.3.0.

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

### serenity_core
- `IdGenerator` (`uuidV4()`) and `SecureIdGenerator` (RFC 4122 v4 from `Random.secure()`, no `uuid` package).
- `package:serenity_core/testing.dart`: `SeededIdGenerator` for deterministic ids in tests.
- Depends on `serenity_time` by path and re-exports `Clock` and `SystemClock`.

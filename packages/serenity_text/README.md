# serenity_text

Foundation layer, pure Dart (no `package:flutter`; deps `intl`, `meta`): number parsing and formatting, search
folding, stable hashing and regional defaults. Spec: `roadmap/specs/PLATFORM.md` §2.3.

| API | What it does |
| --- | --- |
| `LocaleNumberParser(locale).parse(text)` | Forgiving, locale-aware number entry: `NumberOk(value, readAs:, ignoredSuffix:)` or `NumberInvalid(reason)`. "1,000" is 1000 in en and 1 in pt; "1,5" is 1.5 everywhere; "1 1/2", "½", "−2", "1.5E-7"; "5 km" gives 5 and `ignoredSuffix` "km". `readAs` is set when a separator was read as grouping (for a "Read as 1234" hint). |
| `SignificantFormatter(locale).format(v, p:)` | `DigitPrecision.auto()` (up to 10 significant digits, trailing zeros trimmed, scientific below 1e-6 and from 1e15) or `DigitPrecision.fixed(n)`; locale marks, minus and digits. What it writes, the parser reads. |
| `foldForSearch(s)` | Lowercase, Latin diacritics removed (table-driven), whitespace collapsed. |
| `stableHash(s)` | FNV-1a 64 over UTF-8 as 16 hex digits; the only hash allowed in persisted data. |
| `RegionDefaults.of(locale)` | First weekday, measurement system, paper, distance and volume units from the locale's region (CLDR 48). |

Locales are BCP 47 strings (`"pt-BR"`, `"en_US"`), so the package stays free of Flutter's `Locale`; pass
`locale.toLanguageTag()`.

Tests: `dart test` (100% line coverage, CI-enforced).

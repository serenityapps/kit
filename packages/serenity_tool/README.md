# serenity_tool

Dev CLI for the kit and the apps. Pure Dart (no `package:flutter`); apps add it as a dev dependency at the kit SHA.

```sh
dart run serenity_tool check                       # in an app or at the kit root
dart run serenity_tool check --base-kit <dir>      # dual-SHA: also judge by the base branch's kit
dart run serenity_tool policy                      # source rules over lib/
dart run serenity_tool each -- flutter test        # kit: a command in every member
dart run serenity_tool each --changed --base origin/main --list
dart run serenity_tool sync                        # app: rewrite managed files from the kit it pins
dart run serenity_tool sync --kit <sha>            # app: move to kit <sha> (main only, no downgrade)
dart run serenity_tool kit-ancestry                # app: is the pinned kit SHA on kit main?
dart run serenity_tool store                       # app: check store/listing.yaml, write fastlane metadata
```

## `check`, platform part (roadmap `specs/PLATFORM.md` §3.2)

Finds the kit checkout through `.dart_tool/package_config.json` (or `--kit <dir>`) and reads `platform.yaml`, `policy.yaml` and `pubspec.lock` from it. In an app it fails when:

- `environment.flutter` / `environment.sdk` differ from `platform.yaml`;
- a `serenity_*` dependency isn't a git dependency on `github.com/serenityapps/kit` at a full 40-character SHA, the refs differ, or the lock resolved another SHA;
- a package in the app lock has another version or source than in the kit lock, or a third-party package isn't in the kit lock (add it to `serenity_versions` first);
- a direct or dev dependency isn't the Flutter SDK, `serenity_*` or in `policy.yaml` `app_direct_dependencies` / `app_direct_dev_dependencies` for this app;
- a `uses: serenityapps/workflows/...@<ref>` isn't `workflows_sha`;
- `dependency_overrides` (pubspec or `pubspec_overrides.yaml`) have no live `override_exceptions` entry;
- `serenity.yaml` is missing, or says `network: true` without a `network_apps` entry for the app (SEC-33);
- a `network_dependency_exceptions` package is in the lock of an app its entry doesn't list;
- a `serenity.yaml permissions.android` entry is one another key derives (for an app whose lock has `serenity_billing`, also `com.android.vending.BILLING`, `INTERNET` and `ACCESS_NETWORK_STATE`), or `ios.background_modes` repeats `audio.background` (ARC-12);
- `policy.yaml forbidden_native.allowed_via` is not the one narrow exception PLATFORM §3.3 allows: parent `com.android.billingclient:billing`, `requires: serenity_billing`, a `decision` file in the kit, and named `group:artifact` modules that a `forbidden_native.android` entry covers (never a whole group). `build-android` applies it (kit ADR 0008);
- the lock has `flutter_soloud` (through `serenity_audio`) but the root pubspec doesn't set `hooks.user_defines.flutter_soloud.no_xiph_libs: true` (`soloud-hooks`, kit ADR 0009; also at the kit root);
- a managed file differs from what `sync` writes, or can't be planned (kits with `templates/app/sync.yaml` only);
- `store/listing.yaml` (when present) breaks a `store` rule, or the files `store` writes differ;
- any package in the lock, transitives included, is a forbidden package (ENGINEERING §13.4) or has a licence outside §13.3, read offline from the fetched package's licence file (unrecognised counts as unknown, which fails).

At the kit root it checks the root and member pubspecs (environment, version = `platform`), workflow SHAs, overrides, and the forbidden-package and licence scan over the kit lock.

The app id is the pubspec `name` with `_` written as `-` (the repo name), or `--app <id>`.

**Dual-SHA (SEC-01).** `--base-kit <dir>` runs the same check again with the base kit's rules; both runs must pass, so a PR can't relax the rules that judge it. The base run judges with the base `policy.yaml` but takes the version set from the head kit: `platform.yaml`, `pubspec.lock`, `workflows_sha` and the sync templates. Those move in every kit bump, so judging them by the base would fail every bump PR; `workflows_sha` is guarded by code-owner review once gates are on (PLATFORM §7.11), not by the base run. CI runs the base kit's own tool the same way: `dart run <base-kit>/packages/serenity_tool/bin/serenity_tool.dart check --kit <base-kit> --versions-from <head-kit>`.

## `sync` (PLATFORM §3.3, §6; PLT-14b)

Writes what the kit manages in an app, from `templates/app` of the kit it pins (`.dart_tool/package_config.json`, or `--kit-dir`):

- whole files listed in `templates/app/sync.yaml files` (`app.yml` at `workflows_sha`, PR template, `analysis_options.yaml`, `l10n.yaml`, `.gitignore`, `settings.gradle.kts`, Gradle wrapper), with `%%name%%` values from `platform.yaml`/`policy.yaml` and `%%#flag%%` sections;
- `android/app/build.gradle.kts`: the `sdk` block (`compileSdk`, `ndkVersion`, `compileOptions`, `minSdk`/`targetSdk`; desugaring with `capabilities: [notify]`); the same settings outside the block are removed;
- `AndroidManifest.xml`: a `permissions` block with the effective permission set (derived per the PLATFORM §6 table, plus `com.android.vending.BILLING`, `INTERNET` and `ACCESS_NETWORK_STATE` when the app lock has `serenity_billing` (Play Billing Library 9.1.0's manifest, kit ADR 0008), plus `permissions.android`, `max_sdk` as `android:maxSdkVersion`) and `<queries>` for `audio.speech`, and a `components` block with the kit components of `audio.background`, `notify.system_changes` and `homewidget` (`sync.yaml components`) and the app's `android.components`, every one `android:exported="false"` (SEC-08); a `<uses-permission>` outside the block fails;
- the MainActivity base class (`AudioServiceActivity` with `audio.background`, else `FlutterActivity`);
- `ios/Runner/Info.plist`: an `info` block with the usage strings of `permissions.ios` (text from `l10n/app_en.arb` key `infoPlist<Key>`) and `UIBackgroundModes`;
- `ios/Runner/PrivacyInfo.xcprivacy` from `sync.yaml privacy` (`core` + each capability; never tracking, SEC-06);
- `ios/Podfile` from the template when the app has one, with the iOS compile switches (`sync.yaml ios_switches`, ARC-13); a switch without a Podfile fails;
- `lib/background_entrypoints.dart` when `notify.system_changes` or `homewidget` is set; deleted when neither is and the file is the generated one;
- per-app language and the localized app name from `serenity.yaml locales` (DELIGHT D34, PLATFORM §6 l10n; the first locale is the default; `en` or `pt-BR`): `res/xml/locales_config.xml`, `android:localeConfig="@xml/locales_config"` and `android:label="@string/app_name"` on `<application>`, `res/values[-<locale>]/strings.xml` with `app_name`, `ios/Runner/<locale>.lproj/InfoPlist.strings` with `CFBundleDisplayName`, and `CFBundleLocalizations` in the Info.plist block; the name is each `l10n/app_<locale>.arb` `appTitle`. Generated files of a locale no longer listed are deleted; a hand-written file at one of these paths fails. Each `InfoPlist.strings` must be in the Runner target's resources (a localized variant group) once; sync doesn't edit `project.pbxproj`, so until then iOS shows the Info.plist name;
- `pubspec.yaml` hooks block `hooks.user_defines.flutter_soloud.no_xiph_libs: true`, appended when the app lock has `flutter_soloud` (kit ADR 0009); an existing `hooks:` section without it fails, since sync doesn't merge into it;
- `pubspec.yaml` environment from `platform.yaml`; with `--kit <sha>`, every `serenity_*` ref moves to `<sha>`; each package of `sync.yaml dev_dependencies` (`very_good_analysis`, which the managed `analysis_options.yaml` includes) that the app doesn't list goes into `dev_dependencies` in sorted order as `^<kit lock version>` (`check` fails while one is missing);
- `pubspec.lock` seeded from the kit lock when it disagrees with it (then `flutter pub get`), so a second run after `pub get` changes nothing.

`--kit <sha>` clones the public kit (blobless, anonymous; `--kit-repo` for a mirror) and refuses a SHA that isn't kit `main` or an ancestor of it ("kit X is not on main", also for an unknown commit) and a SHA older than the app's ref ("kit X is older than this app's ref Y"). Keys sync v1 doesn't handle yet (`android.tiles`, `android.remove`, `files.*`, `backup.exclude`, `app_lock`, `ios.app_group`, `ios.time_sensitive`, `tests.android_unit`) fail when set. `PrivacyInfo.xcprivacy` must be in the Runner target's resources once (template, PLT-14a); sync doesn't edit `project.pbxproj`.

`kit-ancestry` is the local twin of the CI step: every `serenity_*` ref and `resolved-ref` is one full SHA on the kit repo, and it is on kit `main`.

## `store` (PLATFORM §7.6, §7.12; PLT-16f)

Reads `store/listing.yaml`:

```yaml
stores: [play]            # default [play, appstore]
review_line: "…"          # App Store apps: the app-specific line of the App Review note
en: {title: …, short: …, full: …, subtitle: …, keywords: "a,b,c"}   # subtitle/keywords: App Store only
pt: {…}
es: {…}                   # every serenity.yaml locale
```

and fails, writing nothing, when a field is over its limit or a title or subtitle has a promotional word ("free", "ad free", "no ads", "private", "grátis", "sem anúncios", …; case- and accent-insensitive, whole words). Limits, checked against the stores' help pages on 2026-12-26: Play title 30, short description 80, full description 4000 characters; App Store name 2–30 and subtitle 30 characters, description 4000 characters, keywords 100 **bytes** (UTF-8, so "ç" counts 2) with every keyword longer than two characters. Full descriptions are measured with the kit's org block appended (`templates/store/store.yaml`, localized: open source, the data line, ad free and, for an app whose `pubspec.lock` has `serenity_billing`, purchases optional): `org_block` for apps that sell nothing, `org_block_billing_play` and `org_block_billing` for the Play and App Store listings of a `serenity_billing` app. The data line is "No data tracking" except in the Play listing of a `serenity_billing` app, whose Play Billing Library sends diagnostics to Google: there it says that we collect no data and that the optional purchase goes through Google Play, whose billing library sends diagnostics to Google (kit ADR 0008; the maintainer kept billing on 2026-12-27). App Store listings never name Google Play.

It writes `fastlane/metadata/android/<locale>/{title,short_description,full_description}.txt` (Play locales en-US, pt-BR, es-419) and `fastlane/metadata/ios/<locale>/{name,subtitle,keywords,description}.txt` (App Store locales en-US, pt-BR, es-MX; deliver needs `metadata_path: ./fastlane/metadata/ios`), plus `store/review-note.md` from the kit template for App Store apps. `check` runs the same rules and compares the written files.

## `policy` (ENGINEERING §13.4, PLATFORM §1, §2, §2.3)

Reads the Dart under `lib/` with a small tokenizer (comments and string contents never count as code). At the kit root it covers every workspace member; in an app, the app's `lib/`.

| Rule | Fails on |
| --- | --- |
| `layer` | a kit import, export or pubspec dependency against PLATFORM §1: foundation (`serenity_time`, `serenity_text`) uses no `serenity_*`, no Flutter, only `foundation_allowlist`; ui uses foundation; core uses ui + foundation; `serenity_permissions` (3.5) uses core, ui, foundation; capability packages use those plus permissions and never each other; nothing uses `serenity_test`/`serenity_tool`/`serenity_versions`; `serenity_tool` stays pure Dart. In apps: no dev-only kit package in `lib/` |
| `material` | `package:flutter/material*` or `cupertino*` imports |
| `network` | `dart:io` socket/HTTP types (`HttpClient`, `Socket`, `WebSocket`, …) or network packages (`http`, `dio`, `web_socket_channel`, …); apps with `serenity.yaml network: true` are exempt |
| `banned-entry-point` | a `policy.yaml banned_entry_points` name: `name` anywhere, `Type.member` as written; same exemption |
| `time-source` | `Timer(`, `Timer.periodic`, `Stopwatch(`, `DateTime.now`, `DateTime.timestamp` (calls and tear-offs) outside `SystemClock` in `serenity_time` |
| `pref-key` | a string literal passed to `getInt`/`setString`/… , or a `PrefKey(` name that isn't one lowerCamelCase string literal (the file declaring `PrefKey` is exempt) |
| `native-port` | a file under `lib/src/native/` with more than 20 lines of code or a branch (`if`, `switch`, loops, `catch`, `?:`, `??`, `?.`, `&&`, `||`); a `coverage:ignore…` comment anywhere in `lib/` (the native path is the only coverage exclusion) |
| `name-clash` | a kit public type (class, mixin, enum, typedef, extension type) whose name is exported by `package:flutter/widgets.dart` or declared by another kit library (follows `export … show/hide` and `part`) |
| `import-everything` | `packages/serenity_versions/test/import_everything_test.dart` missing, or not importing every `lib/*.dart` of every member plus `package:flutter/widgets.dart` |

`--kit` and `--base-kit` work as for `check` (`banned_entry_points` and `foundation_allowlist` come from `policy.yaml`).

## `each` (kit only)

Runs a command in every workspace member, in workspace order, with `SERENITY_MEMBER` (name) and `SERENITY_MEMBER_DIR` (path from the kit root) set; every member runs, and the exit code is 1 if any failed. `--list` prints the selected members' paths instead, for shell loops.

`--changed` selects the members whose files changed since the merge base with `--base` (default `origin/main`; uncommitted and untracked files count) plus every member that depends on one of them through a `path:` dependency, main or dev, transitively. A change to the root `pubspec.yaml`, `pubspec.lock` or `platform.yaml` selects every member. CI needs the base ref fetched (`fetch-depth: 0` or a fetch of the base branch) for the merge base.

Exit codes: 0 passed, 1 problems found (or unreadable input), 64 usage error.

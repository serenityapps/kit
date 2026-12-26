# serenity_tool

Dev CLI for the kit and the apps. Pure Dart (no `package:flutter`); apps add it as a dev dependency at the kit SHA.

```sh
dart run serenity_tool check                       # in an app or at the kit root
dart run serenity_tool check --base-kit <dir>      # dual-SHA: also judge by the base branch's kit
dart run serenity_tool policy                      # source rules over lib/
dart run serenity_tool each -- flutter test        # kit: a command in every member
dart run serenity_tool each --changed --base origin/main --list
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
- any package in the lock, transitives included, is a forbidden package (ENGINEERING §13.4) or has a licence outside §13.3, read offline from the fetched package's licence file (unrecognised counts as unknown, which fails).

At the kit root it checks the root and member pubspecs (environment, version = `platform`), workflow SHAs, overrides, and the forbidden-package and licence scan over the kit lock.

The app id is the pubspec `name` with `_` written as `-` (the repo name), or `--app <id>`.

**Dual-SHA (SEC-01).** `--base-kit <dir>` runs the same check again with the base kit's rules; both runs must pass, so a PR can't relax the rules that judge it. CI can also run the base kit's own tool: `dart run <base-kit>/packages/serenity_tool/bin/serenity_tool.dart check --kit <base-kit>`.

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

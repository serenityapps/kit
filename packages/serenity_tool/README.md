# serenity_tool

Dev CLI for the kit and the apps. Pure Dart (no `package:flutter`); apps add it as a dev dependency at the kit SHA.

```sh
dart run serenity_tool check                       # in an app or at the kit root
dart run serenity_tool check --base-kit <dir>      # dual-SHA: also judge by the base branch's kit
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

Exit codes: 0 passed, 1 problems found (or unreadable input), 64 usage error.

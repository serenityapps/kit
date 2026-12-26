# Changelog

One changelog for every kit package; all packages share one version.

## 0.3.0 (unreleased)

### Migration
- design-system (`serenity_ui` 0.2.0) and app-core (`serenity_core` 0.2.0) imported with their history into `packages/`.
- `serenity_core` now depends on `serenity_ui` by path, so the two can no longer drift apart.
- New empty members: `serenity_time`, `serenity_text`; resolution probe `serenity_versions`.
- Every package: Flutter 3.50.4, Dart `^3.14.0`, version 0.3.0.

### serenity_tool
- New pure-Dart dev CLI package (PLT-4a).
- `check`: platform part of PLATFORM §3.2. Flutter/SDK match, one kit SHA for every `serenity_*` dependency, app lock against the kit lock, direct and dev dependency allowlists, workflow SHAs, `dependency_overrides` against `override_exceptions`, `network: true` against `network_apps`, `network_dependency_exceptions`, forbidden packages and offline licence scan over the whole lock; kit mode at the kit root; `--base-kit` for the dual-SHA rule.

# 0003. The kit lock file is the org's version set

Status: accepted, 2026-12-26 (roadmap `specs/PLATFORM.md`, reviewed by the maintainer)

## Context
Dart has no bill of materials. Apps that each resolve their own versions drift apart, and updates need 20 PRs that may each resolve differently.

## Decision
`kit/pubspec.lock` (one workspace resolution of every kit package plus `serenity_versions`) is the version set. `serenity_tool sync` copies its entries into each app's lock; CI uses `flutter pub get --enforce-lockfile` and `serenity_tool check` fails on any difference. Apps depend on third-party packages only through kit, except those in `policy.yaml` `app_direct_dependencies`.

## Consequences
Updating a library is one kit PR plus a kit-ref bump per app. App-only plugins must be added to `serenity_versions` first.

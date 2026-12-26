# 0001. One monorepo for shared code

Status: accepted, 2026-12-26 (roadmap `specs/PLATFORM.md`, reviewed by the maintainer)

## Context
Shared Dart/Flutter code lived in separate repos (design-system, app-core) pinned by SHA each. Units already drifted: it used serenity_ui 0.2 while app-core and the template were on 0.1, so adding app-core to units failed `pub get`. About 15 capability packages are planned.

## Decision
All shared packages live in `serenityapps/kit` as a Dart pub workspace. Siblings depend on each other by `path:`. Apps depend on `kit` by git with one `ref` for every `serenity_*` package. design-system and app-core were imported with their history and will be archived.

## Consequences
One SHA per app instead of one per shared repo; skew between shared packages can't happen; a cross-package change is one PR. Reusable workflows stay in `serenityapps/workflows`, recorded in `policy.yaml` `workflows_sha`.

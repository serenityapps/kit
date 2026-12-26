# 0006. One bootstrap for background Dart work

Status: accepted, 2026-12-26 (roadmap `specs/PLATFORM.md`, reviewed by the maintainer)

## Context
Notification actions, widget taps and system-change receivers run in a headless engine where plugins, error handlers and logging must be set up again. Doing it per app leads to missed steps.

## Decision
`BackgroundTask.run(buildDeps:, body:, timeout:)` in core is the only headless bootstrap (plugin registration, error handlers, `Log`, timeout, disposal). `serenity_tool sync` generates each app's `lib/background_entrypoints.dart`, so an app supplies only its dependencies and its write use case.

## Consequences
One tested path for all background work; apps can't forget a step.

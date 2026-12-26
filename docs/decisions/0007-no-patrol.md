# 0007. Integration tests use `integration_test`, not Patrol

Status: accepted, 2026-12-26 (roadmap `specs/PLATFORM.md`, reviewed by the maintainer)

## Context
Patrol can drive system UI, but adds a dependency and a custom runner to every app.

## Decision
Integration tests use Flutter's `integration_test`, with host-side `adb` steps, pre-granted permissions and kit's background test harness. `integration-test.yml` keeps a `runner` input so a later ADR can switch runners without a workflow change.

## Consequences
System dialogs aren't tapped in tests; flows that need them are covered by pre-granted states and maintainer device checks.

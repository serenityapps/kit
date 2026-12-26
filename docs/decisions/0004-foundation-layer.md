# 0004. Pure-Dart foundation packages

Status: accepted, 2026-12-26 (roadmap `specs/PLATFORM.md`, reviewed by the maintainer)

## Context
Clocks, number parsing, search folding and CSV are needed by many apps and by core, and are easiest to test without Flutter.

## Decision
`serenity_time` and `serenity_text` are pure Dart (no `package:flutter`) and may depend only on `policy.yaml` `foundation_allowlist` (intl, timezone, meta). Layers: foundation → ui → core → permissions (3.5) → capability packages; a package imports only layers above it, and capability packages never import each other.

## Consequences
Logic tests run on the Dart VM. A type two capability packages share lives in core.

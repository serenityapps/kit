# 0002. Every kit package shares one version

Status: accepted, 2026-12-26 (roadmap `specs/PLATFORM.md`, reviewed by the maintainer)

## Context
Independent versions per package would need a compatibility matrix that nobody maintains for 20 small apps.

## Decision
Every package in kit has the version in `platform.yaml` `platform:` (0.3.0 at migration). One changelog at the kit root, with sections per package.

## Consequences
A platform release is one kit commit. Version numbers are for humans; apps pin a commit SHA.

# 0009. `Result` lives in the foundation layer

Status: proposed, 2026-12-27 (PLT-32a); accepted when the PR that adds `SegmentClock` merges.

## Context
PLATFORM §2.3 has every kit type with `toJson` return `Result<T>` from `fromJson` ("Versioned formats"), and
`SegmentClock.restore` return `Result<SegmentClock>`. The first two such types, `ClockSnapshot` (PLT-32a) and
`Recurrence` (PLT-42), are in `serenity_time`. `Result` was in `serenity_core`, which depends on `serenity_time`, and
ADR 0004 lets a foundation package import nothing from the kit, so `serenity_time` could not name it.

## Decision
`Result`, `Ok` and `Error` move unchanged from `serenity_core/lib/src/architecture/result.dart` to
`serenity_time/lib/src/result.dart`, exported by `package:serenity_time/serenity_time.dart`. Core's old file re-exports
them, so `package:serenity_core/serenity_core.dart` and core's own relative imports keep working. The flutter/samples
credit in NOTICE follows the file.

## Consequences
No caller changes. Importing `serenity_time` now also shadows `dart:core`'s `Error`, as importing core always did.
`serenity_text` may use `Result` the same way only after ADR 0004 lets one foundation package import the other; until
then it keeps its own sealed outcome types (as `NumberParse` does).

# kit

Shared Flutter packages for serenityapps: design system, app core and device capabilities, released as one version for every app.

| Package | What it is |
| --- | --- |
| `serenity_time`, `serenity_text` | Pure-Dart foundation: clocks, the `SegmentClock` timer engine, `Result`, number parsing and formatting, search folding |
| `serenity_ui` | Design system on the widgets layer (no Material) |
| `serenity_core` | App plumbing: Result, commands, logging, settings shell, supporter card and policy (no store) |
| `serenity_audio` | Opt-in sound: one SoLoud engine (cues, loops, generated audio, tones, PCM) behind `AudioEngineFactory`, built without the Xiph codecs; applies core's `AudioSessionPolicy` through `audio_session`; cue scheduling, and the audible background session (`AudibleSession` over `audio_service`). Only apps that play sound depend on it |
| `serenity_sensors` | Orientation, gravity and heading relative to the screen's top: `OrientationSource`, `PointingAxisSelector`, `CircularSmoother`, `Hysteresis`, `TiltFilter` and fakes; `NativeOrientationSource` on the phone's own sensors (Android native code, PLT-17b; iOS follows in PLT-18) |
| `serenity_billing` | Opt-in supporter purchase on in_app_purchase (Play Billing Library, StoreKit); only apps that sell it depend on it |
| `serenity_versions` | No code: pins app-only third-party packages into the kit lock |
| `serenity_tool` | Dev CLI, pure Dart: `check` (platform rules), `policy` (source rules), `each` (per-member commands), `sync` (managed app files), `kit-ancestry` |

- `platform.yaml`: Flutter, Dart, Android and iOS versions.
- `policy.yaml`: what may ship (allowed direct dependencies, forbidden native libraries, workflows SHA).
- `pubspec.lock`: the version set every app copies.
- `templates/app/`: the files `serenity_tool sync` writes into every app, and its tables (`sync.yaml`: kit components, privacy manifest rows, iOS compile switches).
- `docs/decisions/`: why it is built this way.

Apps depend on kit by git, every `serenity_*` entry with the same `ref`:

```yaml
serenity_core:
  git: {url: https://github.com/serenityapps/kit, ref: <kit-sha>, path: packages/serenity_core}
```

Develop: `flutter pub get` at the root, then `flutter test` inside a package. Plans: `serenityapps/roadmap`, `specs/PLATFORM.md`.

Apache-2.0.

# Changelog

One changelog for every kit package; all packages share one version.

## 0.3.0 (unreleased)

### Migration
- design-system (`serenity_ui` 0.2.0) and app-core (`serenity_core` 0.2.0) imported with their history into `packages/`.
- `serenity_core` now depends on `serenity_ui` by path, so the two can no longer drift apart.
- New empty members: `serenity_time`, `serenity_text`; resolution probe `serenity_versions`.
- Every package: Flutter 3.50.4, Dart `^3.14.0`, version 0.3.0.

### serenity_core
- `KeyValueStore` reshaped (PLT-9a): raw `get` plus setters that return `Future<Result<void>>`; the typed getters are gone. `KeyValueStoreOpener` opens the three stores (`backedUp`, `deviceLocal`, `session`) on `SharedPreferencesWithCache` (shared_preferences 2.5.6). Until PLT-20, `deviceLocal` and `session` share the backed-up file under their own key prefixes; session state is cleared at cold start when its last write is over an hour old.
- `PrefKey<T>`, `PrefStore`, `Prefs` (`read` falls back and logs on missing or corrupt values, `write`, `remove`) and codecs `PrefCodec.boolean`/`integer`/`float64`/`string`, `EnumByNameCodec`, `JsonPrefCodec`. Keys are `<appKey>.v<N>.<name>` with a lowerCamelCase name.
- `PickedFile` (path, name, mime, length).
- `SupportPromptController` takes `Prefs`; its keys are now `<app>.v1.supportUsageMs`, `supportPromptShown` and `supportPromptChoice`, and its writes return `Result`.
- New test library `package:serenity_core/testing.dart`: `MemoryKeyValueStore` (moved here), `MemoryKeyValueBackend`, `memoryKeyValueStores()`, `memoryPrefs()`.

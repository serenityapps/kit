# serenity_core

Shared plumbing for every [serenityapps](https://github.com/serenityapps) app.

> Utility apps that just work. Free, open source (Apache 2.0), no ads,
> no tracking and no account.

## What's in v0.1
- `SupportPromptController`: shows the support notice once, ever, after 10 minutes of foreground use summed across sessions. Any answer retires it.
- `UsageTracker`: counts only time with the app in the foreground.
- `SupportNotice`: three equal choices (support with a one-time purchase, rate in the store, no thanks), fully accessible.
- `StoreLinks`: Play Store and App Store links. "Rate" opens the store page, because Google's in-app review guidelines forbid asking a question before the review card.
- Preferences (0.3): `KeyValueStoreOpener` opens the three stores (`backedUp`, `deviceLocal`, `session`) on `SharedPreferencesWithCache`; apps read and write typed `PrefKey`s through `Prefs` (`<app>.v<N>.<name>` keys, corrupt values fall back and are logged, writes return a `Result`). Fakes in `package:serenity_core/testing.dart`.
- Links and sharing (0.3): `SafeLauncher` (scheme allowlist, phone service codes refused, confirm step for untrusted links), `ShareService`, write-only `ClipboardService`.
- Supporter (0.3): `SupporterStore`, `SupporterController`, `SupportPromptPolicy`, `SupportPromptSlot`. Core sells nothing by itself: its default store is `NoStoreSupporterStore` (no price, so no card). The store purchase is opt in through `serenity_billing` (kit ADR 0008), so core pulls in no billing library.
- Device (0.3): `ScreenAwake`, `Haptics` (the one switch for in-app haptic feedback), `LiveSourceLifecycle` (stops a camera, mic or sensor in the background, debounced).
- Audio session (0.3): `AudioSessionPolicy` (`playback`, `mixWithOthers`, `measure`, `record`), data only: the one description of how an app shares audio with other apps. `serenity_audio` applies it; `serenity_mic` will ask for `measure` or `record`.

Nothing here sends data anywhere.

## Use it
```yaml
dependencies:
  serenity_core:
    git:
      url: https://github.com/serenityapps/app-core
      ref: <commit sha>
```

## License
Apache License 2.0. See [LICENSE](LICENSE).

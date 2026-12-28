# serenity_audio

Opt-in sound for serenityapps (roadmap `specs/PLATFORM.md` §2.3, PLT-30, PLT-31a, PLT-31b; kit ADR 0010). Capability layer: imports
core (and foundation through it) only. Users: interval-timer, focus-timer, metronome, tuner, white-noise,
voice-recorder, breathe.

- `AudioEngineFactory.init(AudioProfile)`: the one engine of the process. `SoloudAudioEngineFactory` applies the
  profile's core `AudioSessionPolicy` through `audio_session` (`AudioSessionApplier`), starts SoLoud
  (`flutter_soloud`) with 64 voices and returns an `AudioEngine`; a second `init` while one is open fails with
  `AudioEngineInUse`.
- Profiles: `cues` (low-latency output, mixes with other apps' audio), `playback` (the app's sound is the main audio;
  other media pauses), `mixWithOthers` (continuous sound over other audio). On iOS every policy activates the
  `AVAudioSession`; on Android only `playback` takes audio focus, so mixing never pauses the user's music.
- `AudioEngine`: `loadAsset` (WAV, MP3, FLAC), `loadBytes` (generated WAV, SoLoud `loadMem`), `unload`, `play`
  (`volume`, `loop`, `loopFrames` for sample-exact loop points, `fadeIn`, `protect` so the voice is never stolen),
  `playAt` (sample-accurate on the engine clock, SoLoud `playScheduled`), `tone` (sine, triangle, band-limited saw),
  `openPcmSink` (16-bit PCM pushed as it is generated), `engineTime`, `outputLatency` (engine cushion plus the
  platform's reported latency; zero if unknown), `setVolume`/`stop` with fades, `interruptions` (`shouldResume` at
  the end of an interruption), `dispose`.
- `package:serenity_audio/testing.dart`: `FakeAudioEngineFactory` and `FakeAudioEngine`, whose `engineTime` is the
  `FakeClock` stopwatch since `init` (one time source with display tests, SE-54) and which logs every start
  (`starts`, `scheduled`).

- `CueScheduler` (PLT-31a): plays a cue plan (`Cue(offset, sound, volume:)` from an anchor, read lazily, so a
  metronome's endless plan works) through `playAt`, at most `horizon` (2 s) ahead and never more than `maxPending` (24)
  scheduled voices at once, since voices that haven't started count against the engine's 64. Top-ups every `refill`
  (500 ms) on the injected `Clock`, sooner when the cap is what limits the look-ahead, so dense plans never run dry.
  `start(anchor, plan)` (also after a pause, a skip or a seek: re-plan from the clock's position), `cancelPending()`
  (voices that haven't started never sound; one already sounding rings out), `replace(plan, fromOffset:)` (same
  anchor: tempo change, extended segment). A cue read more than 50 ms late is dropped (`dropped`), never played late.
  Offsets are always computed from the anchor, so nothing drifts.
- `AudioEngine.keepAlive(on)` (PLT-31a): SoLoud's idle stop off (`setAudioDeviceIdleTimeout(null)`), so the device
  renders silence between cues and the engine clock keeps running; off restores the 500 ms idle stop (also on
  `dispose`, since SoLoud keeps the setting across `deinit`). PLATFORM §7.2 allows it only while a session with
  audible output runs, and `AudibleSession` (PLT-31b) is its only caller: it is `@internal`, so a call from an app or
  another package is an `invalid_use_of_internal_member` warning and fails `flutter analyze`.
- `AudioEngine.duckOthersDuring(d)` (PLT-31a): Android, when the profile mixes with other audio, transient may-duck
  focus for `d` (extended, never shortened, by a later call), then abandoned. A `playback` engine already holds
  focus, so nothing happens. iOS does nothing until the interval-timer INT-0 spike shows per-cue ducking keeps the
  session alive (risk R3). Interval-timer F11 passes the cue's length plus 150 ms.
- `SerenitySounds` (PLT-31a): `click`, `accent`, `sub`, `woodblock`, `beepShort`, `beepLong`, `workStart`,
  `restStart`, `finish`, `chime` as `SoundAsset`s (asset key `path`, `length`); `SerenitySounds.load(engine)` loads
  them (and frees what it loaded if one fails). 22.05 kHz mono 16-bit WAV, 144 KB in all.
- The fake engine records `keepAlive` (`keptAlive`, `keepAliveCalls`), `duckOthersDuring` (`ducks`) and `stopAll`
  (`stopAllCalls`), and sends `becomeNoisy()`.

- `AudibleSession` / `EngineAudibleSession(engine, background:, screen:, clock:)` (PLT-31b, ARC-08): the audible
  background session. `start(info, controls:, keepAlive:, keepScreenOnWhile:)` shows `MediaInfo(title, subtitle,
  playing)` on the lock screen and the media notification with the `MediaControl`s the app allows (`play`, `pause`,
  `next`, `previous`, `stop`), starts the Android `mediaPlayback` foreground service (call it while the app is
  visible), keeps the engine rendering while playing (`keepAlive`) and the screen on while the listenable is true
  (core `ScreenAwake`). `update(info)` follows the display; pausing (`playing: false`) lets the engine idle, playing
  again keeps it rendering. `events`: `play`, `pause`, `next`, `previous`, `stop` (presses), `interrupted`,
  `resumable` (from the engine's interruptions, so none on Android under a mixing profile, which takes no focus),
  `becomingNoisy` (headphones gone; each app decides to ignore, pause or stop). `stop()` releases everything and
  leaves voices to the app (a last cue rings out); `stop(fade: d)` fades every voice to silence over `d`
  (`AudioEngine.stopAll`) while the foreground service and the engine hold, so the fade is heard with the screen off.
  A second `start` while running fails with `AudibleSessionAlreadyStarted`; a media session that won't start fails
  with `BackgroundPlaybackUnavailable` and holds nothing (the app keeps the screen on itself).
- It is the only caller of `keepAlive` and of `BackgroundPlayback` (PLATFORM §7.2 in one place): both are
  `@internal`, so an app that calls them gets `invalid_use_of_internal_member` and fails `flutter analyze`.
- `AudioServiceBackgroundPlayback(channelName:, notificationIcon:, labels:)`: `BackgroundPlayback` on
  `audio_service` 0.18.19 (PLATFORM §2.2's pin). One per process, in the app's dependencies. The foreground service
  stays up while paused (`androidStopForegroundOnPause: false`), so Play from the notification or after an
  interruption never has to start a foreground service from the background (Android 12+ may refuse that); a media
  button after the session doesn't revive it (`androidResumeOnClick: false`). Buttons: Previous, Play or Pause,
  Next, Stop in that order, the first three in Android's compact view; every allowed action also answers headset and
  Bluetooth buttons. Labels (content descriptions) are the app's localized strings, English otherwise. No
  `POST_NOTIFICATIONS`: the media notification is exempt (Android 13+).
- `AudioEngine.becomingNoisy`: `audio_session`'s becoming-noisy stream merged with removals of a headphone output
  (wired, Bluetooth A2DP and LE, USB, hearing aid), one event per unplug (1 s window). The device fallback is needed
  because Android sends its `ACTION_AUDIO_BECOMING_NOISY` broadcast to `audio_session` only while the app holds audio
  focus, and the `cues` and `mixWithOthers` profiles never take it (breathe F13). It reads `AudioDeviceType`, which
  audio_session 0.2.4 marks experimental (`lib/src/noisy.dart`).
- `AudioEngine.stopAll(fade:)`: every voice, scheduled ones included, fades and stops (SoLoud `stopAll`).
- `testing.dart`: `FakeAudibleSession` (records `starts`, `updates`, `stops`; `emit` scripts every `SessionEvent`,
  `becomingNoisy` included; `keptAlive`, `screenHeld`; `startError`) and `FakeBackgroundPlayback` (`calls`, `press`).

Later items add `SpeechRenderer` (PLT-34) and `FilePlayer` (PLT-38).

### Background session

```dart
// AppDependencies (once per process):
final background = AudioServiceBackgroundPlayback(channelName: l10n.playbackChannel, labels: {
  MediaControl.play: l10n.play, MediaControl.pause: l10n.pause, MediaControl.stop: l10n.stop,
});
final session = EngineAudibleSession(engine, background: background, screen: screenAwake, clock: clock);

// breathe, on Start with sound on:
final started = await session.start(
  const MediaInfo(title: 'Box breathing · Breathe in', subtitle: '4:00 left'),
  controls: {MediaControl.pause, MediaControl.play, MediaControl.stop},
  keepAlive: true,
  keepScreenOnWhile: keepScreenOn,               // ValueListenable<bool>: setting && running-or-paused
);
if (started case Error()) { /* sounds-off path: hold ScreenAwake directly (F10) */ }
session.events.listen((e) => switch (e) {
  SessionEvent.pause || SessionEvent.interrupted || SessionEvent.becomingNoisy => pause(),
  SessionEvent.play => resume(),
  SessionEvent.stop => finish(),
  _ => null,
});
// Pause: cues.cancelPending(); await session.update(info.copyWith(playing: false));
// Finish: cues.cancelPending(); await session.stop();   white-noise Stop: await session.stop(fade: const Duration(seconds: 1));
```

The app sets `audio: {background: true}` in `serenity.yaml`; `serenity_tool sync` writes the rest (below).

```dart
final audio = SoloudAudioEngineFactory();          // in AppDependencies
switch (await audio.init(AudioProfile.cues)) {
  case Ok(value: final engine):
    final inhale = await engine.loadAsset('assets/sounds/in.wav');
    // …
  case Error(:final error):
    // AudioEngineUnavailable: show the "sound is unavailable" state
}
```

### Cue plans

```dart
final cues = CueScheduler(engine, clock: clock);   // horizon 2 s, maxPending 24, refill 500 ms
final Sound chime = …;                             // from SerenitySounds.chime.load(engine)
// breathe: a chime at every phase change, from serenity_time's SegmentClock.
CueSource plan() => [
  for (final b in segments.boundariesFrom(segments.position)) Cue(b.offset, chime),
];
segments.start();
cues.start(engine.engineTime, plan());
// Pause: segments.pause(); cues.cancelPending();   Resume: segments.resume(); cues.start(engine.engineTime, plan());
```

### Generated sounds

`tool/generate_sounds.dart` synthesises every sound from sine partials, exponential envelopes and a seeded xorshift
noise source: no recording, sample or third-party material, so they are the project's own work under Apache-2.0
(`assets/ASSETS.yaml`, NOTICE). The same input gives the same bytes; a test checks the bundled files against the
generator (one 16-bit step of slack for libm differences across platforms) and against the declared lengths.

```sh
cd packages/serenity_audio
dart run tool/generate_sounds.dart                                    # the kit set into assets/sounds/
dart run tool/generate_sounds.dart --set breathe --out <app>/assets/sounds   # breathe's in, out and hold tones
cd ../.. && dart run packages/serenity_tool/bin/serenity_tool.dart assets --write   # SHA-256s and NOTICE
```

After changing a recipe, keep the lengths in `lib/src/serenity_sounds.dart` equal to the generator's.

## App setup: `audio.background`

`serenity_tool sync` derives everything from `serenity.yaml audio: {background: true}` (PLATFORM §6):

- Android manifest block: `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, `WAKE_LOCK`; the
  `com.ryanheise.audioservice.AudioService` service (`foregroundServiceType="mediaPlayback"`) and the
  `com.ryanheise.audioservice.MediaButtonReceiver` (`MEDIA_BUTTON`), both `android:exported="false"` (SEC-08; the
  plugin's README says `true`, which only other apps binding to the browser service, such as Android Auto or playback
  resumption, would need). `audio_service`'s own manifest declares nothing.
- `MainActivity : AudioServiceActivity()` (`AudioServiceFragmentActivity` exists in 0.18.19 for when an app also
  needs a fragment activity; sync picks it once `app_lock` lands, PLT-14d).
- iOS `UIBackgroundModes: audio`.

`serenity_tool check` reports `audio-background` when `audio.background` is true and the lock has no `audio_service`,
when one of those pieces is missing, or when `lib/` constructs `AudioServiceBackgroundPlayback` while
`audio.background` is false. Play Console needs the `mediaPlayback` foreground-service declaration (maintainer, at
store setup).

`audio_service` depends on `flutter_cache_manager` (and so on `http`, `sqflite`) to download art from an http(s)
`MediaItem.artUri`. We never set art and never pass a cache manager: `artUri` and `cacheManager` are
`policy.yaml banned_entry_points`, and audio apps never declare `INTERNET`.

## Build: no Xiph codecs

`flutter_soloud` 5.6.1 compiles SoLoud from source with a Dart build hook. By default the hook also downloads
prebuilt Xiph libraries (libogg, libvorbis, opus, libFLAC) from GitHub at build time and links them. We build with
`no_xiph_libs: true` instead: nothing is downloaded, the library is smaller and fewer licences ship. Ogg, Vorbis and
Opus files then don't load; WAV, MP3 and FLAC still do (SoLoud's own dr_wav, dr_mp3, dr_flac decoders).

Hooks read `user_defines` from the root pubspec only, so the block lives in the kit's root `pubspec.yaml` and in
every app that depends on this package:

```yaml
hooks:
  user_defines:
    flutter_soloud:
      no_xiph_libs: true
```

`serenity_tool sync` writes it into an app whose `pubspec.lock` has `flutter_soloud`, and `serenity_tool check`
fails while it is missing (kit and apps).

Android: `flutter_soloud`'s Gradle module has no dependencies (the hook links only the NDK's `log`, `android` and
`mediandk`), and `audio_session` brings `androidx.media:media` and `androidx.core:core-ktx`. No module of a
`policy.yaml forbidden_native` group, so no `allowed_via` entry, and apps without this package resolve none of it.

`flutter_soloud` depends on `http` (for `loadUrl` only). `loadUrl` is a banned entry point; audio apps never declare
`INTERNET`.

iOS: `audio_session` 0.2.4 compiles its microphone code out unless `AUDIO_SESSION_MICROPHONE=1` (header default for
CocoaPods, `?? "0"` in its `Package.swift` for SwiftPM, which reads only that environment variable). We never set it:
`requestRecordPermission` and `getRecordPermission` are banned entry points, and mic permission goes through
`serenity_permissions`.

## Licence audit (PLT-30, flutter_soloud 5.6.1 and audio_session 0.2.4)

What an Android or iOS build compiles in with `no_xiph_libs: true` (from the hook's source list and the package's
`NOTICES`):

| Component | Where | Licence | ENGINEERING §13.3 | Notice in the app |
| --- | --- | --- | --- | --- |
| flutter_soloud (Dart, plugin C++) | package | MIT | allowed | its LICENSE, by Flutter |
| SoLoud engine | `src/soloud` | Zlib | allowed | registered by this package |
| Ooura FFT (inside SoLoud's FFT) | `soloud_fft.cpp` | Ooura's permission notice ("use, copy, modify and distribute … for any purpose") | **not listed** | listed in SoLoud's notice |
| FFTReal (SoLoud's FFT is based on it) | `soloud_fft.cpp` | WTFPL | **not listed** | listed in SoLoud's notice |
| vizsn speech synthesizer | `audiosource/vizsn` | WTFPL | **not listed** | listed in SoLoud's notice |
| rsynth speech, Freeverb, zx7, AY (zxssk) | SoLoud audio sources, filters | public domain | allowed (as Unlicense/CC0) | listed in SoLoud's notice |
| tedplay (TED/SID) | `audiosource/tedsid` | Unlicense | allowed | listed in SoLoud's notice |
| VIC, sfxr | SoLoud audio sources | Zlib | allowed | listed in SoLoud's notice |
| miniaudio | backend | Unlicense or MIT-0 (we take Unlicense) | allowed | registered |
| dr_wav, dr_mp3, dr_flac | decoders | Unlicense or MIT-0 | allowed | registered |
| minimp3 | `dr_mp3` base | CC0 | allowed | registered |
| signalsmith-stretch, signalsmith-linear | pitch shift, time stretch | MIT | allowed | registered (required in copies) |
| pffft | FFT | FFTPACK (BSD-style) | allowed (BSD) | registered (required in binaries) |
| Sonic | `soloud_timestretch.cpp` | Apache-2.0 | allowed | registered with the full licence text |
| audio_session | package | MIT | allowed | its LICENSE, by Flutter |
| audio_service (PLT-31b) and its audio_service_platform_interface, audio_service_web, flutter_cache_manager, sqflite, synchronized, js | packages | MIT, BSD | allowed (`check`'s licence scan) | their LICENSE files, by Flutter |

Not compiled with `no_xiph_libs`: libogg, libvorbis, opus and libFLAC (BSD-3, Xiph), and the VST3 SDK (MIT,
desktop only, opt in). The `openmpt` source is excluded by the hook.

Flutter's licence page only shows each package's `LICENSE` file, and `flutter_soloud`'s holds its own MIT text. The
notices of the bundled sources that ask for one in binaries (MIT, FFTPACK, Apache-2.0) would be missing, so
`SoloudAudioEngineFactory` registers them with `LicenseRegistry` (`lib/src/soloud_notices.dart`, copied from the
package's `NOTICES`; regenerate it with each `flutter_soloud` bump).

**Open for the maintainer:** three compiled-in parts are under licences §13.3 doesn't list: WTFPL (vizsn, FFTReal)
and Takuya Ooura's permission notice. Both are permissive (WTFPL grants everything; Ooura allows any use, including
commercial, without fee) and neither conflicts with Apache-2.0, but `check`'s licence scan can't see them (it reads
`flutter_soloud`'s MIT `LICENSE`). Kit ADR 0010 asks whether to accept them by name in §13.3 or to drop them with an
org fork of flutter_soloud (already the exit plan in PLATFORM §2.2.1).

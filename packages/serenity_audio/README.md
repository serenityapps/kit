# serenity_audio

Opt-in sound for serenityapps (roadmap `specs/PLATFORM.md` §2.3, PLT-30; kit ADR 0010). Capability layer: imports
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

Later items add `CueScheduler`, `keepAlive`, `duckOthersDuring` and `SerenitySounds` (PLT-31a), `AudibleSession`
(PLT-31b), `SpeechRenderer` (PLT-34) and `FilePlayer` (PLT-38).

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

# 0010. Sound is an opt-in package, `serenity_audio`, built without the Xiph codecs

Status: accepted, 2026-12-29 (PLT-30). The package follows roadmap `specs/PLATFORM.md` §2.2 and §2.3. The maintainer
settled the licence question below with option 1.

## Context
Six apps play sound (interval-timer, focus-timer, metronome, tuner, white-noise, voice-recorder) and breathe is next.
PLATFORM picks one engine, SoLoud through `flutter_soloud` 5.6.1, with `audio_session` 0.2.4 for the platform audio
session, and asks PLT-30 for `no_xiph_libs`, a SoLoud licence audit and a check of the iOS
`AUDIO_SESSION_MICROPHONE` switch.

Read in the 5.6.1 sources:
- The native code is compiled by a Dart build hook (`hook/build.dart`), not CMake or CocoaPods. Unless the root
  pubspec sets `hooks.user_defines.flutter_soloud.no_xiph_libs: true`, the hook downloads prebuilt Xiph libraries
  from GitHub at build time and links them. Hooks read `user_defines` from the root pubspec only: the app's, or the
  workspace root's (the kit's `flutter test` run printed "Building on Linux (x64) with Xiph libs [disabled]").
- With `no_xiph_libs`, WAV, MP3 and FLAC still decode (SoLoud's dr_wav, dr_mp3, dr_flac); Ogg, Vorbis and Opus don't.
- The Android Gradle module has no dependencies; the library links the NDK's `log`, `android` and `mediandk`.
  `audio_session` adds `androidx.media:media` 1.7.0 and `androidx.core:core-ktx` 1.13.1. Nothing from a
  `forbidden_native` group.
- `flutter_soloud` depends on `http` for `loadUrl`.
- SoLoud doesn't touch the iOS `AVAudioSession` (miniaudio context with `ma_ios_session_category_none` and no
  activation), so the app owns it.
- `audio_session` 0.2.4 already compiles its iOS microphone code out by default: `AUDIO_SESSION_MICROPHONE` is 0 in
  its header (CocoaPods) and `?? "0"` in its `Package.swift` (SwiftPM reads only the environment variable, never a
  Podfile). Without it, `getRecordPermission` and `requestRecordPermission` answer "not implemented".

## Decision
- New capability package `packages/serenity_audio`, opt in like `serenity_billing` (ADR 0008): only apps that list
  it resolve `flutter_soloud`, `audio_session` or `http`. Public API as PLATFORM §2.3 for PLT-30: `AudioEngineFactory`
  (`SoloudAudioEngineFactory`), `AudioProfile` (`cues`, `playback`, `mixWithOthers`), `AudioEngine` (`loadAsset`,
  `loadBytes`, `unload`, `play` with `loopFrames` and `protect`, `playAt`, `tone` with `ToneWaveform`,
  `openPcmSink`, `engineTime`, `outputLatency`, `setVolume`, `stop`, `interruptions` with `shouldResume`,
  `dispose`), 64 voices; fakes in `package:serenity_audio/testing.dart`. Plugins are reached through ports in
  `lib/src/native/` (≤20 lines, no branches).
- Core gains `AudioSessionPolicy` (`playback`, `mixWithOthers`, `measure`, `record`), data only, ahead of PLT-28a,
  because the engine applies it. `serenity_audio`'s `AudioSessionApplier` maps it: iOS category, options and mode
  for every policy, and the session is activated for every policy; on Android only `playback` requests audio focus
  (gain), so cues and mixed sound never pause the user's music. `notifyOthersOnDeactivation` on release.
- `no_xiph_libs: true` in the kit's root pubspec and in every app whose lock has `flutter_soloud`. `serenity_tool
  sync` appends the block (and refuses to merge into an existing `hooks:` section); `check` fails with
  `soloud-hooks` while it is missing, in the kit and in apps.
- No `forbidden_native.allowed_via` entry: nothing to allow.
- `policy.yaml banned_entry_points` gains `audio_session: [requestRecordPermission, getRecordPermission]`; mic
  permission goes through `serenity_permissions`. The managed Podfile keeps its explicit
  `AUDIO_SESSION_MICROPHONE=0` for apps without a microphone usage string; mic apps get the same default.
- `SoloudAudioEngineFactory` registers the notices of the bundled sources with `LicenseRegistry`, since Flutter only
  shows `flutter_soloud`'s own MIT `LICENSE`.

## Licence audit
The table is in `packages/serenity_audio/README.md`. Compiled in with `no_xiph_libs`: SoLoud (Zlib) with code from
other authors (public domain, Unlicense, Zlib, WTFPL, Ooura's notice), miniaudio and dr_libs (Unlicense or MIT-0),
minimp3 (CC0), signalsmith-stretch and -linear (MIT), pffft (FFTPACK, BSD-style), Sonic (Apache-2.0); plus
`flutter_soloud` and `audio_session` themselves (MIT). Left out: libogg, libvorbis, opus, libFLAC (BSD-3) and the
VST3 SDK.

## Licences §13.3 didn't list (settled: option 1)
SoLoud's FFT is based on FFTReal (WTFPL) and on Takuya Ooura's FFT ("You may use, copy, modify and distribute this
code for any purpose (include commercial use) and without fee"), and its vizsn speech synthesizer is WTFPL. All three
are compiled in (the hook builds every SoLoud audio source but openmpt). Both licences are permissive and compatible
with Apache-2.0, but §13.3 allows Apache-2.0, MIT, BSD-2/3, ISC, Zlib, Unlicense and CC0 and treats anything else as
unknown. `check` can't see them (it reads `flutter_soloud`'s MIT `LICENSE`). Options:
1. Accept WTFPL and the Ooura notice by name in ENGINEERING §13.3 for these files (no code change).
2. Fork `flutter_soloud` into the org and drop vizsn and replace the FFT (PLATFORM §2.2.1's exit plan, early).
Settled 2026-12-29: option 1. The maintainer accepted WTFPL ("Accept them", Dec 27) and the Ooura notice
("Include it", Dec 29); roadmap ENGINEERING §13.3 now names both, for SoLoud inside `serenity_audio` only.

## Consequences
- Apps that don't list `serenity_audio` are unchanged: no new package in their lock, no native library, no Gradle
  module, and `build-android`'s forbidden-native and size checks see nothing new.
- An audio app adds `serenity_audio` (same kit `ref`), runs `serenity_tool sync` (hooks block), and loads WAV, MP3
  or FLAC; Ogg assets fail with `AudioLoadFailed`.
- `http` is in every audio app's lock. PLATFORM's planned `network_dependency_exceptions` entry for `http`
  (`apps: [pdf-tools]`, PDF-1) would then fail every audio app; that entry has to list the audio apps too, or name
  the package it comes through.
- `flutter test` of `serenity_audio` compiles SoLoud for the host (about 1.5 minutes on a cold cache).
- Still to do in later items: the emulator scheduling-jitter baseline and the iOS-simulator `measure` → `playback` →
  `record` switch test need the kit's integration host (`catalog/`, PLT-55); real-phone latency is a protocol row in
  `docs/device-checks.md` (CR-02).

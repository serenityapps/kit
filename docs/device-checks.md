# Device checks (maintainer protocol)

Kit native code that only a real phone can judge (roadmap `specs/PLATFORM.md` CR-02). These are protocol rows for the
maintainer, run on a test build whenever the maintainer chooses; they are never part of a plan item's done-when. What the
emulator and simulator can run belongs in the kit integration job (`catalog/`, PLT-55).

| Row | Package | What to do | Pass |
| --- | --- | --- | --- |
| AUD-1 | serenity_audio | On an Android phone, wired headphones, then the speaker: play cues scheduled every 500 ms for 2 minutes (`playAt`) and note `outputLatency` | Cues even to the ear; the reported latency is non-zero once playing and is noted here with the phone model |
| AUD-2 | serenity_audio | The same on an iPhone, then with Bluetooth headphones | Same; the Bluetooth latency is noted |
| AUD-3 | serenity_audio | Start music in another app, open an engine with `AudioProfile.cues`, play a cue; then dispose and open `AudioProfile.playback` | Cues play over the music without pausing it; `playback` pauses the music; after dispose the music app can resume |
| AUD-4 | serenity_audio | During playback, take a phone call and end it | `interruptions` reports began, then ended with `shouldResume` |
| AUD-5 | serenity_audio | On an Android phone and an iPhone, lock the screen with `keepAlive` on and a `CueScheduler` plan with a 30 s gap between two cues; then turn `keepAlive` off | Both cues sound on time with the screen off; with it off, the device stops about 500 ms after the last cue |
| AUD-6 | serenity_audio | Play music in another app, open `AudioProfile.cues` and call `duckOthersDuring(cue length + 150 ms)` with each cue | Android: the music dips for each cue and comes back; iOS: no change (no-op until the INT-0 spike) |
| AUD-7 | serenity_audio | On an Android phone, start an `EngineAudibleSession` with `keepAlive` and a cue every 4 s (`AudioProfile.cues`, breathe-like), lock the screen for 30 minutes (PLT-31b, CR-02) | Every cue sounds on time; the media notification stays; `adb shell dumpsys activity services <app id>` shows `AudioService` with `isForeground=true` throughout |
| AUD-8 | serenity_audio | During that session, use the lock-screen and notification buttons (Pause, Play, Stop) and a wired or Bluetooth headset button; then `stop()` | Each press reaches `events` with the service and receiver `exported="false"`; Pause shows Play and the reverse; after `stop()` the notification is gone and the device idles about 500 ms after the last sound |
| AUD-9 | serenity_audio | Unplug wired headphones, then disconnect Bluetooth headphones, once under `AudioProfile.cues` (no audio focus on Android) and once under `AudioProfile.playback`; Android phone and iPhone | Exactly one `becomingNoisy` per unplug in both profiles |
| AUD-10 | serenity_audio | The AUD-7 session on an iPhone, 30 minutes locked; check Now Playing on the lock screen and Control Center | Cues on time; title and subtitle shown; Play, Pause and Stop work there |
| AUD-11 | serenity_audio | Play a loop, lock the screen, `stop(fade: 1 s)` | The loop fades out over a second with the screen off; then the notification is gone |
| SNS-1 | serenity_sensors | On an Android phone, a test build with a `NativeOrientationSource` readout (compass, or a debug screen): hold the phone flat, then tilted about 35°, then upright, pointing at a landmark whose bearing you know (a street on a map), in portrait, landscape both ways and upside down | `headingScreenTop` (flat, tilted) and `headingBackCamera` (tilted, upright) within 10° of the landmark's magnetic bearing after calibrating; both agree at the 35° tilt; pitch reads about 0, 35 and 90; turning the phone to landscape does not change the heading of the axis you point with. Note the phone model |
| SNS-2 | serenity_sensors | Same build: put the phone next to a speaker or laptop, then move it away and wave it in a figure 8 | Accuracy falls to `low` or `unreliable` and `fieldMicroTesla` leaves 25–65 µT near the magnet; after the figure 8 accuracy comes back to `medium` or `high` |

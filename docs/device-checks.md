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

/// Sound for serenityapps, opt in (PLATFORM §2.3, kit ADR 0010): one SoLoud
/// engine for cues, loops, generated audio and tones, behind
/// [AudioEngineFactory]. [SoloudAudioEngineFactory] applies the profile's
/// core `AudioSessionPolicy` through `audio_session`
/// ([AudioSessionApplier]). [CueScheduler] plays cue plans
/// sample-accurately; [SerenitySounds] are the bundled cue sounds. Only apps
/// that play sound depend on this package; fakes are in
/// `package:serenity_audio/testing.dart`.
library;

export 'src/audio_engine.dart';
export 'src/audio_session_applier.dart' show AudioSessionApplier;
export 'src/cue_scheduler.dart';
export 'src/serenity_sounds.dart';
export 'src/soloud_engine.dart' show SoloudAudioEngineFactory;

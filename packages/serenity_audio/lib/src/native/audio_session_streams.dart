import 'package:audio_session/audio_session.dart';

/// Event streams of the `audio_session` adapter.
mixin AudioSessionStreams {
  AudioSession get session;
  Stream<AudioInterruptionEvent> get interruptions =>
      session.interruptionEventStream;
  Stream<void> get becomingNoisy => session.becomingNoisyEventStream;
  Stream<Set<AudioDevice>> get devicesRemoved =>
      session.devicesChangedEventStream.map((e) => e.devicesRemoved);
}

import 'package:audio_session/audio_session.dart';

import '../audio_session_applier.dart';

/// Adapter: [SessionPort] on the `audio_session` plugin.
class AudioSessionPort implements SessionPort {
  AudioSessionPort(this._session);
  final AudioSession _session;
  static Future<SessionPort> open() async =>
      AudioSessionPort(await AudioSession.instance);
  @override
  Future<void> configure(AudioSessionConfiguration c) => _session.configure(c);
  @override
  Future<bool> setActive(bool active, {AndroidAudioFocusGainType? gain}) =>
      _session.setActive(active, androidAudioFocusGainType: gain);
  @override
  Stream<AudioInterruptionEvent> get interruptions =>
      _session.interruptionEventStream;
}

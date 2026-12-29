import 'package:audio_session/audio_session.dart';

import '../audio_session_applier.dart';
import 'audio_session_streams.dart';

/// Adapter: [SessionPort] on the `audio_session` plugin.
class AudioSessionPort with AudioSessionStreams implements SessionPort {
  AudioSessionPort(this.session);
  @override
  final AudioSession session;
  static Future<SessionPort> open() async =>
      AudioSessionPort(await AudioSession.instance);
  @override
  Future<void> configure(AudioSessionConfiguration c) => session.configure(c);
  @override
  Future<bool> setActive(bool active, {AndroidAudioFocusGainType? gain}) =>
      session.setActive(active, androidAudioFocusGainType: gain);
}

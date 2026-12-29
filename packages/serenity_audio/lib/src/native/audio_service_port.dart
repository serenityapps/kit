import 'package:audio_service/audio_service.dart';

import '../background_playback.dart';
import 'audio_service_handler.dart';

/// Adapter: [MediaSessionPort] on the `audio_service` plugin.
class AudioServicePort extends ActionHandler implements MediaSessionPort {
  @override
  Future<void> open(AudioServiceConfig config) =>
      AudioService.init(builder: () => this, config: config);
  @override
  void setItem(MediaItem item) => mediaItem.add(item);
  @override
  void setState(PlaybackState state) => playbackState.add(state);
  @override
  Stream<MediaAction> get actions => actionEvents.stream;
}

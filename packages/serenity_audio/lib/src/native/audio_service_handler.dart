import 'dart:async';

import 'package:audio_service/audio_service.dart';

/// The `audio_service` handler: forwards the media session's actions.
class ActionHandler extends BaseAudioHandler {
  final actionEvents = StreamController<MediaAction>.broadcast(sync: true);
  @override
  Future<void> play() async => actionEvents.add(MediaAction.play);
  @override
  Future<void> pause() async => actionEvents.add(MediaAction.pause);
  @override
  Future<void> stop() async => actionEvents.add(MediaAction.stop);
  @override
  Future<void> skipToNext() async => actionEvents.add(MediaAction.skipToNext);
  @override
  Future<void> skipToPrevious() async =>
      actionEvents.add(MediaAction.skipToPrevious);
}

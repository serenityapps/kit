import 'dart:async';

import 'package:serenity_core/serenity_core.dart';

import '../background_playback.dart';

/// A [BackgroundPlayback] that records what it was asked to show. [start]
/// fails with [startError] when set; [press] sends a control as the lock
/// screen would (only the started controls come through, like the real one).
class FakeBackgroundPlayback implements BackgroundPlayback {
  final _presses = StreamController<MediaControl>.broadcast(sync: true);

  /// When set, [start] fails with it.
  Exception? startError;

  /// `start`, `update` and `stop`, in call order, with what they showed.
  final List<String> calls = [];

  /// What is shown now; null when stopped.
  MediaInfo? info;

  /// The controls of the last [start].
  Set<MediaControl> controls = const {};

  /// Presses [control] on the lock screen.
  void press(MediaControl control) => _presses.add(control);

  @override
  Future<Result<void>> start(
    MediaInfo info, {
    required Set<MediaControl> controls,
  }) async {
    final error = startError;
    if (error != null) return Result.error(error);
    calls.add('start(${info.title}, ${controls.map((c) => c.name).join('|')})');
    this.info = info;
    this.controls = {...controls};
    return const Result.ok(null);
  }

  @override
  Future<void> update(MediaInfo info) async {
    if (this.info == null) return;
    calls.add('update(${info.title}, ${info.playing})');
    this.info = info;
  }

  @override
  Future<void> stop() async {
    if (info == null) return;
    calls.add('stop');
    info = null;
  }

  @override
  Stream<MediaControl> get controlEvents =>
      _presses.stream.where((c) => info != null && controls.contains(c));
}

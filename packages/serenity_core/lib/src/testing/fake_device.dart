import 'package:flutter/foundation.dart';

import '../architecture/result.dart';
import '../device/haptics.dart';
import '../device/live_source_lifecycle.dart';
import '../device/screen_awake.dart';

/// Records which feedback played. [enabled] is a plain field here.
class FakeHaptics implements Haptics {
  FakeHaptics({this.available = true, this.enabled = true});

  @override
  final bool available;

  @override
  bool enabled;

  /// Names of the feedback that played, in order (`selection`, `tick`…).
  final List<String> played = [];

  @override
  Future<Result<void>> setEnabled(bool on) async {
    enabled = on;
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> selection() => _play('selection');

  @override
  Future<Result<void>> success() => _play('success');

  @override
  Future<Result<void>> warning() => _play('warning');

  @override
  Future<Result<void>> error() => _play('error');

  @override
  Future<Result<void>> tick() => _play('tick');

  Future<Result<void>> _play(String name) async {
    if (available && enabled) played.add(name);
    return const Result.ok(null);
  }
}

/// Tracks holds; [isOn] is true while any active hold is not disposed.
class FakeScreenAwake implements ScreenAwake {
  final List<ValueListenable<bool>> _active = [];

  bool get isOn => _active.any((a) => a.value);

  @override
  ScreenAwakeHold keepOnWhile(ValueListenable<bool> active) {
    _active.add(active);
    return _FakeHold(() => _active.remove(active));
  }
}

class _FakeHold implements ScreenAwakeHold {
  _FakeHold(this._onDispose);

  final void Function() _onDispose;

  @override
  void dispose() => _onDispose();
}

/// Records starts and stops. Set [startError] or [stopError] to make them
/// fail.
class FakeLiveSource implements LiveSource {
  /// `start` and `stop`, in the order they were called.
  final List<String> calls = [];

  Exception? startError;
  Exception? stopError;

  @override
  Future<Result<void>> start() async => _call('start', startError);

  @override
  Future<Result<void>> stop() async => _call('stop', stopError);

  Result<void> _call(String name, Exception? error) {
    calls.add(name);
    return error == null ? const Result.ok(null) : Result.error(error);
  }
}

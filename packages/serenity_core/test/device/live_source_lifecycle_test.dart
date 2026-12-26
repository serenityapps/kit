import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_core/testing.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  late FakeLiveSource source;
  late _FakeTimers timers;
  late LiveSourceLifecycle lifecycle;

  LiveSourceLifecycle create() => LiveSourceLifecycle(
    source: source,
    timer: timers.create,
    binding: binding,
  );

  setUp(() {
    Log.clear();
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    source = FakeLiveSource();
    timers = _FakeTimers();
    lifecycle = create();
  });

  tearDown(() async {
    await lifecycle.dispose();
  });

  Future<void> elapse(int ms) async {
    timers.elapse(Duration(milliseconds: ms));
    await pumpEventQueue();
  }

  void lifecycleTo(AppLifecycleState s) =>
      lifecycle.didChangeAppLifecycleState(s);

  test('start and stop act at once and report running', () async {
    expect(await lifecycle.start(), isA<Ok<void>>());
    expect(lifecycle.running.value, isTrue);
    expect(await lifecycle.stop(), isA<Ok<void>>());
    expect(lifecycle.running.value, isFalse);
    expect(source.calls, ['start', 'stop']);
  });

  test('pausing stops after the debounce, resuming starts again', () async {
    await lifecycle.start();
    lifecycleTo(AppLifecycleState.paused);
    await elapse(299);
    expect(source.calls, ['start']);
    await elapse(1);
    expect(source.calls, ['start', 'stop']);
    expect(lifecycle.running.value, isFalse);

    lifecycleTo(AppLifecycleState.resumed);
    await elapse(300);
    expect(source.calls, ['start', 'stop', 'start']);
    expect(lifecycle.running.value, isTrue);
  });

  test(
    'a quick trip away and back within the debounce changes nothing',
    () async {
      await lifecycle.start();
      lifecycleTo(AppLifecycleState.inactive);
      lifecycleTo(AppLifecycleState.hidden);
      lifecycleTo(AppLifecycleState.paused);
      await elapse(200);
      lifecycleTo(AppLifecycleState.hidden);
      lifecycleTo(AppLifecycleState.inactive);
      lifecycleTo(AppLifecycleState.resumed);
      await elapse(1000);
      expect(source.calls, ['start']);
    },
  );

  test('rapid toggles settle on the last state, once', () async {
    await lifecycle.start();
    for (var i = 0; i < 10; i++) {
      lifecycleTo(AppLifecycleState.paused);
      await elapse(100);
      lifecycleTo(AppLifecycleState.resumed);
      await elapse(100);
    }
    lifecycleTo(AppLifecycleState.paused);
    await elapse(300);
    expect(source.calls, ['start', 'stop']);
    expect(timers.active, 0);
  });

  test('inactive alone never stops the source', () async {
    await lifecycle.start();
    lifecycleTo(AppLifecycleState.inactive);
    await elapse(1000);
    expect(source.calls, ['start']);
    expect(timers.created, 0);
  });

  test('detached and hidden stop it too', () async {
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.detached,
    ]) {
      await lifecycle.start();
      lifecycleTo(state);
      await elapse(300);
      expect(lifecycle.running.value, isFalse, reason: '$state');
      lifecycleTo(AppLifecycleState.resumed);
      await elapse(300);
      await lifecycle.stop();
    }
  });

  test('start in the background waits for the foreground', () async {
    lifecycleTo(AppLifecycleState.paused);
    await elapse(300);
    expect(await lifecycle.start(), isA<Ok<void>>());
    expect(source.calls, isEmpty);
    lifecycleTo(AppLifecycleState.resumed);
    await elapse(300);
    expect(source.calls, ['start']);
  });

  test('not wanted: lifecycle changes never start it', () async {
    lifecycleTo(AppLifecycleState.paused);
    await elapse(300);
    lifecycleTo(AppLifecycleState.resumed);
    await elapse(300);
    expect(source.calls, isEmpty);
  });

  test('stop cancels a pending lifecycle change', () async {
    await lifecycle.start();
    lifecycleTo(AppLifecycleState.paused);
    await lifecycle.stop();
    await elapse(300);
    expect(source.calls, ['start', 'stop']);
  });

  test('a failed start is returned and leaves it stopped', () async {
    source.startError = const FormatException('camera busy');
    final result = await lifecycle.start();
    expect((result as Error<void>).error, source.startError);
    expect(lifecycle.running.value, isFalse);
  });

  test('a failed restart on resume goes to errors and the log', () async {
    await lifecycle.start();
    final errors = <Exception>[];
    final sub = lifecycle.errors.listen(errors.add);
    lifecycleTo(AppLifecycleState.paused);
    await elapse(300);
    source.startError = const FormatException('camera busy');
    lifecycleTo(AppLifecycleState.resumed);
    await elapse(300);
    expect(errors, [source.startError]);
    expect(lifecycle.running.value, isFalse);
    expect(Log.recent.single, startsWith('WARN Live source could not follow'));
    await sub.cancel();
  });

  test('observes the binding it was given', () async {
    await lifecycle.start();
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await elapse(300);
    expect(source.calls, ['start', 'stop']);
  });

  test(
    'created while in the background, it starts only after resume',
    () async {
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      final other = create();
      await other.start();
      expect(source.calls, isEmpty);
      other.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await elapse(300);
      expect(source.calls, ['start']);
      await other.dispose();
    },
  );

  test('dispose stops the source and closes errors', () async {
    final other = create();
    await other.start();
    source.stopError = const FormatException('stuck');
    final errors = <Exception>[];
    var closed = false;
    other.errors.listen(errors.add, onDone: () => closed = true);
    other.didChangeAppLifecycleState(AppLifecycleState.paused);
    await other.dispose();
    await pumpEventQueue();
    expect(source.calls.last, 'stop');
    expect(errors, [source.stopError]);
    expect(closed, isTrue);
    expect(timers.active, 0);
  });

  test('defaults to WidgetsBinding.instance', () async {
    final other = LiveSourceLifecycle(source: source, timer: timers.create);
    await other.start();
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await elapse(300);
    expect(other.running.value, isFalse);
    await other.dispose();
  });

  test('FakeLiveSource fails stops on demand', () async {
    final fake = FakeLiveSource()..stopError = const FormatException('x');
    expect(await fake.stop(), isA<Error<void>>());
  });
}

/// Timers that fire only when [elapse] moves time past them.
class _FakeTimers {
  final List<_FakeTimer> _timers = [];
  Duration _now = Duration.zero;
  int created = 0;

  int get active => _timers.where((t) => t.isActive).length;

  Timer create(Duration d, void Function() callback) {
    created++;
    final t = _FakeTimer(_now + d, callback);
    _timers.add(t);
    return t;
  }

  void elapse(Duration d) {
    _now += d;
    for (final t in List.of(_timers)) {
      if (t.isActive && t.due <= _now) t.fire();
    }
    _timers.removeWhere((t) => !t.isActive);
  }
}

class _FakeTimer implements Timer {
  _FakeTimer(this.due, this._callback);

  final Duration due;
  final void Function() _callback;
  bool _active = true;

  void fire() {
    _active = false;
    _callback();
  }

  @override
  void cancel() => _active = false;

  @override
  bool get isActive => _active;

  @override
  int get tick => 0;
}

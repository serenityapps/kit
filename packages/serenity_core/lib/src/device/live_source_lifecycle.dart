import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../architecture/log.dart';
import '../architecture/result.dart';

/// Something that streams live input while it runs: a camera, the
/// microphone, a sensor.
abstract interface class LiveSource {
  Future<Result<void>> start();

  Future<Result<void>> stop();
}

/// Makes a one-shot timer: pass `clock.timer` from `serenity_time` once
/// PLT-8 lands, `Timer.new` until then. Tests pass a fake.
typedef TimerFactory = Timer Function(
  Duration duration,
  void Function() callback,
);

/// Runs a [LiveSource] only while the user wants it and the app is in the
/// foreground: it stops on `paused`, `hidden` or `detached`, starts again on
/// `resumed`, and ignores `inactive` (a call banner, Control Center).
///
/// Lifecycle changes are debounced: a quick trip away and back (a permission
/// dialog, the app switcher) within [debounce] doesn't stop and restart the
/// source.
class LiveSourceLifecycle with WidgetsBindingObserver {
  LiveSourceLifecycle({
    required LiveSource source,
    required TimerFactory timer,
    this.debounce = const Duration(milliseconds: 300),
    WidgetsBinding? binding,
  }) : _source = source,
       _timer = timer,
       _binding = binding ?? WidgetsBinding.instance {
    _foreground = switch (_binding.lifecycleState) {
      AppLifecycleState.paused ||
      AppLifecycleState.hidden ||
      AppLifecycleState.detached => false,
      _ => true,
    };
    _binding.addObserver(this);
  }

  final Duration debounce;

  final LiveSource _source;
  final TimerFactory _timer;
  final WidgetsBinding _binding;
  final ValueNotifier<bool> _running = ValueNotifier(false);
  final StreamController<Exception> _errors = StreamController.broadcast();

  bool _wanted = false;
  late bool _foreground;
  Timer? _pending;

  /// Starts and stops reach the source one at a time, in order.
  Future<void> _queue = Future<void>.value();

  /// Whether the source is running now.
  ValueListenable<bool> get running => _running;

  /// Failures of starts and stops that lifecycle changes made (the ones
  /// [start] and [stop] make are returned to their caller instead).
  Stream<Exception> get errors => _errors.stream;

  /// The user wants the source on: starts it now if the app is in the
  /// foreground, otherwise when it comes back.
  Future<Result<void>> start() {
    _wanted = true;
    return _applyNow();
  }

  /// The user wants the source off: stops it now.
  Future<Result<void>> stop() {
    _wanted = false;
    return _applyNow();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _foreground = true;
      case AppLifecycleState.paused ||
          AppLifecycleState.hidden ||
          AppLifecycleState.detached:
        _foreground = false;
      case AppLifecycleState.inactive:
        return;
    }
    _pending?.cancel();
    _pending = _timer(debounce, () {
      _pending = null;
      unawaited(_enqueue().then(_report));
    });
  }

  /// Stops observing, stops the source and closes [errors].
  Future<void> dispose() async {
    _binding.removeObserver(this);
    _pending?.cancel();
    _wanted = false;
    _report(await _enqueue());
    await _errors.close();
    _running.dispose();
  }

  Future<Result<void>> _applyNow() {
    _pending?.cancel();
    _pending = null;
    return _enqueue();
  }

  Future<Result<void>> _enqueue() {
    final done = _queue.then((_) => _apply());
    _queue = done;
    return done;
  }

  /// Brings the source to the state it should be in now.
  Future<Result<void>> _apply() async {
    final target = _wanted && _foreground;
    if (target == _running.value) return const Result.ok(null);
    final result = target ? await _source.start() : await _source.stop();
    if (result is Ok<void>) _running.value = target;
    return result;
  }

  void _report(Result<void> result) {
    if (result case Error(:final error)) {
      Log.warn('Live source could not follow the app lifecycle', error);
      if (!_errors.isClosed) _errors.add(error);
    }
  }
}

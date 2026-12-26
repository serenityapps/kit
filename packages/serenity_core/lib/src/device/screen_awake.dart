import 'dart:async';

import 'package:flutter/foundation.dart';

import '../architecture/log.dart';
import '../native/screen_channel_port.dart';

/// Keeps the screen on while something needs it (a running job, a timer the
/// user watches). Holders are counted: the screen may sleep again only when
/// no holder is active.
abstract interface class ScreenAwake {
  /// Keeps the screen on whenever [active] is true, until the returned hold
  /// is disposed.
  ScreenAwakeHold keepOnWhile(ValueListenable<bool> active);
}

/// One holder of [ScreenAwake]. Dispose it with the screen or job it serves.
abstract interface class ScreenAwakeHold {
  void dispose();
}

/// [ScreenAwake] on core's own `serenityapps/screen` channel (no plugin:
/// wakelock_plus would bring `http` into every app's lock).
class WakelockScreenAwake implements ScreenAwake {
  WakelockScreenAwake({WakelockPort port = const ScreenChannelPort()})
    : _port = port;

  final WakelockPort _port;
  final List<_Hold> _holds = [];
  bool _on = false;

  /// Changes reach the plugin one at a time, in order.
  Future<void> _queue = Future<void>.value();

  /// Whether the screen is being kept on (the last state asked of the
  /// platform).
  bool get isOn => _on;

  @override
  ScreenAwakeHold keepOnWhile(ValueListenable<bool> active) {
    final hold = _Hold(this, active);
    _holds.add(hold);
    active.addListener(_update);
    _update();
    return hold;
  }

  void _release(_Hold hold) {
    if (!_holds.remove(hold)) return;
    hold.active.removeListener(_update);
    _update();
  }

  void _update() {
    final wanted = _holds.any((h) => h.active.value);
    if (wanted == _on) return;
    _on = wanted;
    // Fire and forget: a failed toggle only costs battery or an early
    // screen-off, so it is logged, not returned to a listener.
    unawaited(_queue = _queue.then((_) => _apply(wanted)));
  }

  Future<void> _apply(bool on) async {
    try {
      await _port.setEnabled(on);
    } on Exception catch (e, s) {
      Log.warn('Screen keep-on could not be turned ${on ? 'on' : 'off'}', e, s);
    }
  }
}

class _Hold implements ScreenAwakeHold {
  _Hold(this._owner, this.active);

  final WakelockScreenAwake _owner;
  final ValueListenable<bool> active;

  @override
  void dispose() => _owner._release(this);
}

/// Port to the platform's keep-screen-on switch.
abstract interface class WakelockPort {
  Future<void> setEnabled(bool on);
}

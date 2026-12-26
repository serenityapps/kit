import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_core/testing.dart';

void main() {
  late _FakeWakelockPort port;
  late WakelockScreenAwake awake;

  setUp(() {
    Log.clear();
    port = _FakeWakelockPort();
    awake = WakelockScreenAwake(port: port);
  });

  test('keeps the screen on while the listenable is true', () async {
    final running = ValueNotifier(false);
    final hold = awake.keepOnWhile(running);
    expect(awake.isOn, isFalse);
    running.value = true;
    expect(awake.isOn, isTrue);
    running.value = false;
    await pumpEventQueue();
    expect(port.calls, [true, false]);
    hold.dispose();
  });

  test('stays on until the last active holder lets go', () async {
    final a = ValueNotifier(true);
    final b = ValueNotifier(true);
    final holdA = awake.keepOnWhile(a);
    final holdB = awake.keepOnWhile(b);
    a.value = false;
    expect(awake.isOn, isTrue);
    holdB.dispose();
    expect(awake.isOn, isFalse);
    await pumpEventQueue();
    expect(port.calls, [true, false]);

    // A disposed hold no longer listens, and disposing twice is harmless.
    b.value = false;
    b.value = true;
    holdB.dispose();
    holdA.dispose();
    await pumpEventQueue();
    expect(port.calls, [true, false]);
  });

  test('a failed toggle is logged and later toggles still run', () async {
    port.error = PlatformException(code: 'wakelock');
    final active = ValueNotifier(true);
    awake.keepOnWhile(active);
    await pumpEventQueue();
    expect(
      Log.recent.single,
      startsWith('WARN Screen keep-on could not be turned on'),
    );
    port.error = null;
    active.value = false;
    await pumpEventQueue();
    expect(port.calls, [false]);
    port.error = PlatformException(code: 'wakelock');
    active.value = true;
    active.value = false;
    await pumpEventQueue();
    expect(
      Log.recent.last,
      startsWith('WARN Screen keep-on could not be turned off'),
    );
  });

  test('FakeScreenAwake tracks holds', () {
    final fake = FakeScreenAwake();
    final active = ValueNotifier(true);
    final hold = fake.keepOnWhile(active);
    expect(fake.isOn, isTrue);
    hold.dispose();
    expect(fake.isOn, isFalse);
  });
}

class _FakeWakelockPort implements WakelockPort {
  final List<bool> calls = [];
  PlatformException? error;

  @override
  Future<void> setEnabled(bool on) async {
    final e = error;
    if (e != null) throw e;
    calls.add(on);
  }
}

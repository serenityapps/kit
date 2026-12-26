import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_core/testing.dart';

void main() {
  late _FakeHapticsPort port;
  late KeyValueStores stores;
  late Prefs prefs;

  setUp(() {
    Log.clear();
    port = _FakeHapticsPort();
    stores = memoryKeyValueStores();
    prefs = memoryPrefs(appKey: 'units', stores: stores);
  });

  Future<void> playAll(Haptics h) async {
    for (final r in await Future.wait([
      h.selection(),
      h.success(),
      h.warning(),
      h.error(),
      h.tick(),
    ])) {
      expect(r, isA<Ok<void>>());
    }
  }

  test('plays each kind of feedback when on (the default)', () async {
    final haptics = SystemHaptics(available: true, prefs: prefs, port: port);
    expect(haptics.enabled, isTrue);
    await playAll(haptics);
    expect(port.calls, [
      'selectionClick',
      'successNotification',
      'warningNotification',
      'errorNotification',
      'lightImpact',
    ]);
  });

  test(
    'the user switch silences it and is stored as units.v1.haptics',
    () async {
      final haptics = SystemHaptics(available: true, prefs: prefs, port: port);
      expect(await haptics.setEnabled(false), isA<Ok<void>>());
      expect((stores.backedUp as MemoryKeyValueStore).values, {
        'units.v1.haptics': false,
      });
      expect(haptics.enabled, isFalse);
      await playAll(haptics);
      expect(port.calls, isEmpty);
    },
  );

  test(
    'silent when the app has no haptics flag, whatever the switch says',
    () async {
      final haptics = SystemHaptics(available: false, prefs: prefs, port: port);
      await haptics.setEnabled(true);
      expect(haptics.enabled, isFalse);
      await playAll(haptics);
      expect(port.calls, isEmpty);
    },
  );

  test('a platform failure comes back as an error', () async {
    port.error = PlatformException(code: 'vibrator');
    final haptics = SystemHaptics(available: true, prefs: prefs, port: port);
    expect(await haptics.tick(), isA<Error<void>>());
    expect(Log.recent.single, startsWith('WARN Haptic feedback failed'));
  });

  test('FakeHaptics records what played while on', () async {
    final fake = FakeHaptics();
    await playAll(fake);
    await fake.setEnabled(false);
    await fake.tick();
    expect(fake.played, ['selection', 'success', 'warning', 'error', 'tick']);
    final unavailable = FakeHaptics(available: false);
    await unavailable.tick();
    expect(unavailable.played, isEmpty);
  });
}

class _FakeHapticsPort implements HapticsPort {
  final List<String> calls = [];
  PlatformException? error;

  Future<void> _call(String name) async {
    final e = error;
    if (e != null) throw e;
    calls.add(name);
  }

  @override
  Future<void> selectionClick() => _call('selectionClick');
  @override
  Future<void> successNotification() => _call('successNotification');
  @override
  Future<void> warningNotification() => _call('warningNotification');
  @override
  Future<void> errorNotification() => _call('errorNotification');
  @override
  Future<void> lightImpact() => _call('lightImpact');
}

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_core/testing.dart';

void main() {
  late MemoryKeyValueBackend backend;
  late DateTime now;

  const sessionPrefix = KeyValueStoreOpener.sessionPrefix;
  const stampKey = KeyValueStoreOpener.sessionWrittenAtKey;

  setUp(() {
    Log.clear();
    backend = MemoryKeyValueBackend();
    now = DateTime.utc(2026, 12, 26, 12);
  });

  Future<KeyValueStores> open() async {
    final result = await KeyValueStoreOpener(
      now: () => now,
      openBackend: () async => backend,
    ).open();
    return (result as Ok<KeyValueStores>).value;
  }

  test('a backend that fails to open gives an error', () async {
    final failure = PlatformException(code: 'io');
    final result = await KeyValueStoreOpener(
      now: () => now,
      openBackend: () async => throw failure,
    ).open();
    expect((result as Error<KeyValueStores>).error, failure);
    expect(
      Log.recent.single,
      startsWith('ERROR Preferences could not be opened'),
    );
  });

  test('the three stores keep apart in one file', () async {
    final stores = await open();
    await stores.backedUp.setInt('units.v1.a', 1);
    await stores.deviceLocal.setDouble('units.v1.a', 2.5);
    await stores.session.setString('units.v1.a', 'x');
    await stores.backedUp.setBool('units.v1.b', true);
    expect(backend.values, {
      'units.v1.a': 1,
      'units.v1.b': true,
      'serenity.deviceLocal.units.v1.a': 2.5,
      'serenity.session.units.v1.a': 'x',
      stampKey: now.millisecondsSinceEpoch,
    });
    expect(stores.backedUp.get('units.v1.a'), 1);
    expect(stores.deviceLocal.get('units.v1.a'), 2.5);
    expect(stores.session.get('units.v1.a'), 'x');
    expect(await stores.deviceLocal.remove('units.v1.a'), isA<Ok<void>>());
    expect(stores.deviceLocal.get('units.v1.a'), isNull);
  });

  test('a write failure comes back as an error and is logged', () async {
    final stores = await open();
    final failure = PlatformException(code: 'full');
    backend.writeError = failure;
    final result = await stores.backedUp.setInt('units.v1.a', 1);
    expect((result as Error<void>).error, failure);
    expect(
      Log.recent.single,
      startsWith('WARN Preference write failed: units.v1.a'),
    );
  });

  group('session store', () {
    test('every write, removal too, stamps the time', () async {
      final stores = await open();
      await stores.session.setString('qr.v1.open', 'x');
      now = now.add(const Duration(minutes: 5));
      await stores.session.remove('qr.v1.open');
      expect(backend.values, {stampKey: now.millisecondsSinceEpoch});
    });

    test('kept at cold start when written within the hour', () async {
      backend.values
        ..['${sessionPrefix}qr.v1.open'] = 'x'
        ..[stampKey] = now
            .subtract(const Duration(minutes: 59))
            .millisecondsSinceEpoch;
      final stores = await open();
      expect(stores.session.get('qr.v1.open'), 'x');
    });

    test('cleared at cold start when older than an hour', () async {
      backend.values
        ..['${sessionPrefix}qr.v1.open'] = 'x'
        ..['units.v1.keep'] = 1
        ..[stampKey] = now
            .subtract(const Duration(hours: 1, seconds: 1))
            .millisecondsSinceEpoch;
      final stores = await open();
      expect(stores.session.get('qr.v1.open'), isNull);
      expect(backend.values, {'units.v1.keep': 1});
      expect(Log.recent.single, startsWith('INFO Session state cleared'));
    });

    test(
      'cleared when the stamp is missing, corrupt or in the future',
      () async {
        for (final stamp in <Object?>[
          null,
          'yesterday',
          now.add(const Duration(minutes: 1)).millisecondsSinceEpoch,
        ]) {
          backend.values
            ..clear()
            ..['${sessionPrefix}qr.v1.open'] = 'x';
          if (stamp != null) backend.values[stampKey] = stamp;
          final stores = await open();
          expect(stores.session.get('qr.v1.open'), isNull, reason: '$stamp');
          expect(backend.values, isEmpty, reason: '$stamp');
        }
      },
    );

    test('nothing to clear: no writes at cold start', () async {
      backend
        ..values['units.v1.keep'] = 1
        ..writeError = PlatformException(code: 'read-only');
      final stores = await open();
      expect(stores.backedUp.get('units.v1.keep'), 1);
      expect(Log.recent, isEmpty);
    });

    test('a failed clear is logged and the stores still open', () async {
      backend
        ..values['${sessionPrefix}qr.v1.open'] = 'x'
        ..writeError = PlatformException(code: 'read-only');
      final stores = await open();
      expect(stores.session.get('qr.v1.open'), 'x');
      expect(
        Log.recent.single,
        startsWith('WARN Session state could not be cleared'),
      );
    });

    test('a failed stamp fails the write', () async {
      final stores = await open();
      final failing = _StampFailingBackend(backend);
      final viaFailing = await KeyValueStoreOpener(
        now: () => now,
        openBackend: () async => failing,
      ).open();
      final session = (viaFailing as Ok<KeyValueStores>).value.session;
      expect(await session.setInt('qr.v1.page', 2), isA<Error<void>>());
      expect(stores.session.get('qr.v1.page'), 2);
    });
  });
}

/// Fails only writes of the session stamp.
class _StampFailingBackend extends MemoryKeyValueBackend {
  _StampFailingBackend(this._inner);
  final MemoryKeyValueBackend _inner;

  @override
  Set<String> get keys => _inner.keys;

  @override
  Object? get(String key) => _inner.get(key);

  @override
  Future<void> setInt(String key, int value) async {
    if (key == KeyValueStoreOpener.sessionWrittenAtKey) {
      throw PlatformException(code: 'stamp');
    }
    await _inner.setInt(key, value);
  }
}

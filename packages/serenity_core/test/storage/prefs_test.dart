import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_core/testing.dart';

enum _Theme { system, light, dark }

const _precision = PrefKey<int>(
  'precision',
  version: 1,
  fallback: 4,
  codec: PrefCodec.integer,
);

void main() {
  late KeyValueStores stores;
  late Prefs prefs;

  MemoryKeyValueStore memory(PrefStore s) => stores[s] as MemoryKeyValueStore;

  setUp(() {
    Log.clear();
    stores = memoryKeyValueStores();
    prefs = Prefs(appKey: 'units', stores: stores);
  });

  group('key format', () {
    test('resolves to <app>.v<N>.<name>', () {
      expect(prefs.resolve(_precision), 'units.v1.precision');
      expect(
        prefs.resolve(
          const PrefKey<int>(
            'lastWorkoutId',
            version: 3,
            fallback: 0,
            codec: PrefCodec.integer,
          ),
        ),
        'units.v3.lastWorkoutId',
      );
    });

    test('names follow the policy fixture', () {
      final fixture = jsonDecode(
        File('test/fixtures/policy/pref_key_names.json').readAsStringSync(),
      ) as Map<String, Object?>;
      for (final name in (fixture['valid']! as List).cast<String>()) {
        final key = PrefKey<int>(
          name,
          version: 1,
          fallback: 0,
          codec: PrefCodec.integer,
        );
        expect(prefs.resolve(key), 'units.v1.$name', reason: name);
      }
      for (final name in (fixture['invalid']! as List).cast<String>()) {
        final key = PrefKey<int>(
          name,
          version: 1,
          fallback: 0,
          codec: PrefCodec.integer,
        );
        expect(() => prefs.resolve(key), throwsArgumentError, reason: name);
        expect(() => prefs.read(key), throwsArgumentError, reason: name);
      }
    });

    test('version must be 1 or more', () {
      const key = PrefKey<int>(
        'precision',
        version: 0,
        fallback: 0,
        codec: PrefCodec.integer,
      );
      expect(() => prefs.resolve(key), throwsArgumentError);
    });

    test('appKey must be lower case', () {
      for (final bad in ['', 'Units', 'sound-meter', '1units', 'a.b']) {
        expect(
          () => Prefs(appKey: bad, stores: stores),
          throwsArgumentError,
          reason: bad,
        );
      }
      expect(
        Prefs(appKey: 'sound_meter2', stores: stores).appKey,
        'sound_meter2',
      );
    });

    test('toString names the key, not a value', () {
      expect(_precision.toString(), 'PrefKey<int>(v1.precision, backedUp)');
    });
  });

  group('read and write', () {
    test('missing value reads as the fallback, without a log line', () {
      expect(prefs.read(_precision), 4);
      expect(Log.recent, isEmpty);
    });

    test('round-trips through the key store', () async {
      expect(await prefs.write(_precision, 7), isA<Ok<void>>());
      expect(prefs.read(_precision), 7);
      expect(memory(PrefStore.backedUp).values, {'units.v1.precision': 7});
    });

    test('each PrefStore maps to its own store', () async {
      for (final store in PrefStore.values) {
        final key = PrefKey<String>(
          'note',
          version: 1,
          fallback: '',
          codec: PrefCodec.string,
          store: store,
        );
        await prefs.write(key, store.name);
        expect(memory(store).values, {'units.v1.note': store.name});
        expect(prefs.read(key), store.name);
      }
    });

    test('corrupt value reads as the fallback and is logged by key', () {
      memory(PrefStore.backedUp).values['units.v1.precision'] = 'seven';
      expect(prefs.read(_precision), 4);
      expect(
        Log.recent.single,
        startsWith('WARN Preference units.v1.precision'),
      );
      expect(Log.recent.single, isNot(contains('seven')));
    });

    test('write failure is returned and leaves the old value', () async {
      await prefs.write(_precision, 5);
      const failure = FormatException('disk full');
      memory(PrefStore.backedUp).writeError = failure;
      final result = await prefs.write(_precision, 6);
      expect((result as Error<void>).error, failure);
      expect(prefs.read(_precision), 5);
    });

    test('remove brings back the fallback', () async {
      await prefs.write(_precision, 9);
      expect(await prefs.remove(_precision), isA<Ok<void>>());
      expect(prefs.read(_precision), 4);
    });

    test('nullable enum: null removes, unknown names are corrupt', () async {
      const key = PrefKey<_Theme?>(
        'theme',
        version: 1,
        fallback: null,
        codec: EnumByNameCodec<_Theme?>(_Theme.values),
      );
      await prefs.write(key, _Theme.dark);
      expect(memory(PrefStore.backedUp).values['units.v1.theme'], 'dark');
      expect(prefs.read(key), _Theme.dark);
      await prefs.write(key, null);
      expect(memory(PrefStore.backedUp).values, isEmpty);
      memory(PrefStore.backedUp).values['units.v1.theme'] = 'sepia';
      expect(prefs.read(key), isNull);
      expect(Log.recent, hasLength(1));
    });
  });
}

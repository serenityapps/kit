import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_core/testing.dart';

/// The contract every app [PrefKey] meets (PLATFORM §2.3), in one call
/// instead of per-key tests:
///
/// - its name is lowerCamelCase and it is stored under
///   `<appKey>.v<version>.<name>`, in its own store only;
/// - a missing value reads as the fallback;
/// - each of [samples] survives a write and a read, also through a fresh
///   [Prefs] over the same stores;
/// - each stored value in [corrupt] (what an old build or a damaged file may
///   hold) reads as the fallback without throwing;
/// - a failed write returns an error and leaves the value unchanged;
/// - [Prefs.remove] brings the fallback back.
Future<void> expectPrefKeyContract<T>(
  PrefKey<T> key, {
  required List<T> samples,
  List<Object> corrupt = const [],
  String appKey = 'test',
}) async {
  expect(samples, isNotEmpty, reason: 'give at least one sample');
  expect(
    PrefKey.namePattern.hasMatch(key.name),
    isTrue,
    reason: '${key.name} is not lowerCamelCase',
  );
  final stores = memoryKeyValueStores();
  final prefs = Prefs(appKey: appKey, stores: stores);
  final resolved = '$appKey.v${key.version}.${key.name}';
  expect(prefs.resolve(key), resolved);
  expect(prefs.read(key), key.fallback, reason: 'missing → fallback');

  final own = stores[key.store] as MemoryKeyValueStore;
  for (final sample in samples) {
    expect(await prefs.write(key, sample), isA<Ok<void>>());
    expect(own.values.keys, [resolved], reason: 'stored in ${key.store}');
    for (final store in PrefStore.values) {
      if (store == key.store) continue;
      expect(
        (stores[store] as MemoryKeyValueStore).values,
        isEmpty,
        reason: 'nothing in $store',
      );
    }
    expect(prefs.read(key), sample);
    expect(Prefs(appKey: appKey, stores: stores).read(key), sample);
  }

  final last = prefs.read(key);
  own.writeError = Exception('disk full');
  expect(await prefs.write(key, samples.first), isA<Error<void>>());
  expect(prefs.read(key), last, reason: 'a failed write changes nothing');
  own.writeError = null;

  for (final value in corrupt) {
    own.values[resolved] = value;
    expect(prefs.read(key), key.fallback, reason: 'corrupt $value → fallback');
  }

  expect(await prefs.remove(key), isA<Ok<void>>());
  expect(prefs.read(key), key.fallback, reason: 'removed → fallback');
}

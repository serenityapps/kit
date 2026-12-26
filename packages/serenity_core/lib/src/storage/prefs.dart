import 'package:flutter/foundation.dart';

import '../architecture/log.dart';
import '../architecture/result.dart';
import 'key_value_store.dart';
import 'pref_codec.dart';

/// A typed preference. Declare each one once, as a `const`:
///
/// ```dart
/// const precisionKey = PrefKey<int>('precision',
///     version: 1, fallback: 4, codec: PrefCodec.integer);
/// ```
///
/// It is stored under `<appKey>.v<version>.<name>`, e.g. `units.v1.precision`.
/// [name] is a fixed lowerCamelCase identifier ([namePattern]); a family of
/// values is one key holding a JSON map, never a computed name. Change
/// [version] when the stored shape changes, so old values are never misread.
@immutable
final class PrefKey<T> {
  const PrefKey(
    this.name, {
    required this.version,
    required this.fallback,
    required this.codec,
    this.store = PrefStore.backedUp,
  });

  /// What [name] must match: lowerCamelCase, ASCII letters and digits.
  static final RegExp namePattern = RegExp(r'^[a-z][A-Za-z0-9]*$');

  final String name;
  final int version;

  /// Read when the value is missing or can't be decoded.
  final T fallback;
  final PrefCodec<T> codec;
  final PrefStore store;

  @override
  String toString() => 'PrefKey<$T>(v$version.$name, ${store.name})';
}

/// Reads and writes [PrefKey]s for one app.
final class Prefs {
  /// [appKey] is the last segment of the app's `serenity.yaml` `id`
  /// ([appKeyPattern]), e.g. `units`.
  Prefs({required this.appKey, required KeyValueStores stores})
    : _stores = stores {
    if (!appKeyPattern.hasMatch(appKey)) {
      throw ArgumentError.value(appKey, 'appKey', 'must match $appKeyPattern');
    }
  }

  /// What [appKey] must match.
  static final RegExp appKeyPattern = RegExp(r'^[a-z][a-z0-9_]*$');

  final String appKey;
  final KeyValueStores _stores;

  /// The stored key: `<appKey>.v<version>.<name>`. Throws [ArgumentError] for
  /// a malformed name or a version below 1 (a programming error).
  String resolve(PrefKey<Object?> key) {
    if (!PrefKey.namePattern.hasMatch(key.name)) {
      throw ArgumentError.value(
        key.name,
        'name',
        'must be lowerCamelCase (${PrefKey.namePattern.pattern})',
      );
    }
    if (key.version < 1) {
      throw ArgumentError.value(key.version, 'version', 'must be 1 or more');
    }
    return '$appKey.v${key.version}.${key.name}';
  }

  /// The stored value, or [PrefKey.fallback] when it is missing or corrupt.
  /// A corrupt value is logged (by key, never by content) and left in place
  /// until the next [write].
  T read<T>(PrefKey<T> key) {
    final resolved = resolve(key);
    final stored = _stores[key.store].get(resolved);
    if (stored == null) return key.fallback;
    switch (key.codec.decode(stored)) {
      case Ok(:final value):
        return value;
      case Error(:final error):
        Log.warn(
          'Preference $resolved is unreadable; using its default',
          error,
        );
        return key.fallback;
    }
  }

  Future<Result<void>> write<T>(PrefKey<T> key, T value) =>
      key.codec.write(_stores[key.store], resolve(key), value);

  /// Removes the value; [read] then gives the fallback.
  Future<Result<void>> remove(PrefKey<Object?> key) =>
      _stores[key.store].remove(resolve(key));
}

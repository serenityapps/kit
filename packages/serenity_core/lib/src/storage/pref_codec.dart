import 'dart:convert';

import '../architecture/result.dart';
import 'key_value_store.dart';

/// How a [PrefKey]'s value is stored: [decode] turns the stored value back
/// into a `T` (an [Error] when it isn't a valid encoding, which [Prefs.read]
/// treats as corrupt), [write] stores one.
abstract interface class PrefCodec<T> {
  /// Stored as a bool.
  static const PrefCodec<bool> boolean = _BoolCodec();

  /// Stored as an int.
  static const PrefCodec<int> integer = _IntCodec();

  /// Stored as a double. An int read back (some platforms store 1.0 as 1) is
  /// accepted.
  static const PrefCodec<double> float64 = _DoubleCodec();

  /// Stored as a String.
  static const PrefCodec<String> string = _StringCodec();

  Result<T> decode(Object stored);

  Future<Result<void>> write(KeyValueStore store, String key, T value);
}

/// Stores an enum value by its `name`, so reordering the enum is safe.
///
/// `E` may be nullable (`EnumByNameCodec<Theme?>(Theme.values)`): writing
/// null removes the value, and reading then gives the key's fallback.
final class EnumByNameCodec<E extends Enum?> implements PrefCodec<E> {
  const EnumByNameCodec(this.values);

  final List<E> values;

  @override
  Result<E> decode(Object stored) {
    for (final v in values) {
      if (v != null && v.name == stored) return Result.ok(v);
    }
    return const Result.error(FormatException('Unknown enum name'));
  }

  @override
  Future<Result<void>> write(KeyValueStore store, String key, E value) {
    final v = value;
    return v == null ? store.remove(key) : store.setString(key, v.name);
  }
}

/// Stores a value as a JSON string. [fromJson] validates what it reads and
/// returns an [Error] for anything it doesn't accept.
///
/// One JSON map holds a family of values (one per workout kind), never one
/// computed key per value (PLATFORM §2.3).
final class JsonPrefCodec<T> implements PrefCodec<T> {
  const JsonPrefCodec({required this.fromJson, required this.toJson});

  final Result<T> Function(Object? json) fromJson;
  final Object? Function(T value) toJson;

  @override
  Result<T> decode(Object stored) {
    if (stored is! String) {
      return const Result.error(FormatException('Not a JSON string'));
    }
    final Object? json;
    try {
      json = jsonDecode(stored);
    } on FormatException catch (e, s) {
      return Result.error(e, s);
    }
    return fromJson(json);
  }

  @override
  Future<Result<void>> write(KeyValueStore store, String key, T value) =>
      store.setString(key, jsonEncode(toJson(value)));
}

final class _BoolCodec implements PrefCodec<bool> {
  const _BoolCodec();

  @override
  Result<bool> decode(Object stored) => stored is bool
      ? Result.ok(stored)
      : const Result.error(FormatException('Not a bool'));

  @override
  Future<Result<void>> write(KeyValueStore store, String key, bool value) =>
      store.setBool(key, value);
}

final class _IntCodec implements PrefCodec<int> {
  const _IntCodec();

  @override
  Result<int> decode(Object stored) => stored is int
      ? Result.ok(stored)
      : const Result.error(FormatException('Not an int'));

  @override
  Future<Result<void>> write(KeyValueStore store, String key, int value) =>
      store.setInt(key, value);
}

final class _DoubleCodec implements PrefCodec<double> {
  const _DoubleCodec();

  @override
  Result<double> decode(Object stored) => stored is num
      ? Result.ok(stored.toDouble())
      : const Result.error(FormatException('Not a number'));

  @override
  Future<Result<void>> write(KeyValueStore store, String key, double value) =>
      store.setDouble(key, value);
}

final class _StringCodec implements PrefCodec<String> {
  const _StringCodec();

  @override
  Result<String> decode(Object stored) => stored is String
      ? Result.ok(stored)
      : const Result.error(FormatException('Not a String'));

  @override
  Future<Result<void>> write(KeyValueStore store, String key, String value) =>
      store.setString(key, value);
}

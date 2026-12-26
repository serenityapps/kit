import '../architecture/result.dart';
import '../storage/key_value_backend.dart';
import '../storage/key_value_store.dart';
import '../storage/prefs.dart';

/// An in-memory [KeyValueStore]. Plant corrupt values in [values]; set
/// [writeError] to make every write fail with it (nothing is stored then).
class MemoryKeyValueStore implements KeyValueStore {
  final Map<String, Object> values = {};

  /// When set, writes return `Result.error(writeError)` and change nothing.
  Exception? writeError;

  @override
  Object? get(String key) => values[key];

  @override
  Future<Result<void>> setBool(String key, bool value) async =>
      _put(key, value);

  @override
  Future<Result<void>> setInt(String key, int value) async => _put(key, value);

  @override
  Future<Result<void>> setDouble(String key, double value) async =>
      _put(key, value);

  @override
  Future<Result<void>> setString(String key, String value) async =>
      _put(key, value);

  @override
  Future<Result<void>> remove(String key) async => _put(key, null);

  Result<void> _put(String key, Object? value) {
    final error = writeError;
    if (error != null) return Result.error(error);
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
    return const Result.ok(null);
  }
}

/// Three empty [MemoryKeyValueStore]s.
KeyValueStores memoryKeyValueStores() => KeyValueStores(
  backedUp: MemoryKeyValueStore(),
  deviceLocal: MemoryKeyValueStore(),
  session: MemoryKeyValueStore(),
);

/// [Prefs] over [memoryKeyValueStores] (or the given [stores]).
Prefs memoryPrefs({String appKey = 'test', KeyValueStores? stores}) =>
    Prefs(appKey: appKey, stores: stores ?? memoryKeyValueStores());

/// An in-memory [KeyValueBackend], the fake of the preferences file. Set
/// [writeError] to make writes and removals throw it.
class MemoryKeyValueBackend implements KeyValueBackend {
  final Map<String, Object> values = {};

  /// When set, every write and removal throws it before changing anything.
  Exception? writeError;

  @override
  Set<String> get keys => values.keys.toSet();

  @override
  Object? get(String key) => values[key];

  @override
  Future<void> setBool(String key, bool value) async => _put(key, value);

  @override
  Future<void> setInt(String key, int value) async => _put(key, value);

  @override
  Future<void> setDouble(String key, double value) async => _put(key, value);

  @override
  Future<void> setString(String key, String value) async => _put(key, value);

  @override
  Future<void> remove(String key) async => _put(key, null);

  void _put(String key, Object? value) {
    final error = writeError;
    if (error != null) throw error;
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }
}

import '../architecture/result.dart';

/// Which of an app's three stores a value lives in (PLATFORM §2.3).
enum PrefStore {
  /// Settings the user would expect back after a restore. The default.
  backedUp,

  /// Values that only make sense on this phone (a sensor calibration, a
  /// screen scale). Kept out of backups once PLT-20 gives this store its own
  /// file; until then it shares the backed-up file under its own prefix.
  deviceLocal,

  /// State that lets the app reopen where it was after the system killed it.
  /// Cleared at cold start when its last write is more than an hour old.
  /// Kept out of backups from PLT-20, like [deviceLocal].
  session,
}

/// Raw on-device key-value storage. Apps read and write through [Prefs] and
/// typed [PrefKey]s, never with string keys.
///
/// Reads come from memory and are synchronous; writes reach the disk and
/// report failure as a [Result] instead of throwing.
abstract interface class KeyValueStore {
  /// The stored value (a bool, int, double or String), or null when missing.
  Object? get(String key);

  Future<Result<void>> setBool(String key, bool value);

  Future<Result<void>> setInt(String key, int value);

  Future<Result<void>> setDouble(String key, double value);

  Future<Result<void>> setString(String key, String value);

  Future<Result<void>> remove(String key);
}

/// An app's three stores, one per [PrefStore].
final class KeyValueStores {
  const KeyValueStores({
    required this.backedUp,
    required this.deviceLocal,
    required this.session,
  });

  final KeyValueStore backedUp;
  final KeyValueStore deviceLocal;
  final KeyValueStore session;

  KeyValueStore operator [](PrefStore store) => switch (store) {
    PrefStore.backedUp => backedUp,
    PrefStore.deviceLocal => deviceLocal,
    PrefStore.session => session,
  };
}

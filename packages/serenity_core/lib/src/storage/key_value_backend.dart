/// The platform preferences file, as the stores see it. Its one adapter,
/// `SharedPreferencesBackend`, passes calls straight to
/// `SharedPreferencesWithCache`; tests use `MemoryKeyValueBackend`.
///
/// Writes may throw; `KeyValueStoreOpener`'s stores turn that into a `Result`.
abstract interface class KeyValueBackend {
  Set<String> get keys;

  Object? get(String key);

  Future<void> setBool(String key, bool value);

  Future<void> setInt(String key, int value);

  Future<void> setDouble(String key, double value);

  Future<void> setString(String key, String value);

  Future<void> remove(String key);
}

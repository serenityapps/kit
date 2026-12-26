import '../architecture/log.dart';
import '../architecture/result.dart';
import '../native/open_shared_preferences.dart';
import 'key_value_backend.dart';
import 'key_value_store.dart';

/// Opens an app's three [KeyValueStores] once, in `main`, before `runApp`.
///
/// For now all three share one preferences file: [PrefStore.deviceLocal] and
/// [PrefStore.session] keep their keys under their own prefixes. PLT-20 moves
/// them into backup-excluded files of their own; the API stays the same.
class KeyValueStoreOpener {
  /// [now] is the wall clock (`clock.now`); the session store stamps each
  /// write with it and [open] compares that stamp with [sessionMaxAge].
  KeyValueStoreOpener({
    required DateTime Function() now,
    Future<KeyValueBackend> Function() openBackend = openSharedPreferences,
    this.sessionMaxAge = const Duration(hours: 1),
  }) : _now = now,
       _openBackend = openBackend;

  /// Key prefix of the device-local store inside the shared file.
  static const deviceLocalPrefix = 'serenity.deviceLocal.';

  /// Key prefix of the session store inside the shared file.
  static const sessionPrefix = 'serenity.session.';

  /// When the session store was last written, in ms since the epoch.
  static const sessionWrittenAtKey = 'serenity.sessionWrittenAt';

  /// Session state whose last write is older than this is cleared by [open].
  final Duration sessionMaxAge;

  final DateTime Function() _now;
  final Future<KeyValueBackend> Function() _openBackend;

  /// Loads the stores into memory and clears stale session state.
  Future<Result<KeyValueStores>> open() async {
    final KeyValueBackend backend;
    try {
      backend = await _openBackend();
    } on Exception catch (e, s) {
      Log.error('Preferences could not be opened', e, s);
      return Result.error(e, s);
    }
    await _expireSession(backend);
    return Result.ok(
      KeyValueStores(
        backedUp: _BackendStore(backend, ''),
        deviceLocal: _BackendStore(backend, deviceLocalPrefix),
        session: _BackendStore(backend, sessionPrefix, stamp: _now),
      ),
    );
  }

  Future<void> _expireSession(KeyValueBackend backend) async {
    final keys = backend.keys
        .where((k) => k.startsWith(sessionPrefix) || k == sessionWrittenAtKey)
        .toList();
    if (keys.isEmpty) return;
    final writtenAt = backend.get(sessionWrittenAtKey);
    if (writtenAt is int) {
      final age = _now().difference(
        DateTime.fromMillisecondsSinceEpoch(writtenAt),
      );
      // A stamp in the future means the clock moved back: treat it as stale.
      if (!age.isNegative && age <= sessionMaxAge) return;
    }
    try {
      for (final key in keys) {
        await backend.remove(key);
      }
      Log.info('Session state cleared: last written over $sessionMaxAge ago');
    } on Exception catch (e, s) {
      Log.warn('Session state could not be cleared', e, s);
    }
  }
}

/// One store's view of the shared file: its keys carry [_prefix].
class _BackendStore implements KeyValueStore {
  _BackendStore(this._backend, this._prefix, {DateTime Function()? stamp})
    : _stamp = stamp;

  final KeyValueBackend _backend;
  final String _prefix;

  /// Set for the session store: every write also records when it happened.
  final DateTime Function()? _stamp;

  @override
  Object? get(String key) => _backend.get('$_prefix$key');

  @override
  Future<Result<void>> setBool(String key, bool value) =>
      _write(key, (k) => _backend.setBool(k, value));

  @override
  Future<Result<void>> setInt(String key, int value) =>
      _write(key, (k) => _backend.setInt(k, value));

  @override
  Future<Result<void>> setDouble(String key, double value) =>
      _write(key, (k) => _backend.setDouble(k, value));

  @override
  Future<Result<void>> setString(String key, String value) =>
      _write(key, (k) => _backend.setString(k, value));

  @override
  Future<Result<void>> remove(String key) => _write(key, _backend.remove);

  Future<Result<void>> _write(
    String key,
    Future<void> Function(String fullKey) write,
  ) async {
    final fullKey = '$_prefix$key';
    try {
      await write(fullKey);
      final stamp = _stamp;
      if (stamp != null) {
        await _backend.setInt(
          KeyValueStoreOpener.sessionWrittenAtKey,
          stamp().millisecondsSinceEpoch,
        );
      }
      return const Result.ok(null);
    } on Exception catch (e, s) {
      // The key names a setting, never user content, so it may be logged.
      Log.warn('Preference write failed: $fullKey', e, s);
      return Result.error(e, s);
    }
  }
}

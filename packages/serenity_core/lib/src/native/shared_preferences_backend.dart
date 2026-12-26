import 'package:shared_preferences/shared_preferences.dart';

import '../storage/key_value_backend.dart';

/// Adapter: [KeyValueBackend] on [SharedPreferencesWithCache]. No logic, no
/// `@override` lines, so it stays within the 20-line cap for native ports.
class SharedPreferencesBackend implements KeyValueBackend {
  SharedPreferencesBackend(this._p);
  final SharedPreferencesWithCache _p;
  Set<String> get keys => _p.keys;
  Object? get(String key) => _p.get(key);
  Future<void> setBool(String key, bool value) => _p.setBool(key, value);
  Future<void> setInt(String key, int value) => _p.setInt(key, value);
  Future<void> setDouble(String key, double value) => _p.setDouble(key, value);
  Future<void> setString(String key, String value) => _p.setString(key, value);
  Future<void> remove(String key) => _p.remove(key);
}

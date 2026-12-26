// Pref keys: no literals into the store, names are lowerCamelCase literals.
// ignore_for_file: undefined_identifier

const base = 'units';

/// Breaks the rules four ways; the last key is fine.
void keys(dynamic store, String name) {
  store.setString('rawKey', 'x');
  const PrefKey<int>('Bad_Name', fallback: 0);
  PrefKey<int>('$base.lastRun', fallback: 0);
  PrefKey<String>(name, fallback: '');
  const PrefKey<List<int>>('okName', fallback: []);
}

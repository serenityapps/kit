import 'prefs.dart';

/// Keys are const lowerCamelCase literals.
const lastRun = PrefKey<int>('lastRun', fallback: 0);
const favourites = PrefKey<Map<String, List<int>>>(
  'favouriteUnits',
  fallback: {},
);

/// Reads with a key object, never a literal.
String? read(KeyValueStore store, String key) => store.getString(key);

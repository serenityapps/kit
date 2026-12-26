import 'package:shared_preferences/shared_preferences.dart';

import '../storage/key_value_backend.dart';
import 'shared_preferences_backend.dart';

/// Port: opens the preferences file and loads it into memory.
Future<KeyValueBackend> openSharedPreferences() async =>
    SharedPreferencesBackend(
      await SharedPreferencesWithCache.create(
        cacheOptions: const SharedPreferencesWithCacheOptions(),
      ),
    );

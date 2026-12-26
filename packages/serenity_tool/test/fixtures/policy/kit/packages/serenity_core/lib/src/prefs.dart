import 'package:serenity_ui/serenity_ui.dart';

/// A typed preference key; this file may build keys from variables.
class PrefKey<T> {
  const PrefKey(this.name, {required this.fallback});

  final String name;
  final T fallback;

  PrefKey<T> renamed(String other) => PrefKey(other, fallback: fallback);
}

/// String-keyed store; implementations pass keys through.
abstract interface class KeyValueStore {
  String? getString(String key);
}

/// Unused here; keeps the ui import meaningful.
typedef ButtonFactory = SerenityButton Function();

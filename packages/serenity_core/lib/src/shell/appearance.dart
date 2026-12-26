import 'package:flutter/foundation.dart';
import 'package:serenity_ui/serenity_ui.dart';

import '../architecture/result.dart';
import '../storage/pref_codec.dart';
import '../storage/prefs.dart';

/// The user's Settings → Appearance choice, kept in backed-up prefs.
/// [SerenityShell] listens to it and passes it to [SerenityApp].
class AppearanceSettings extends ChangeNotifier
    implements ValueListenable<SerenityAppearance> {
  AppearanceSettings(this._prefs);

  /// `<app>.v1.appearance`; follows the system by default.
  static const key = PrefKey<SerenityAppearance>(
    'appearance',
    version: 1,
    fallback: SerenityAppearance.system,
    codec: EnumByNameCodec<SerenityAppearance>(SerenityAppearance.values),
  );

  final Prefs _prefs;

  @override
  SerenityAppearance get value => _prefs.read(key);

  /// Stores [appearance] and notifies listeners when the write worked.
  Future<Result<void>> set(SerenityAppearance appearance) async {
    final written = await _prefs.write(key, appearance);
    if (written is Ok<void>) notifyListeners();
    return written;
  }
}

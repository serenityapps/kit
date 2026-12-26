import 'architecture/result.dart';
import 'storage/pref_codec.dart';
import 'storage/prefs.dart';

/// What the user picked on the one-time support notice.
enum SupportChoice { support, rate, decline }

/// Decides when the one-time support notice appears and remembers the answer.
///
/// The notice shows once, ever, after [threshold] of foreground use counted
/// across sessions. Any answer, or dismissing it, retires it for good.
class SupportPromptController {
  SupportPromptController(
    this._prefs, {
    this.threshold = const Duration(minutes: 10),
  });

  /// Foreground use so far, in milliseconds.
  static const usageKey = PrefKey<int>(
    'supportUsageMs',
    version: 1,
    fallback: 0,
    codec: PrefCodec.integer,
  );

  static const shownKey = PrefKey<bool>(
    'supportPromptShown',
    version: 1,
    fallback: false,
    codec: PrefCodec.boolean,
  );

  static const choiceKey = PrefKey<SupportChoice?>(
    'supportPromptChoice',
    version: 1,
    fallback: null,
    codec: EnumByNameCodec<SupportChoice?>(SupportChoice.values),
  );

  final Prefs _prefs;
  final Duration threshold;

  Duration get usage => Duration(milliseconds: _prefs.read(usageKey));

  bool get alreadyShown => _prefs.read(shownKey);

  SupportChoice? get choice => _prefs.read(choiceKey);

  /// Adds foreground time. Call with the length of each foreground stretch.
  Future<Result<void>> addUsage(Duration elapsed) async {
    if (elapsed.isNegative || elapsed == Duration.zero) {
      return const Result.ok(null);
    }
    return _prefs.write(usageKey, (usage + elapsed).inMilliseconds);
  }

  /// True when the notice should appear now.
  bool get shouldShow => !alreadyShown && usage >= threshold;

  /// Marks the notice as shown. Call before displaying it, so a crash or
  /// force-quit can never make it appear twice.
  Future<Result<void>> markShown() => _prefs.write(shownKey, true);

  /// Marks the notice as shown and stores [choice]. Stops at the first
  /// failed write and returns it.
  Future<Result<void>> recordChoice(SupportChoice choice) async {
    final shown = await markShown();
    if (shown is Error<void>) return shown;
    return _prefs.write(choiceKey, choice);
  }
}

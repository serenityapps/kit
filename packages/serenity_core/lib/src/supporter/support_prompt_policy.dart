import 'package:serenity_time/serenity_time.dart';

import '../architecture/result.dart';
import '../storage/pref_codec.dart';
import '../storage/prefs.dart';

/// What the user did with the supporter card. Ignoring it (leaving the
/// screen or closing the app) is [declined] (PLATFORM §7.5 b).
enum SupportChoice { support, rate, declined }

/// When the unrequested supporter card may appear (PLATFORM §7.5,
/// ANTI-FEATURES "Our supporter prompt" fixes 1–6):
///
/// - at least [minUsage] of foreground use in all;
/// - at least the [minSessions]th session, on at least [minDays] different
///   days, and never on the install day;
/// - never to a supporter, never while the store has no price (offline: the
///   card waits), never when the app declares no card
///   (`serenity.yaml supporter.card: false`, [cardEnabled]);
/// - shown in one session only: [markShown] retires it, so leaving or
///   closing without answering counts as "No thanks";
/// - only at the idle moment the screen declares
///   ([SupportPromptSlot.isIdle]).
///
/// Everything is kept in backed-up prefs, so restoring a phone never shows
/// the card again.
class SupportPromptPolicy {
  SupportPromptPolicy({
    required Prefs prefs,
    required Clock clock,
    this.cardEnabled = true,
    this.minUsage = const Duration(minutes: 10),
    this.minSessions = 3,
    this.minDays = 2,
  }) : _prefs = prefs,
       _clock = clock;

  static const usageKey = PrefKey<int>(
    'supportUsageMs',
    version: 1,
    fallback: 0,
    codec: PrefCodec.integer,
  );
  static const sessionsKey = PrefKey<int>(
    'supportSessions',
    version: 1,
    fallback: 0,
    codec: PrefCodec.integer,
  );
  static const daysKey = PrefKey<int>(
    'supportDays',
    version: 1,
    fallback: 0,
    codec: PrefCodec.integer,
  );

  /// Local calendar date (`YYYY-MM-DD`) of the first session.
  static const firstDayKey = PrefKey<String>(
    'supportFirstDay',
    version: 1,
    fallback: '',
    codec: PrefCodec.string,
  );

  /// Local calendar date of the latest session.
  static const lastDayKey = PrefKey<String>(
    'supportLastDay',
    version: 1,
    fallback: '',
    codec: PrefCodec.string,
  );

  /// The card was shown (and so answered, or ignored = declined).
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

  /// False when the app shows no unrequested card (meds, Q10): Settings
  /// rows only.
  final bool cardEnabled;
  final Duration minUsage;
  final int minSessions;
  final int minDays;

  final Prefs _prefs;
  final Clock _clock;

  Duration get usage => Duration(milliseconds: _prefs.read(usageKey));
  int get sessions => _prefs.read(sessionsKey);
  int get days => _prefs.read(daysKey);
  bool get shown => _prefs.read(shownKey);
  SupportChoice? get choice => _prefs.read(choiceKey);

  String get _today {
    final d = _clock.now().toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year.toString().padLeft(4, '0')}-${two(d.month)}-'
        '${two(d.day)}';
  }

  /// Counts a session (a cold start, or a return after a long time in the
  /// background; `UsageTracker` decides) and the day it falls on. Stops at
  /// the first failed write.
  Future<Result<void>> startSession() async {
    final today = _today;
    final writes = <Future<Result<void>> Function()>[
      () => _prefs.write(sessionsKey, sessions + 1),
      if (_prefs.read(firstDayKey).isEmpty)
        () => _prefs.write(firstDayKey, today),
      if (_prefs.read(lastDayKey) != today) ...[
        () => _prefs.write(daysKey, days + 1),
        () => _prefs.write(lastDayKey, today),
      ],
    ];
    for (final write in writes) {
      final result = await write();
      if (result is Error<void>) return result;
    }
    return const Result.ok(null);
  }

  /// Adds a stretch of foreground time.
  Future<Result<void>> addUsage(Duration elapsed) async {
    if (elapsed <= Duration.zero) return const Result.ok(null);
    return _prefs.write(usageKey, (usage + elapsed).inMilliseconds);
  }

  /// The rules that don't depend on the moment: card on, not shown before,
  /// enough use, sessions and days, not the install day.
  bool get eligible =>
      cardEnabled &&
      !shown &&
      usage >= minUsage &&
      sessions >= minSessions &&
      days >= minDays &&
      _prefs.read(firstDayKey) != _today;

  /// Whether the card may appear now.
  bool shouldShow({
    required bool isSupporter,
    required bool storeHasPrice,
    required bool idle,
  }) => eligible && !isSupporter && storeHasPrice && idle;

  /// Retires the card before it appears, as "No thanks": ignoring it counts
  /// as declining (§7.5 b), and a crash can't show it twice.
  Future<Result<void>> markShown() async {
    final shownWrite = await _prefs.write(shownKey, true);
    if (shownWrite is Error<void>) return shownWrite;
    return _prefs.write(choiceKey, SupportChoice.declined);
  }

  /// Stores the button the user pressed.
  Future<Result<void>> recordChoice(SupportChoice choice) =>
      _prefs.write(choiceKey, choice);
}

import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_core/testing.dart';
import 'package:serenity_time/testing.dart';

/// Install day 1 March 2026, 09:00 local.
FakeClock _clock() => FakeClock(start: DateTime(2026, 3, 1, 9));

/// A policy whose every rule but the day/time ones is met: 3 sessions, 2
/// days, 10 minutes, and the clock is on the day after install.
Future<SupportPromptPolicy> _ready(
  FakeClock clock, {
  Prefs? prefs,
  bool card = true,
}) async {
  final policy = SupportPromptPolicy(
    prefs: prefs ?? memoryPrefs(),
    clock: clock,
    cardEnabled: card,
  );
  await policy.startSession();
  await policy.startSession();
  clock.elapse(const Duration(days: 1));
  await policy.startSession();
  await policy.addUsage(const Duration(minutes: 10));
  return policy;
}

bool _show(
  SupportPromptPolicy p, {
  bool supporter = false,
  bool price = true,
  bool idle = true,
}) => p.shouldShow(isSupporter: supporter, storeHasPrice: price, idle: idle);

void main() {
  test('shows once every rule holds', () async {
    final policy = await _ready(_clock());
    expect(policy.sessions, 3);
    expect(policy.days, 2);
    expect(policy.eligible, isTrue);
    expect(_show(policy), isTrue);
  });

  test('needs 10 minutes of use in all', () async {
    final clock = _clock();
    final policy = SupportPromptPolicy(prefs: memoryPrefs(), clock: clock);
    for (var i = 0; i < 3; i++) {
      await policy.startSession();
      clock.elapse(const Duration(days: 1));
    }
    await policy.addUsage(const Duration(minutes: 9, seconds: 59));
    await policy.addUsage(Duration.zero);
    await policy.addUsage(const Duration(seconds: -5));
    expect(_show(policy), isFalse);
    await policy.addUsage(const Duration(seconds: 1));
    expect(_show(policy), isTrue);
  });

  test('needs the 3rd session', () async {
    final clock = _clock();
    final policy = SupportPromptPolicy(prefs: memoryPrefs(), clock: clock);
    await policy.startSession();
    clock.elapse(const Duration(days: 1));
    await policy.startSession();
    await policy.addUsage(const Duration(hours: 1));
    expect(_show(policy), isFalse);
    await policy.startSession();
    expect(_show(policy), isTrue);
  });

  test('needs a 2nd distinct day, and never the install day', () async {
    final clock = _clock();
    final policy = SupportPromptPolicy(prefs: memoryPrefs(), clock: clock);
    for (var i = 0; i < 5; i++) {
      await policy.startSession();
    }
    await policy.addUsage(const Duration(hours: 1));
    expect(policy.days, 1);
    clock.elapse(const Duration(days: 1)); // a new day, but no session on it
    expect(_show(policy), isFalse);
    await policy.startSession();
    expect(policy.days, 2);
    expect(_show(policy), isTrue);
  });

  test('install day stays excluded even with two days counted', () async {
    // Sessions on 1 and 2 March; the clock goes back to the install day
    // (time zone change): still not shown.
    final prefs = memoryPrefs();
    final policy = await _ready(_clock(), prefs: prefs);
    expect(_show(policy), isTrue);
    final back = SupportPromptPolicy(prefs: prefs, clock: _clock());
    expect(_show(back), isFalse);
  });

  test('waits for an idle moment and for the price (offline)', () async {
    final policy = await _ready(_clock());
    expect(_show(policy, idle: false), isFalse);
    expect(_show(policy, price: false), isFalse);
  });

  test('never to supporters', () async {
    final policy = await _ready(_clock());
    expect(_show(policy, supporter: true), isFalse);
  });

  test('card: false shows nothing, ever', () async {
    final policy = await _ready(_clock(), card: false);
    expect(policy.eligible, isFalse);
    expect(_show(policy), isFalse);
  });

  test('one session only: shown counts as No thanks until answered', () async {
    final clock = _clock();
    final prefs = memoryPrefs();
    final policy = await _ready(clock, prefs: prefs);
    expect(await policy.markShown(), isA<Ok<void>>());
    expect(policy.choice, SupportChoice.declined); // ignored = No thanks
    expect(_show(policy), isFalse);

    // A later session, days later, a fresh object on the same backed-up prefs.
    clock.elapse(const Duration(days: 30));
    final later = SupportPromptPolicy(prefs: prefs, clock: clock);
    await later.startSession();
    expect(later.shown, isTrue);
    expect(_show(later), isFalse);
  });

  test('an answer replaces the implied No thanks', () async {
    final policy = await _ready(_clock());
    await policy.markShown();
    await policy.recordChoice(SupportChoice.support);
    expect(policy.choice, SupportChoice.support);
    expect(_show(policy), isFalse);
  });

  test('failed writes stop and report', () async {
    final stores = memoryKeyValueStores();
    final policy = SupportPromptPolicy(
      prefs: memoryPrefs(stores: stores),
      clock: _clock(),
    );
    (stores.backedUp as MemoryKeyValueStore).writeError = Exception('full');
    expect(await policy.startSession(), isA<Error<void>>());
    expect(await policy.markShown(), isA<Error<void>>());
    expect(policy.sessions, 0);
  });
}

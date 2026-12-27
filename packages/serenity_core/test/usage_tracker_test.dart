import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_core/testing.dart';
import 'package:serenity_time/testing.dart';

SupportPromptPolicy _policy(FakeClock clock, {KeyValueStores? stores}) =>
    SupportPromptPolicy(
      prefs: memoryPrefs(stores: stores),
      clock: clock,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('counts only resumed time; start is a session', () async {
    final clock = FakeClock(start: DateTime(2026, 3, 1, 9));
    final policy = _policy(clock);
    final tracker = UsageTracker(policy, clock: clock);
    await tracker.start();
    expect(policy.sessions, 1);

    clock.elapse(const Duration(minutes: 3));
    tracker.didChangeAppLifecycleState(AppLifecycleState.paused);
    await Future<void>.delayed(Duration.zero);

    clock.elapse(const Duration(hours: 2)); // in background
    tracker.didChangeAppLifecycleState(AppLifecycleState.resumed);
    tracker.didChangeAppLifecycleState(AppLifecycleState.resumed); // repeat

    clock.elapse(const Duration(minutes: 7));
    await tracker.stop();

    expect(policy.usage, const Duration(minutes: 10));
    expect(policy.sessions, 2); // back after ≥ 30 min: a new session
  });

  test('a short trip to the background is the same session', () async {
    final clock = FakeClock(start: DateTime(2026, 3, 1, 9));
    final policy = _policy(clock);
    final tracker = UsageTracker(policy, clock: clock);
    await tracker.start();
    clock.elapse(const Duration(minutes: 1));
    tracker.didChangeAppLifecycleState(AppLifecycleState.hidden);
    clock.elapse(const Duration(minutes: 29));
    tracker.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await tracker.stop();
    expect(policy.sessions, 1);
  });

  test('checkpoint records time without stopping', () async {
    final clock = FakeClock();
    final policy = _policy(clock);
    final tracker = UsageTracker(policy, clock: clock);
    await tracker.start();

    clock.elapse(const Duration(minutes: 5));
    await tracker.checkpoint();
    expect(policy.usage, const Duration(minutes: 5));

    clock.elapse(const Duration(minutes: 1));
    await tracker.stop();
    expect(policy.usage, const Duration(minutes: 6));
    await tracker.checkpoint(); // nothing to add after stop
    await tracker.stop();
    expect(policy.usage, const Duration(minutes: 6));
  });

  test('quick pause and resume loses no time (G4)', () async {
    final clock = FakeClock();
    final policy = _policy(
      clock,
      stores: KeyValueStores(
        backedUp: _SlowStore(),
        deviceLocal: MemoryKeyValueStore(),
        session: MemoryKeyValueStore(),
      ),
    );
    final tracker = UsageTracker(policy, clock: clock);
    await tracker.start();

    // Two flushes start before the first write has landed.
    clock.elapse(const Duration(minutes: 2));
    tracker.didChangeAppLifecycleState(AppLifecycleState.inactive);
    tracker.didChangeAppLifecycleState(AppLifecycleState.resumed);
    clock.elapse(const Duration(minutes: 3));
    tracker.didChangeAppLifecycleState(AppLifecycleState.paused);

    await tracker.stop();
    expect(policy.usage, const Duration(minutes: 5));
  });

  test('checkpoint keeps the time its write takes', () async {
    final clock = FakeClock();
    final store = _GatedStore();
    final policy = _policy(clock, stores: _stores(store));
    final tracker = UsageTracker(policy, clock: clock);
    await tracker.start();

    clock.elapse(const Duration(minutes: 5));
    store.hold();
    final written = tracker.checkpoint();
    clock.elapse(const Duration(minutes: 2)); // the write is still pending
    store.release();
    await written;
    expect(policy.usage, const Duration(minutes: 5));

    clock.elapse(const Duration(minutes: 1));
    await tracker.stop();
    expect(policy.usage, const Duration(minutes: 8));
  });

  test('checkpoint pending across a pause counts no background time', () async {
    final clock = FakeClock(start: DateTime(2026, 3, 1, 9));
    final store = _GatedStore();
    final policy = _policy(clock, stores: _stores(store));
    final tracker = UsageTracker(policy, clock: clock);
    await tracker.start();

    clock.elapse(const Duration(minutes: 4));
    store.hold();
    final written = tracker.checkpoint();
    clock.elapse(const Duration(minutes: 1));
    tracker.didChangeAppLifecycleState(AppLifecycleState.paused);
    store.release();
    await written;

    clock.elapse(const Duration(hours: 1)); // in background
    await tracker.checkpoint(); // in the background: adds nothing
    expect(policy.usage, const Duration(minutes: 5));
    tracker.didChangeAppLifecycleState(AppLifecycleState.resumed);
    clock.elapse(const Duration(minutes: 2));
    await tracker.stop();
    expect(policy.usage, const Duration(minutes: 7));
    expect(policy.sessions, 2); // back after an hour: a new session
  });

  test('a failed write does not block the next ones', () async {
    final clock = FakeClock();
    final stores = memoryKeyValueStores();
    final policy = _policy(clock, stores: stores);
    final tracker = UsageTracker(policy, clock: clock);
    (stores.backedUp as MemoryKeyValueStore).writeError = Exception('full');
    await tracker.start();
    (stores.backedUp as MemoryKeyValueStore).writeError = null;
    clock.elapse(const Duration(minutes: 4));
    await tracker.stop();
    expect(policy.usage, const Duration(minutes: 4));
  });
}

KeyValueStores _stores(KeyValueStore backedUp) => KeyValueStores(
  backedUp: backedUp,
  deviceLocal: MemoryKeyValueStore(),
  session: MemoryKeyValueStore(),
);

/// A store whose int writes wait while [hold] is on, until [release].
class _GatedStore extends MemoryKeyValueStore {
  Completer<void>? _gate;

  void hold() => _gate = Completer<void>();

  void release() => _gate?.complete();

  @override
  Future<Result<void>> setInt(String key, int value) async {
    await _gate?.future;
    return super.setInt(key, value);
  }
}

/// A store whose int writes land only after a delay, like a disk-backed one.
class _SlowStore extends MemoryKeyValueStore {
  @override
  Future<Result<void>> setInt(String key, int value) => Future.delayed(
    const Duration(milliseconds: 5),
    () => super.setInt(key, value),
  );
}

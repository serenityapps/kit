import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_core/testing.dart';
import 'package:serenity_time/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('counts only resumed time', () async {
    final clock = FakeClock();
    final controller = SupportPromptController(memoryPrefs());
    final tracker = UsageTracker(controller, clock: clock)..start();

    clock.elapse(const Duration(minutes: 3));
    tracker.didChangeAppLifecycleState(AppLifecycleState.paused);
    await Future<void>.delayed(Duration.zero);

    clock.elapse(const Duration(hours: 2)); // in background
    tracker.didChangeAppLifecycleState(AppLifecycleState.resumed);

    clock.elapse(const Duration(minutes: 7));
    await tracker.stop();

    expect(controller.usage, const Duration(minutes: 10));
    expect(controller.shouldShow, isTrue);
  });

  test('checkpoint records time without stopping', () async {
    final clock = FakeClock();
    final controller = SupportPromptController(memoryPrefs());
    final tracker = UsageTracker(controller, clock: clock)..start();

    clock.elapse(const Duration(minutes: 5));
    await tracker.checkpoint();
    expect(controller.usage, const Duration(minutes: 5));

    clock.elapse(const Duration(minutes: 1));
    await tracker.stop();
    expect(controller.usage, const Duration(minutes: 6));
  });

  test('quick pause and resume loses no time (G4)', () async {
    final clock = FakeClock();
    final controller = SupportPromptController(
      memoryPrefs(
        stores: KeyValueStores(
          backedUp: _SlowStore(),
          deviceLocal: MemoryKeyValueStore(),
          session: MemoryKeyValueStore(),
        ),
      ),
    );
    final tracker = UsageTracker(controller, clock: clock)..start();

    // Two flushes start before the first write has landed.
    clock.elapse(const Duration(minutes: 2));
    tracker.didChangeAppLifecycleState(AppLifecycleState.inactive);
    tracker.didChangeAppLifecycleState(AppLifecycleState.resumed);
    clock.elapse(const Duration(minutes: 3));
    tracker.didChangeAppLifecycleState(AppLifecycleState.paused);

    await tracker.stop();
    expect(controller.usage, const Duration(minutes: 5));
  });
}

/// A store whose int writes land only after a delay, like a disk-backed one.
class _SlowStore extends MemoryKeyValueStore {
  @override
  Future<Result<void>> setInt(String key, int value) => Future.delayed(
    const Duration(milliseconds: 5),
    () => super.setInt(key, value),
  );
}

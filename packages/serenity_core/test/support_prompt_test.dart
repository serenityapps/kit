import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_core/testing.dart';

void main() {
  late KeyValueStores stores;
  late Prefs prefs;
  late SupportPromptController controller;

  setUp(() {
    stores = memoryKeyValueStores();
    prefs = memoryPrefs(stores: stores);
    controller = SupportPromptController(prefs);
  });

  test('does not show before 10 minutes of use', () async {
    await controller.addUsage(const Duration(minutes: 9, seconds: 59));
    expect(controller.shouldShow, isFalse);
  });

  test('shows at 10 minutes summed across sessions', () async {
    await controller.addUsage(const Duration(minutes: 4));
    await SupportPromptController(prefs).addUsage(const Duration(minutes: 6));
    expect(SupportPromptController(prefs).shouldShow, isTrue);
  });

  test('never shows again once shown, even without an answer', () async {
    await controller.addUsage(const Duration(minutes: 30));
    await controller.markShown();
    expect(SupportPromptController(prefs).shouldShow, isFalse);
  });

  test('records each choice and retires the notice', () async {
    for (final choice in SupportChoice.values) {
      final c = SupportPromptController(memoryPrefs());
      await c.addUsage(const Duration(minutes: 10));
      await c.recordChoice(choice);
      expect(c.choice, choice);
      expect(c.shouldShow, isFalse);
    }
  });

  test('ignores negative and zero durations', () async {
    await controller.addUsage(const Duration(minutes: -5));
    await controller.addUsage(Duration.zero);
    expect(controller.usage, Duration.zero);
  });

  test('unknown stored choice reads as null', () async {
    await stores.backedUp.setString('test.v1.supportPromptChoice', 'bogus');
    expect(controller.choice, isNull);
  });

  test('keys follow <app>.v<N>.<name>', () async {
    await controller.addUsage(const Duration(seconds: 1));
    await controller.recordChoice(SupportChoice.rate);
    expect((stores.backedUp as MemoryKeyValueStore).values, {
      'test.v1.supportUsageMs': 1000,
      'test.v1.supportPromptShown': true,
      'test.v1.supportPromptChoice': 'rate',
    });
  });

  test('a failed write is returned, and recordChoice stops there', () async {
    const failure = FormatException('disk full');
    (stores.backedUp as MemoryKeyValueStore).writeError = failure;
    expect(
      await controller.addUsage(const Duration(minutes: 1)),
      isA<Error<void>>(),
    );
    final result = await controller.recordChoice(SupportChoice.support);
    expect((result as Error<void>).error, failure);
    expect(controller.choice, isNull);
    expect(controller.alreadyShown, isFalse);
  });

  test('zero usage is a no-op that succeeds', () async {
    expect(await controller.addUsage(Duration.zero), isA<Ok<void>>());
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_sensors/serenity_sensors.dart';

void main() {
  test('turns on strictly above enter and off strictly below exit', () {
    final h = Hysteresis(enter: 65, exit: 55);
    expect(h.isOn, isFalse);
    expect(<double>[60, 65, 65.01].map(h.update), [false, false, true]);
    expect(<double>[64, 55, 55.5].map(h.update), [true, true, true]);
    expect(h.update(54.99), isFalse);
    expect(h.update(64.99), isFalse);
    expect(h.isOn, isFalse);
  });

  test('values that hover inside the band never flip it', () {
    final h = Hysteresis(enter: 10, exit: 5);
    final states = [for (var i = 0; i < 200; i++) h.update(5 + (i % 6))];
    expect(states.every((s) => !s), isTrue);
    h.update(11);
    final after = [for (var i = 0; i < 200; i++) h.update(5 + (i % 6))];
    expect(after.every((s) => s), isTrue);
  });

  test('initial state and reset', () {
    final h = Hysteresis(enter: 1, exit: -1, initial: true);
    expect(h.isOn, isTrue);
    expect(h.initial, isTrue);
    expect(h.update(0), isTrue);
    expect(h.update(-2), isFalse);
    h.reset();
    expect(h.isOn, isTrue);
    expect((h.enter, h.exit), (1, -1));
  });

  test('rejects thresholds out of order and non-finite numbers', () {
    expect(() => Hysteresis(enter: 5, exit: 5), throwsArgumentError);
    expect(() => Hysteresis(enter: 5, exit: 6), throwsArgumentError);
    expect(() => Hysteresis(enter: double.nan, exit: 0), throwsArgumentError);
    expect(
      () => Hysteresis(enter: 1, exit: double.negativeInfinity),
      throwsArgumentError,
    );
    final h = Hysteresis(enter: 1, exit: 0);
    expect(() => h.update(double.nan), throwsArgumentError);
    expect(h.isOn, isFalse);
  });
}

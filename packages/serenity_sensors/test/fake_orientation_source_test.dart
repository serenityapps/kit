import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_sensors/serenity_sensors.dart';
import 'package:serenity_sensors/testing.dart';
import 'package:serenity_time/testing.dart';

import 'support.dart';

GravitySample _g(double y, int t) => GravitySample(Vector3(0, y, 1), ms(t));

void main() {
  late FakeOrientationSource source;

  setUp(() => source = FakeOrientationSource());
  tearDown(() => source.dispose());

  test('availability and rate are reported and recorded', () async {
    expect(await source.availability(), SensorAvailability.all);
    source.reportedAvailability = SensorAvailability.none;
    expect(await source.availability(), SensorAvailability.none);
    expect(source.availabilityCalls, 2);
    expect(source.rate, isNull);
    source
      ..setRate(SensorRate.ui)
      ..setRate(SensorRate.economy);
    expect(source.rates, [SensorRate.ui, SensorRate.economy]);
    expect(source.rate, SensorRate.economy);
  });

  test('records sensor starts and stops per stream', () async {
    expect((source.starts, source.stops), (0, 0));
    final a = source.tilt.listen((_) {});
    final b = source.tilt.listen((_) {});
    final c = source.rawGravity.listen((_) {});
    final d = source.heading.listen((_) {});
    expect(
      (source.tiltActive, source.rawGravityActive, source.headingActive),
      (true, true, true),
    );
    expect(source.starts, 3);
    await a.cancel();
    expect((source.tiltActive, source.stops), (true, 0));
    await b.cancel();
    await c.cancel();
    await d.cancel();
    expect(
      (source.tiltActive, source.rawGravityActive, source.headingActive),
      (false, false, false),
    );
    expect(source.stops, 3);
  });

  test('gravity goes to rawGravity as is and to tilt unsmoothed by default; '
      'samples without a listener are dropped', () async {
    source.emitGravity(_g(1, 0)); // nobody listens yet
    final raw = <GravitySample>[];
    final tilt = <TiltReading>[];
    final subs = [
      source.rawGravity.listen(raw.add),
      source.tilt.listen(tilt.add),
    ];
    source
      ..emitGravity(_g(1, 10))
      ..emitGravity(_g(0, 20));
    await pumpEventQueue();
    expect(raw, [_g(1, 10), _g(0, 20)]);
    expect(tilt.map((t) => t.pitch.round()), [45, 0]);
    expect(tilt.last, TiltReading.fromGravity(const Vector3(0, 0, 1), ms(20)));
    for (final s in subs) {
      await s.cancel();
    }
  });

  test('rawGravity alone does not run the tilt filter', () async {
    final filter = TiltFilter();
    final s = FakeOrientationSource(tiltFilter: filter);
    final sub = s.rawGravity.listen((_) {});
    s.emitGravity(_g(1, 0));
    expect(filter.reading, isNull);
    await sub.cancel();
    await s.dispose();
  });

  test('a smoothing filter is used and reset when tilt stops', () async {
    final filter = TiltFilter();
    final s = FakeOrientationSource(tiltFilter: filter);
    final sub = s.tilt.listen((_) {});
    s
      ..emitGravity(_g(0, 0))
      ..emitGravity(_g(1, 100));
    expect(filter.reading!.gravity.y, closeTo(0.632, 1e-3));
    await sub.cancel();
    expect(filter.reading, isNull);
    await s.dispose();
  });

  test('errors go to the streams of their sensor', () async {
    final errors = <String, List<Object>>{'tilt': [], 'raw': [], 'heading': []};
    final subs = [
      source.tilt.listen(null, onError: errors['tilt']!.add),
      source.rawGravity.listen(null, onError: errors['raw']!.add),
      source.heading.listen(null, onError: errors['heading']!.add),
    ];
    const g = SensorUnavailable(SensorKind.gravity, SensorFailure.stopped);
    const h = SensorUnavailable(SensorKind.heading, SensorFailure.missing);
    source
      ..emitError(g)
      ..emitError(h);
    await pumpEventQueue();
    expect(errors, {
      'tilt': [g],
      'raw': [g],
      'heading': [h],
    });
    for (final s in subs) {
      await s.cancel();
    }
  });

  test('play emits a fixture in timestamp order on each stream', () async {
    final gravity = <int>[];
    final headings = <int>[];
    final subs = [
      source.rawGravity.listen((g) => gravity.add(g.timestamp.inMilliseconds)),
      source.heading.listen((h) => headings.add(h.timestamp.inMilliseconds)),
    ];
    source.play(
      SensorFixture(
        name: 'mixed',
        gravity: [_g(0, 20), _g(0, 0), _g(0, 10)],
        heading: [
          headingAt(0, timestamp: ms(10)),
          headingAt(0, timestamp: ms(0)),
        ],
      ),
    );
    await pumpEventQueue();
    expect(gravity, [0, 10, 20]);
    expect(headings, [0, 10]);
    for (final s in subs) {
      await s.cancel();
    }
  });

  test('replay emits at the samples own times on the clock', () async {
    final clock = FakeClock();
    final seen = <Duration>[];
    final sub = source.heading.listen((h) => seen.add(h.timestamp));
    var done = false;
    final f = fixture('wrap_359_0');
    final replay = source.replay(f, clock).then((_) => done = true);
    await pumpEventQueue();
    expect(seen, [f.heading.first.timestamp]);
    final start = f.heading.first.timestamp;
    final mid = f.heading[5].timestamp - start;
    clock.elapse(mid);
    await pumpEventQueue();
    expect(seen, f.heading.take(6).map((h) => h.timestamp).toList());
    expect(done, isFalse);
    clock.elapse(f.heading.last.timestamp - start - mid);
    await replay;
    await pumpEventQueue();
    expect(done, isTrue);
    expect(seen, f.heading.map((h) => h.timestamp).toList());
    await sub.cancel();
  });

  test('replay of an empty fixture completes at once', () async {
    await source.replay(const SensorFixture(name: 'empty'), FakeClock());
  });

  test('dispose closes every stream', () async {
    final s = FakeOrientationSource();
    var closed = 0;
    s.tilt.listen(null, onDone: () => closed++);
    s.rawGravity.listen(null, onDone: () => closed++);
    s.heading.listen(null, onDone: () => closed++);
    await s.dispose();
    expect(closed, 3);
  });
}

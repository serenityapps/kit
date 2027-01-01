import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_sensors/serenity_sensors.dart';
import 'package:serenity_sensors/src/native_orientation_source.dart';

/// A [SensorsPort] driven by the test, shaped like the EventChannel streams:
/// one broadcast stream per channel that counts platform listens.
final class FakeSensorsPort implements SensorsPort {
  FakeSensorsPort({this.answer = const {'gravity': true, 'heading': true}});

  /// What `availability` answers; an [Exception] is thrown instead.
  Object? answer;

  final rates = <String>[];
  Object? rateError;
  var gravityListens = 0;
  var gravityCancels = 0;
  var headingListens = 0;
  var availabilityCalls = 0;

  late final gravityEvents = StreamController<Object?>.broadcast(
    onListen: () => gravityListens++,
    onCancel: () => gravityCancels++,
  );
  late final headingEvents = StreamController<Object?>.broadcast(
    onListen: () => headingListens++,
  );

  Future<void> dispose() async {
    await gravityEvents.close();
    await headingEvents.close();
  }

  @override
  Stream<Object?> gravity() => gravityEvents.stream;

  @override
  Stream<Object?> heading() => headingEvents.stream;

  @override
  Future<Object?> availability() async {
    availabilityCalls++;
    final a = answer;
    if (a is Exception) throw a;
    return a;
  }

  @override
  Future<void> setRate(String rate) async {
    final e = rateError;
    if (e != null) throw e;
    rates.add(rate);
  }
}

Map<String, Object> gravityEvent(double x, double y, double z, int t) => {
  'x': x,
  'y': y,
  'z': z,
  't': t,
};

Map<String, Object> headingEvent({int accuracy = 3, int t = 1000}) => {
  'screenTop': 12.5,
  'backCamera': 192.5,
  'pitch': 35.0,
  'roll': -2.0,
  'accuracy': accuracy,
  'field': 48.25,
  't': t,
};

/// Lets the probe and the stream events through.
Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  late FakeSensorsPort port;
  late NativeOrientationSource source;

  setUp(() {
    port = FakeSensorsPort();
    source = NativeOrientationSource(
      port: port,
      tiltFilter: TiltFilter(timeConstant: Duration.zero),
    );
  });

  tearDown(() => port.dispose());

  group('rawGravity', () {
    test('decodes screen-frame gravity with the sensor time', () async {
      final got = <GravitySample>[];
      final sub = source.rawGravity.listen(got.add);
      await settle();
      port.gravityEvents
        ..add(gravityEvent(0, 0, 9.81, 1500))
        ..add({'x': 1, 'y': 2, 'z': 3, 't': 2500}); // ints are numbers too
      await settle();
      expect(got, [
        const GravitySample(Vector3(0, 0, 9.81), Duration(microseconds: 1500)),
        const GravitySample(Vector3(1, 2, 3), Duration(microseconds: 2500)),
      ]);
      await sub.cancel();
    });

    test('runs the platform stream only while listened to', () async {
      final a = source.rawGravity.listen((_) {});
      final b = source.rawGravity.listen((_) {});
      await settle();
      expect(port.gravityListens, 1);
      await a.cancel();
      expect(port.gravityCancels, 0);
      await b.cancel();
      expect(port.gravityCancels, 1);
      final c = source.rawGravity.listen((_) {});
      await settle();
      expect(port.gravityListens, 2);
      await c.cancel();
    });

    test('a listener gone before the probe answers starts nothing', () async {
      final sub = source.rawGravity.listen((_) {});
      await sub.cancel();
      await settle();
      expect(port.gravityListens, 0);
    });

    test('asks whether the native side exists only once', () async {
      final a = source.rawGravity.listen((_) {});
      final b = source.heading.listen((_) {});
      await settle();
      await a.cancel();
      await b.cancel();
      final c = source.rawGravity.listen((_) {});
      await settle();
      expect(port.availabilityCalls, 1);
      await c.cancel();
    });

    test(
      'a malformed event is a FormatException; later ones still come',
      () async {
        final got = <GravitySample>[];
        final errors = <Object>[];
        final sub = source.rawGravity.listen(got.add, onError: errors.add);
        await settle();
        port.gravityEvents
          ..add('nope')
          ..add({'x': 1.0, 'y': 2.0, 'z': 3.0, 't': 1.5})
          ..add(gravityEvent(0, 1, 0, 9));
        await settle();
        expect(errors, [isA<FormatException>(), isA<FormatException>()]);
        expect(got.single.timestamp, const Duration(microseconds: 9));
        await sub.cancel();
      },
    );
  });

  group('tilt', () {
    test('is rawGravity through the TiltFilter', () async {
      final got = <TiltReading>[];
      final sub = source.tilt.listen(got.add);
      await settle();
      port.gravityEvents.add(gravityEvent(0, 5.625, 8.033, 100));
      await settle();
      final expected = TiltReading.fromGravity(
        const Vector3(0, 5.625, 8.033),
        const Duration(microseconds: 100),
      );
      expect(got, [expected]);
      expect(got.single.pitch, closeTo(35, 0.01));
      await sub.cancel();
    });

    test('smooths with the default 100 ms filter', () async {
      source = NativeOrientationSource(port: port);
      final got = <TiltReading>[];
      final sub = source.tilt.listen(got.add);
      await settle();
      port.gravityEvents
        ..add(gravityEvent(0, 0, 9.81, 0))
        ..add(gravityEvent(0, 9.81, 0, 16667));
      await settle();
      expect(got, hasLength(2));
      expect(got.last.pitch, greaterThan(0));
      expect(got.last.pitch, lessThan(45));
      await sub.cancel();
    });

    test('shares the platform stream with rawGravity', () async {
      final raw = source.rawGravity.listen((_) {});
      final tilt = source.tilt.listen((_) {});
      await settle();
      expect(port.gravityListens, 1);
      await tilt.cancel();
      await raw.cancel();
      expect(port.gravityCancels, 1);
    });

    test('starts the filter again after the last listener leaves', () async {
      source = NativeOrientationSource(port: port);
      final first = source.tilt.listen((_) {});
      await settle();
      port.gravityEvents.add(gravityEvent(0, 0, 9.81, 0));
      await settle();
      await first.cancel();
      final got = <TiltReading>[];
      final second = source.tilt.listen(got.add);
      await settle();
      port.gravityEvents.add(gravityEvent(0, 9.81, 0, 10));
      await settle();
      expect(got.single.pitch, closeTo(90, 1e-9));
      await second.cancel();
    });

    test('carries the sensor errors', () async {
      final errors = <Object>[];
      final sub = source.tilt.listen((_) {}, onError: errors.add);
      await settle();
      port.gravityEvents.addError(PlatformException(code: 'stopped'));
      await settle();
      expect(errors, [
        const SensorUnavailable(SensorKind.gravity, SensorFailure.stopped),
      ]);
      await sub.cancel();
    });
  });

  group('heading', () {
    test('decodes both axes, pitch, roll, accuracy, field and time', () async {
      final got = <Heading>[];
      final sub = source.heading.listen(got.add);
      await settle();
      port.headingEvents.add(headingEvent());
      await settle();
      expect(got, [
        const Heading(
          headingScreenTop: 12.5,
          headingBackCamera: 192.5,
          pitch: 35,
          roll: -2,
          accuracy: HeadingAccuracy.high,
          fieldMicroTesla: 48.25,
          timestamp: Duration(microseconds: 1000),
        ),
      ]);
      expect(port.headingListens, 1);
      await sub.cancel();
    });

    test('maps the four accuracy levels', () async {
      final got = <HeadingAccuracy>[];
      final sub = source.heading.listen((h) => got.add(h.accuracy));
      await settle();
      for (final a in [4, 3, 2, 1, 0, -1]) {
        port.headingEvents.add(headingEvent(accuracy: a));
      }
      await settle();
      expect(got, [
        HeadingAccuracy.high,
        HeadingAccuracy.high,
        HeadingAccuracy.medium,
        HeadingAccuracy.low,
        HeadingAccuracy.unreliable,
        HeadingAccuracy.unreliable,
      ]);
      await sub.cancel();
    });

    test('platform errors become SensorUnavailable', () async {
      final errors = <Object>[];
      final sub = source.heading.listen((_) {}, onError: errors.add);
      await settle();
      port.headingEvents
        ..addError(PlatformException(code: 'missing', message: 'no compass'))
        ..addError(PlatformException(code: 'stopped', message: 'quiet'))
        ..addError(MissingPluginException());
      await settle();
      expect(errors, [
        const SensorUnavailable(
          SensorKind.heading,
          SensorFailure.missing,
          detail: 'no compass',
        ),
        const SensorUnavailable(
          SensorKind.heading,
          SensorFailure.stopped,
          detail: 'quiet',
        ),
        const SensorUnavailable(
          SensorKind.heading,
          SensorFailure.missing,
          detail: 'no native serenity_sensors on this platform',
        ),
      ]);
      await sub.cancel();
    });
  });

  group('no native side (iOS until PLT-18)', () {
    setUp(() => port.answer = MissingPluginException());

    test('every stream reports the sensor missing', () async {
      final errors = <Object>[];
      final subs = [
        source.rawGravity.listen((_) {}, onError: errors.add),
        source.tilt.listen((_) {}, onError: errors.add),
        source.heading.listen((_) {}, onError: errors.add),
      ];
      await settle();
      expect(errors, hasLength(3));
      expect(
        errors.cast<SensorUnavailable>().map((e) => (e.sensor, e.reason)),
        unorderedEquals([
          (SensorKind.gravity, SensorFailure.missing),
          (SensorKind.gravity, SensorFailure.missing),
          (SensorKind.heading, SensorFailure.missing),
        ]),
      );
      expect(port.gravityListens, 0);
      expect(port.headingListens, 0);
      for (final s in subs) {
        await s.cancel();
      }
    });

    test('availability is none', () async {
      expect(await source.availability(), SensorAvailability.none);
    });

    test('setRate does nothing and throws nothing', () async {
      port.rateError = MissingPluginException();
      source.setRate(SensorRate.economy);
      await settle();
      expect(port.rates, isEmpty);
    });
  });

  group('availability', () {
    test('decodes the native answer', () async {
      port.answer = {'gravity': true, 'heading': false};
      expect(
        await source.availability(),
        const SensorAvailability(gravity: true, heading: false),
      );
    });

    test(
      'a platform error while probing still counts as a native side',
      () async {
        port.answer = PlatformException(code: 'detached');
        final sub = source.rawGravity.listen((_) {});
        await settle();
        expect(port.gravityListens, 1);
        await sub.cancel();
      },
    );

    test('a malformed answer is a FormatException', () async {
      port.answer = {'gravity': 'yes', 'heading': true};
      await expectLater(source.availability(), throwsFormatException);
    });
  });

  test('setRate passes the rate name', () async {
    source
      ..setRate(SensorRate.economy)
      ..setRate(SensorRate.ui);
    await settle();
    expect(port.rates, ['economy', 'ui']);
  });

  group('sensorError', () {
    test('another platform code is a stop with the code in the detail', () {
      expect(
        sensorError(SensorKind.gravity, PlatformException(code: 'x')),
        const SensorUnavailable(
          SensorKind.gravity,
          SensorFailure.stopped,
          detail: 'x',
        ),
      );
      expect(
        sensorError(
          SensorKind.gravity,
          PlatformException(code: 'x', message: 'y'),
        ),
        const SensorUnavailable(
          SensorKind.gravity,
          SensorFailure.stopped,
          detail: 'x: y',
        ),
      );
    });

    test('other errors pass through', () {
      final error = StateError('bug');
      expect(sensorError(SensorKind.heading, error), same(error));
    });
  });

  group('decoders', () {
    test('reject missing and mistyped keys', () {
      expect(() => decodeGravity({'x': 1.0}), throwsFormatException);
      expect(() => decodeGravity(null), throwsFormatException);
      expect(
        () => decodeHeading({...headingEvent(), 'accuracy': 2.0}),
        throwsFormatException,
      );
      expect(
        () => decodeAvailability({'gravity': true}),
        throwsFormatException,
      );
    });
  });
}

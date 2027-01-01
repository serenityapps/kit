import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_sensors/serenity_sensors.dart';

/// The Dart half of the channel contract with the Android module
/// (SerenitySensorsPlugin.kt): channel names, method names and arguments.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const methods = MethodChannel('serenityapps/sensors');
  const gravity = EventChannel('serenityapps/sensors/gravity');
  const heading = EventChannel('serenityapps/sensors/heading');
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    messenger.setMockMethodCallHandler(methods, (call) async {
      calls.add(call);
      return call.method == 'availability'
          ? {'gravity': true, 'heading': true}
          : null;
    });
  });

  tearDown(() {
    messenger
      ..setMockMethodCallHandler(methods, null)
      ..setMockStreamHandler(gravity, null)
      ..setMockStreamHandler(heading, null);
  });

  test('availability and setRate go to serenityapps/sensors', () async {
    final source = NativeOrientationSource();
    expect(await source.availability(), SensorAvailability.all);
    source.setRate(SensorRate.economy);
    await Future<void>.delayed(Duration.zero);
    expect(calls.map((c) => c.method), ['availability', 'setRate']);
    expect(calls.first.arguments, isNull);
    expect(calls.last.arguments, {'rate': 'economy'});
  });

  test('gravity and heading come from their event channels', () async {
    messenger
      ..setMockStreamHandler(
        gravity,
        MockStreamHandler.inline(
          onListen: (_, sink) =>
              sink.success({'x': 0.0, 'y': 9.81, 'z': 0.0, 't': 5}),
        ),
      )
      ..setMockStreamHandler(
        heading,
        MockStreamHandler.inline(
          onListen: (_, sink) => sink.error(code: 'missing', message: 'none'),
        ),
      );
    final source = NativeOrientationSource();
    final g = await source.rawGravity.first;
    expect(g.g, const Vector3(0, 9.81, 0));
    await expectLater(
      source.heading.first,
      throwsA(
        const SensorUnavailable(
          SensorKind.heading,
          SensorFailure.missing,
          detail: 'none',
        ),
      ),
    );
  });
}

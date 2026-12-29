# serenity_sensors

Orientation, gravity and heading for serenityapps (PLATFORM §2.3, kit ADR 0005). Capability layer: imports
foundation only. Users: compass, level.

This is the Dart side (PLT-17a): the `OrientationSource` interface, its sample types, the pure-Dart helpers and the
fakes. The native sources come next and wrap no plugin: Android rotation vector, gravity and the accelerometer plus
magnetometer fallback (PLT-17b), iOS `CMDeviceMotion` with `.xMagneticNorthZVertical` (PLT-18). Until then apps build
and test on `FakeOrientationSource` (compass CMP-2, level LVL-2).

## Frame and angles

Every vector is in the device frame relative to the screen's current top: `x` toward the right edge, `y` toward the
top, `z` out of the screen. The native side remaps it by the display rotation, so landscape is never wrong in an
app. Gravity is in m/s² and points away from the ground, as an accelerometer at rest reports it: face up on a table
`(0, 0, 9.81)`, upright `(0, 9.81, 0)`.

- `pitch`: angle of the screen's top axis above the horizon, `[-90, 90]`. Flat 0, upright 90.
- `roll`: angle of the screen's right axis above the horizon, `[-90, 90]`. On the left long edge (right edge up) 90.
- Face up or down: the sign of `gravity.z` (both read pitch 0, roll 0).
- Headings: magnetic degrees `[0, 360)` clockwise from north, along both pointing axes. True north (WMM) is compass
  logic and stays in compass.
- Timestamps: the sensor event's time (`Duration`, monotonic). Only differences mean anything; window by them, never
  by arrival time or sample count.

## API

| Type | What it is |
| --- | --- |
| `OrientationSource` | `tilt` (`TiltReading`: pitch, roll, smoothed gravity, timestamp), `rawGravity` (`GravitySample`: unsmoothed `Vector3 g` + timestamp), `heading` (`Heading`), `availability()`, `setRate(SensorRate.ui \| economy)`. Sensors run while a stream has a listener. A missing or stalled sensor is a `SensorUnavailable(SensorKind, SensorFailure)` error on its streams, never a silent end |
| `Heading` | `headingScreenTop`, `headingBackCamera`, `pitch`, `roll`, `HeadingAccuracy` (high, medium, low, unreliable), `fieldMicroTesla`, `timestamp`; `along(axis)` |
| `PointingAxisSelector` | Picks `PointingAxis.backCamera` once `abs(pitch)` rises above 65°, `screenTop` again below 55°; inside the band the axis stays, so it never flaps (compass F2) |
| `Hysteresis` | The two-threshold switch under the selector: on above `enter`, off below `exit`, unchanged in between. Level's flat vs edge switch can use it too |
| `CircularSmoother` | Angle low-pass along the shortest turn, so 359° to 0° never swings through 180°. Weighted by the samples' own timestamps (`1 - e^(-dt/timeConstant)`), so it needs no clock and smooths the same at any rate |
| `TiltFilter` | Raw gravity to smoothed `TiltReading`: the same time-based low-pass on the vector, then pitch and roll; meant for the native-backed `tilt` stream (PLT-17b) |
| `TiltReading.fromGravity` | Pitch and roll of one gravity vector |

```dart
final selector = PointingAxisSelector();
final smoother = CircularSmoother(timeConstant: const Duration(milliseconds: 100));
source.heading.listen((h) {
  final axis = selector.select(h);
  final degrees = smoother.add(h.along(axis), h.timestamp);
  // show degrees; say "Pointing with the back of the phone" when axis is backCamera
});
```

## Testing

`package:serenity_sensors/testing.dart`:

- `FakeOrientationSource`: `emitGravity` (also feeds `tilt` through a `TiltFilter`, unsmoothed by default),
  `emitHeading`, `emitError`, `play(fixture)`, `replay(fixture, clock)` at the samples' own times on a `FakeClock`;
  records `availabilityCalls`, `rates`, `starts`, `stops` and which streams are active; `reportedAvailability` for the
  unsupported state.
- `SensorFixture`: JSON samples (`"v": 1`; format in its doc comment), unknown keys rejected.
- `gravityForTilt(pitch:, roll:, faceDown:)`: synthetic gravity for a pose, the inverse of `TiltReading.fromGravity`.

Fixtures in `test/fixtures/sensors/` (synthetic, computed from `gravityForTilt` with small noise at 60 Hz): `flat`,
`tilted` (35° pitch, -10° roll), `upright`, `landscape` (on the long edge), `face_down`, `wrap_359_0` (through north
at irregular spacing) and `pointing_axis_band` (pitch wandering through 55–65° and its negative). Apps copy the ones
they need into their own `testing/fixtures/sensors/`.

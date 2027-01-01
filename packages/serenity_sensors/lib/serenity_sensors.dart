/// Orientation, gravity and heading for serenityapps (PLATFORM §2.3, kit ADR
/// 0005): the [OrientationSource] interface and its sample types, the
/// phone's own sensors behind it ([NativeOrientationSource]; Android in
/// PLT-17b), plus the pure-Dart helpers apps build on: [TiltFilter],
/// [CircularSmoother], [Hysteresis] and [PointingAxisSelector]. Fakes and
/// fixtures are in `package:serenity_sensors/testing.dart`.
library;

export 'src/circular_smoother.dart';
export 'src/hysteresis.dart';
export 'src/native_orientation_source.dart'
    show NativeOrientationSource, SensorsPort;
export 'src/orientation_source.dart';
export 'src/pointing_axis_selector.dart';
export 'src/samples.dart';
export 'src/tilt_filter.dart';
export 'src/vector3.dart';

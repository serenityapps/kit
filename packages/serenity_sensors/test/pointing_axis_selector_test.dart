import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_sensors/serenity_sensors.dart';

import 'support.dart';

void main() {
  test('fixture: across the 55-65 degree band, the axis never flaps', () {
    final f = fixture('pointing_axis_band');
    final selector = PointingAxisSelector();
    final axes = [for (final h in f.heading) selector.select(h).name];
    expect(axes, f.expect['axes']);
    var switches = 0;
    for (var i = 1; i < axes.length; i++) {
      if (axes[i] != axes[i - 1]) switches++;
    }
    expect(switches, f.expect['switches']);
    // Every switch happens outside the band.
    for (var i = 1; i < axes.length; i++) {
      if (axes[i] == axes[i - 1]) continue;
      final p = f.heading[i].pitch.abs();
      expect(p > 65 || p < 55, isTrue, reason: 'switched at pitch $p');
    }
  });

  test('fixtures: flat, tilted and landscape read the screen top, '
      'upright the back camera', () {
    for (final name in [
      'flat',
      'tilted',
      'landscape',
      'face_down',
      'upright',
    ]) {
      final f = fixture(name);
      final selector = PointingAxisSelector();
      final axes = {for (final h in f.heading) selector.select(h).name};
      expect(axes, {f.expect['axis']}, reason: name);
    }
  });

  test('defaults, axis before the first sample, custom thresholds, reset', () {
    final s = PointingAxisSelector();
    expect((s.enterBackCamera, s.exitBackCamera), (65, 55));
    expect(s.axis, PointingAxis.screenTop);
    expect(s.select(headingAt(-80)), PointingAxis.backCamera);
    expect(s.axis, PointingAxis.backCamera);
    s.reset();
    expect(s.axis, PointingAxis.screenTop);

    final custom = PointingAxisSelector(
      enterBackCamera: 40,
      exitBackCamera: 30,
    );
    expect(custom.select(headingAt(41)), PointingAxis.backCamera);
    expect(custom.select(headingAt(31)), PointingAxis.backCamera);
    expect(custom.select(headingAt(29)), PointingAxis.screenTop);
    expect(
      () => PointingAxisSelector(enterBackCamera: 50, exitBackCamera: 60),
      throwsArgumentError,
    );
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_sensors/serenity_sensors.dart';
import 'package:serenity_sensors/testing.dart';

import 'support.dart';

/// End to end on the fake source, as an app view model would use it: tilt
/// from `tilt`, the axis from `PointingAxisSelector`, the heading smoothed by
/// `CircularSmoother` along that axis.
void main() {
  for (final name in ['flat', 'tilted', 'upright', 'landscape', 'face_down']) {
    test('fixture $name through FakeOrientationSource', () async {
      final f = fixture(name);
      final source = FakeOrientationSource(tiltFilter: TiltFilter());
      final tilts = <TiltReading>[];
      final headings = <Heading>[];
      final subs = [
        source.tilt.listen(tilts.add),
        source.heading.listen(headings.add),
      ];
      source.play(f);
      await pumpEventQueue();

      final tol = (f.expect['tolerance']! as num).toDouble();
      expect(tilts, hasLength(f.gravity.length));
      expect(
        tilts.last.pitch,
        closeTo((f.expect['pitch']! as num).toDouble(), tol),
      );
      expect(
        tilts.last.roll,
        closeTo((f.expect['roll']! as num).toDouble(), tol),
      );

      final selector = PointingAxisSelector();
      final smoother = CircularSmoother(timeConstant: ms(100));
      late double shown;
      for (final h in headings) {
        shown = smoother.add(h.along(selector.select(h)), h.timestamp);
      }
      expect(selector.axis.name, f.expect['axis']);
      expect(
        arcDistance(shown, (f.expect['heading']! as num).toDouble()),
        lessThan(tol),
      );
      for (final s in subs) {
        await s.cancel();
      }
      await source.dispose();
    });
  }

  test('every fixture parses and is in timestamp order', () {
    for (final name in fixtureNames) {
      final f = fixture(name);
      expect(f.name, name);
      expect(f.description, isNotEmpty);
      for (final list in [
        f.gravity.map((g) => g.timestamp).toList(),
        f.heading.map((h) => h.timestamp).toList(),
      ]) {
        for (var i = 1; i < list.length; i++) {
          expect(list[i] > list[i - 1], isTrue, reason: name);
        }
      }
      for (final h in f.heading) {
        expect(h.headingScreenTop, inInclusiveRange(0, 360));
        expect(h.headingBackCamera, inInclusiveRange(0, 360));
        expect(h.pitch, inInclusiveRange(-90, 90));
        expect(h.roll, inInclusiveRange(-90, 90));
      }
    }
  });
}

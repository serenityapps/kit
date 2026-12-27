import 'dart:convert';
import 'dart:io';

import 'package:serenity_time/serenity_time.dart';
import 'package:serenity_time/testing.dart';
import 'package:test/test.dart';

const fixtures = 'test/fixtures/formats/ClockSnapshot';

Duration s(num seconds) =>
    Duration(microseconds: (seconds * Duration.microsecondsPerSecond).round());

Map<String, Object?> valid() => {
  'v': 1,
  'state': 'paused',
  'elapsedUs': 5000000,
  'durationsUs': [4000000, 4000000],
  'extensionsUs': <String, Object?>{},
};

ClockSnapshot read(Map<String, Object?> json) =>
    (ClockSnapshot.fromJson(json) as Ok<ClockSnapshot>).value;

String problem(Map<String, Object?> json) =>
    ((ClockSnapshot.fromJson(json) as Error<ClockSnapshot>).error
            as FormatException)
        .message;

void main() {
  group('format fixtures', () {
    test('every frozen version decodes, forever', () {
      final files =
          Directory(fixtures)
              .listSync()
              .whereType<File>()
              .where((f) => f.path.endsWith('.json'))
              .toList()
            ..sort((a, b) => a.path.compareTo(b.path));
      expect(files.map((f) => f.uri.pathSegments.last), contains('v1.json'));
      for (final f in files) {
        final json = jsonDecode(f.readAsStringSync()) as Map<String, Object?>;
        expect(
          ClockSnapshot.fromJson(json),
          isA<Ok<ClockSnapshot>>(),
          reason: f.path,
        );
      }
    });

    test('v1 reads as written and restores across its boundaries', () {
      final json = jsonDecode(
        File('$fixtures/v1.json').readAsStringSync(),
      ) as Map<String, Object?>;
      final snap = read(json);
      expect(snap.state, ClockSnapshotState.running);
      expect(snap.elapsed, s(9.5));
      expect(snap.wallAnchor, DateTime.utc(2026, 1, 1, 0, 0, 9, 500));
      expect(snap.durations, [s(3), s(4), s(4), s(0), s(4), s(4), s(4), s(4)]);
      expect(snap.extensions, {2: s(1)});

      // Lead-in 3 s, then box breathing with its third step extended by 1 s.
      final segments = [
        for (final d in snap.durations) Segment(duration: d, tag: d),
      ];
      final clock = FakeClock(start: DateTime.utc(2026, 1, 1, 0, 0, 13));
      final restored = (SegmentClock.restore(
        snap,
        clock: clock,
        segments: segments,
      ) as Ok<SegmentClock>).value;
      // 9.5 s + 3.5 s of wall time = 13 s: past the zero-length segment 3.
      expect(
        restored.position,
        ClockPosition(
          index: 4,
          elapsedInSegment: s(1),
          remainingInSegment: s(3),
          elapsedTotal: s(13),
          remainingTotal: s(15),
          finished: false,
        ),
      );
    });

    test('the current version writes exactly the v1 fixture', () {
      expect(ClockSnapshot.version, 1);
      final json = jsonDecode(
        File('$fixtures/v1.json').readAsStringSync(),
      ) as Map<String, Object?>;
      expect(read(json).toJson(), json);
    });
  });

  group('toJson', () {
    test('writes each state', () {
      final clock = FakeClock();
      final sc = SegmentClock(
        clock: clock,
        segments: [
          Segment(duration: s(4), tag: 'in'),
          Segment(duration: s(4), tag: 'out'),
        ],
      );
      expect(sc.snapshot().toJson(), {
        'v': 1,
        'state': 'idle',
        'elapsedUs': 0,
        'durationsUs': [4000000, 4000000],
        'extensionsUs': <String, Object?>{},
      });
      sc.start();
      clock.elapse(s(1));
      sc
        ..extend(s(2))
        ..skip()
        ..extend(s(1));
      expect(sc.snapshot().toJson(), {
        'v': 1,
        'state': 'running',
        'elapsedUs': 6000000,
        'wallAnchor': '2026-01-01T00:00:01.000Z',
        'durationsUs': [4000000, 4000000],
        'extensionsUs': {'0': 2000000, '1': 1000000},
      });
      sc.skip();
      expect(sc.snapshot().toJson()['state'], 'finished');
      expect(sc.snapshot().toJson()['elapsedUs'], 11000000);
    });

    test('round-trips through a JSON string', () {
      final clock = FakeClock();
      final sc = SegmentClock(
        clock: clock,
        segments: [Segment(duration: s(5.5), tag: 0)],
      )..start();
      clock.elapse(s(2));
      final snap = sc.snapshot();
      final back = read(
        jsonDecode(jsonEncode(snap.toJson())) as Map<String, Object?>,
      );
      expect(back, snap);
      expect(back.hashCode, snap.hashCode);
      expect(back.toString(), startsWith('ClockSnapshot({"v":1,'));
      expect(back, isNot(read(valid())));
    });

    test('a wall anchor in another zone is stored in UTC', () {
      final snap = ClockSnapshot.of(
        state: ClockSnapshotState.running,
        elapsed: Duration.zero,
        wallAnchor: DateTime.parse('2026-06-01T12:00:00-03:00'),
        durations: [s(4)],
      );
      expect(snap.wallAnchor!.isUtc, isTrue);
      expect(snap.toJson()['wallAnchor'], '2026-06-01T15:00:00.000Z');
    });
  });

  group('fromJson refuses', () {
    test('a missing, non-integer or unknown version', () {
      expect(problem(valid()..remove('v')), contains('"v"'));
      expect(problem(valid()..['v'] = '1'), contains('"v"'));
      expect(problem(valid()..['v'] = 2), contains('version 2'));
      expect(problem(valid()..['v'] = 0), contains('version 0'));
    });

    test('an unknown state', () {
      expect(problem(valid()..['state'] = 'sleeping'), contains('sleeping'));
      expect(problem(valid()..remove('state')), contains('state'));
    });

    test('elapsed time that is not a non-negative integer', () {
      for (final bad in <Object?>[-1, 1.5, '5', null]) {
        expect(problem(valid()..['elapsedUs'] = bad), contains('elapsedUs'));
      }
    });

    test('a bad wall anchor', () {
      final running = valid()..['state'] = 'running';
      expect(problem(running), contains('wall anchor'));
      expect(problem({...running, 'wallAnchor': 7}), contains('wallAnchor'));
      expect(
        problem({...running, 'wallAnchor': 'yesterday'}),
        contains('wallAnchor'),
      );
      expect(
        problem({...valid(), 'wallAnchor': '2026-01-01T00:00:00Z'}),
        contains('wall anchor'),
      );
    });

    test('bad segment durations', () {
      expect(problem(valid()..['durationsUs'] = 'x'), contains('list'));
      expect(problem(valid()..['durationsUs'] = <Object?>[]), contains('1 to'));
      expect(
        problem(valid()..['durationsUs'] = [4000000, -1]),
        contains('durationsUs'),
      );
      expect(
        problem(
          valid()
            ..['durationsUs'] = List.filled(ClockSnapshot.maxSegments + 1, 1),
        ),
        contains('1 to 100000'),
      );
      expect(
        problem(
          valid()
            ..['durationsUs'] = [
              4000000,
              const Duration(days: 8).inMicroseconds,
            ],
        ),
        contains('segment 1'),
      );
      expect(
        problem({
          ...valid(),
          'state': 'idle',
          'elapsedUs': 0,
          'durationsUs': [0, 0],
        }),
        contains('a length'),
      );
    });

    test('bad extensions', () {
      expect(problem(valid()..['extensionsUs'] = [1]), contains('object'));
      expect(
        problem(valid()..['extensionsUs'] = {'one': 1}),
        contains('not an index'),
      );
      expect(
        problem(valid()..['extensionsUs'] = {'5': 1}),
        contains('does not exist'),
      );
      expect(
        problem(valid()..['extensionsUs'] = {'-1': 1}),
        contains('does not exist'),
      );
      expect(
        problem(valid()..['extensionsUs'] = {'0': 0}),
        contains('positive'),
      );
      expect(
        problem(valid()..['extensionsUs'] = {'0': -5}),
        contains('extensionsUs'),
      );
      expect(
        problem(
          valid()
            ..['extensionsUs'] = {'0': const Duration(days: 7).inMicroseconds},
        ),
        contains('segment 0'),
      );
    });

    test('elapsed time that does not fit the state', () {
      expect(problem({...valid(), 'state': 'idle'}), contains('idle clock'));
      expect(
        problem({...valid(), 'state': 'finished'}),
        contains('finished clock'),
      );
      expect(
        problem({...valid(), 'elapsedUs': 8000000}),
        contains('paused clock'),
      );
      expect(
        problem({
          ...valid(),
          'state': 'running',
          'elapsedUs': 8000000,
          'wallAnchor': '2026-01-01T00:00:00Z',
        }),
        contains('running clock'),
      );
    });
  });

  group('fromJson accepts', () {
    test('missing extensions and unknown extra keys', () {
      final snap = read(
        valid()
          ..remove('extensionsUs')
          ..['note'] = 'from a later v1 writer',
      );
      expect(snap.extensions, isEmpty);
      expect(snap.state, ClockSnapshotState.paused);
    });

    test('a finished clock whose elapsed time includes extensions', () {
      final snap = read({
        ...valid(),
        'state': 'finished',
        'elapsedUs': 9000000,
        'extensionsUs': {'1': 1000000},
      });
      expect(snap.elapsed, s(9));
    });
  });

  test('ClockSnapshot.of refuses what fromJson refuses', () {
    expect(
      () => ClockSnapshot.of(
        state: ClockSnapshotState.idle,
        elapsed: Duration.zero,
        wallAnchor: null,
        durations: [s(-1), s(4)],
      ),
      throwsArgumentError,
    );
    expect(
      () => ClockSnapshot.of(
        state: ClockSnapshotState.idle,
        elapsed: Duration.zero,
        wallAnchor: null,
        durations: [s(4)],
        extensions: {0: s(-1)},
      ),
      throwsArgumentError,
    );
    expect(
      () => ClockSnapshot.of(
        state: ClockSnapshotState.paused,
        elapsed: s(-1),
        wallAnchor: null,
        durations: [s(4)],
      ),
      throwsArgumentError,
    );
    final ok = ClockSnapshot.of(
      state: ClockSnapshotState.paused,
      elapsed: s(1),
      wallAnchor: null,
      durations: [s(4)],
      extensions: {0: s(1)},
    );
    expect(() => ok.durations.add(s(1)), throwsUnsupportedError);
    expect(() => ok.extensions[0] = s(2), throwsUnsupportedError);
  });
}

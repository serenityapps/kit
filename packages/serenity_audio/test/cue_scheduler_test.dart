import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_audio/serenity_audio.dart';
import 'package:serenity_audio/testing.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_time/serenity_time.dart' show Segment, SegmentClock;
import 'package:serenity_time/testing.dart';

const ms = Duration(milliseconds: 1);
const second = Duration(seconds: 1);

void main() {
  late FakeClock clock;
  late FakeAudioEngine engine;
  late Sound click;
  late Sound accent;

  Future<Sound> load(String path) async =>
      ((await engine.loadAsset(path)) as Ok<Sound>).value;

  setUp(() async {
    clock = FakeClock();
    engine = FakeAudioEngine(profile: AudioProfile.playback, clock: clock);
    click = await load('click.wav');
    accent = await load('accent.wav');
  });

  /// Scheduled voices that haven't started, counted from the newest (the
  /// scheduled log is in time order, so they are a suffix).
  int unstarted() {
    final now = engine.engineTime;
    var n = 0;
    final s = engine.scheduled;
    for (var i = s.length - 1; i >= 0 && s[i].at! > now; i--) {
      if (!s[i].stopped) n++;
    }
    return n;
  }

  /// Sub-beat [k] of a metronome at [bpm] with [perBeat] subdivisions,
  /// always computed from the anchor (metronome §8.1).
  Duration offsetOf(int k, {required int bpm, required int perBeat}) =>
      Duration(microseconds: (k * 60000000 / (bpm * perBeat)).round());

  CueSource metronome({required int bpm, required int perBeat}) sync* {
    for (var k = 0; ; k++) {
      yield Cue(
        offsetOf(k, bpm: bpm, perBeat: perBeat),
        k % (4 * perBeat) == 0 ? accent : click,
      );
    }
  }

  /// Runs for [length] in [step]s, checking the cap at every step, and
  /// returns the most unstarted voices seen.
  int run(CueScheduler s, Duration length, {Duration step = ms}) {
    var most = 0;
    for (var t = Duration.zero; t < length; t += step) {
      final n = unstarted();
      expect(n, lessThanOrEqualTo(s.maxPending));
      expect(s.pending, n);
      most = math.max(most, n);
      clock.elapse(step);
    }
    return most;
  }

  group('400 BPM × 4 (metronome R2)', () {
    test('never more than maxPending (24) scheduled ahead; every sixteenth '
        'exactly on time', () {
      final s = CueScheduler(engine, clock: clock);
      expect(
        (s.horizon, s.maxPending, s.refill),
        (const Duration(seconds: 2), 24, const Duration(milliseconds: 500)),
      );
      clock.elapse(second);
      final anchor = engine.engineTime;
      s.start(anchor, metronome(bpm: 400, perBeat: 4));
      expect(s.anchor, anchor);
      expect(s.isActive, isTrue);

      // A 2 s horizon would hold 54 sixteenths; the cap keeps 24.
      expect(run(s, const Duration(seconds: 20)), 24);

      final end = engine.engineTime;
      final expected = <Duration>[];
      for (var k = 0; ; k++) {
        final at = anchor + offsetOf(k, bpm: 400, perBeat: 4);
        if (at > end) break;
        expected.add(at);
      }
      final scheduled = engine.scheduled;
      expect([for (final x in scheduled.take(expected.length)) x.at], expected);
      expect(expected, hasLength(534)); // 20 s at 1600 per minute, and k = 0
      for (final x in scheduled) {
        expect(x.startedAt, lessThanOrEqualTo(x.at!), reason: 'never late');
        expect(x.stopped, isFalse);
      }
      expect(scheduled.first.sound, accent);
      expect(scheduled[1].sound, click);
      expect(s.dropped, 0);
      s.cancelPending();
    });

    test('without the cap the horizon alone would schedule 54', () {
      final s = CueScheduler(engine, clock: clock, maxPending: maxVoices);
      s.start(engine.engineTime, metronome(bpm: 400, perBeat: 4));
      expect(run(s, const Duration(seconds: 3)), 54);
      s.cancelPending();
    });

    test("metronome's window: ≤ 500 ms ahead, refill every 100 ms", () {
      final s = CueScheduler(
        engine,
        clock: clock,
        horizon: const Duration(milliseconds: 500),
        refill: const Duration(milliseconds: 100),
      );
      s.start(engine.engineTime, metronome(bpm: 400, perBeat: 4));
      expect(run(s, const Duration(seconds: 10)), 14);
      expect(s.dropped, 0);
      final at = [for (final x in engine.scheduled) x.at!];
      for (var i = 1; i < at.length; i++) {
        expect(at[i] - at[i - 1], const Duration(microseconds: 37500));
      }
    });

    test('a slow refill still never runs dry: capped top-ups come sooner', () {
      final s = CueScheduler(
        engine,
        clock: clock,
        refill: const Duration(seconds: 2),
      );
      s.start(engine.engineTime, metronome(bpm: 400, perBeat: 4));
      run(s, const Duration(seconds: 10), step: ms * 5);
      expect(s.dropped, 0);
      expect(engine.scheduled.length, greaterThan(266));
    });
  });

  test('offsets come from the anchor: no drift after 20 minutes', () {
    final s = CueScheduler(engine, clock: clock);
    final anchor = engine.engineTime;
    s.start(anchor, metronome(bpm: 333, perBeat: 4)); // 45045.045… µs
    for (var i = 0; i < 20 * 60 * 10; i++) {
      clock.elapse(ms * 100);
    }
    final scheduled = engine.scheduled;
    final k = scheduled.length - 1;
    expect(scheduled[k].at, anchor + offsetOf(k, bpm: 333, perBeat: 4));
    expect(
      scheduled[k].at,
      anchor + Duration(microseconds: (k * 60000000 / 1332).round()),
    );
    expect(s.dropped, 0);
    s.cancelPending();
  });

  test('cancelPending stops what has not started, lets a started cue ring '
      'out and reads no more', () {
    final s = CueScheduler(engine, clock: clock);
    s.start(engine.engineTime, [
      for (var i = 0; i < 10; i++) Cue(second * i, click, volume: 0.5),
    ]);
    expect(engine.scheduled, hasLength(3)); // 0, 1 and 2 s
    expect(engine.scheduled.first.volume, 0.5);
    clock.elapse(ms * 1500); // the 1 s top-up added 3 s
    s.cancelPending();
    final sch = engine.scheduled;
    expect([for (final x in sch) x.stopped], [false, false, true, true]);
    expect(s.pending, 0);
    expect(s.isActive, isFalse);
    expect(s.anchor, isNull);
    expect(clock.pendingTimers, 0);
    clock.elapse(const Duration(seconds: 20));
    expect(engine.scheduled, hasLength(4));
    s.cancelPending(); // nothing to cancel
  });

  test('start replaces a running plan', () {
    final s = CueScheduler(engine, clock: clock);
    s.start(engine.engineTime, [Cue(second, click), Cue(second * 2, click)]);
    clock.elapse(ms * 500);
    s.start(engine.engineTime, [Cue(second, accent)]);
    final sch = engine.scheduled;
    expect([for (final x in sch) x.stopped], [true, true, false]);
    expect(sch.last.at, ms * 1500);
    expect(s.pending, 1);
  });

  test('a finished plan stops topping up but stays active until '
      'cancelled', () {
    final s = CueScheduler(engine, clock: clock);
    s.start(engine.engineTime, [Cue(Duration.zero, click), Cue(second, click)]);
    expect(clock.pendingTimers, 0);
    expect(s.isActive, isTrue);
    clock.elapse(second * 3);
    expect(s.pending, 0);
    s.replace([Cue(second * 4, accent)]);
    expect(engine.scheduled.last.at, second * 4);
  });

  test('a long plan is read lazily, horizon by horizon', () {
    var read = 0;
    Iterable<Cue> counted() sync* {
      for (var i = 0; i < 1000; i++) {
        read++;
        yield Cue(second * i, click);
      }
    }

    final s = CueScheduler(engine, clock: clock)
      ..start(Duration.zero, counted());
    expect(read, 4); // 0, 1, 2 s scheduled; 3 s held back
    clock.elapse(second * 10);
    expect(read, 14);
    expect(engine.scheduled, hasLength(13));
    s.cancelPending();
  });

  group('replace', () {
    test('tempo change at the next beat keeps the anchor', () {
      final s = CueScheduler(engine, clock: clock);
      final anchor = engine.engineTime;
      s.start(anchor, metronome(bpm: 120, perBeat: 1)); // a beat every 500 ms
      clock.elapse(ms * 1200);
      // 180 BPM from the beat at 1.5 s, computed from that segment's start.
      final from = ms * 1500;
      s.replace(fromOffset: from, [
        for (var k = 0; k < 20; k++)
          Cue(from + offsetOf(k, bpm: 180, perBeat: 1), accent),
      ]);
      expect(s.anchor, anchor);
      final live = [
        for (final x in engine.scheduled)
          if (!x.stopped) x.at,
      ];
      // 0, 0.5, 1.0 sounded; then 1.5 and every 333 ms from there.
      expect(live.take(6), [
        Duration.zero,
        ms * 500,
        ms * 1000,
        ms * 1500,
        const Duration(microseconds: 1833333),
        const Duration(microseconds: 2166667),
      ]);
      expect(engine.scheduled.where((x) => x.stopped), isNotEmpty);
      s.cancelPending();
    });

    test('defaults to now, never earlier, and skips what already '
        'sounded', () {
      final s = CueScheduler(engine, clock: clock);
      s.start(engine.engineTime, [
        for (var i = 0; i < 4; i++) Cue(second * i, click),
      ]);
      clock.elapse(second); // the cue at 1 s sounds now
      s.replace([for (var i = 0; i < 4; i++) Cue(second * i, accent)]);
      final live = [
        for (final x in engine.scheduled)
          if (!x.stopped) (x.at, x.sound),
      ];
      expect(live, [
        (Duration.zero, click),
        (second, click),
        (second * 2, accent),
        (second * 3, accent),
      ]);
      s.replace(fromOffset: Duration.zero, [Cue(second * 3, click)]);
      expect(engine.scheduled.where((x) => !x.stopped).last.sound, click);
      s.cancelPending();
    });

    test('before start or after cancelPending throws', () {
      final s = CueScheduler(engine, clock: clock);
      expect(() => s.replace(const []), throwsStateError);
      s
        ..start(Duration.zero, const [])
        ..cancelPending();
      expect(() => s.replace(const []), throwsStateError);
    });
  });

  test('late cues are dropped, not played late; a little late plays at '
      'once', () {
    clock.elapse(second);
    final s = CueScheduler(engine, clock: clock);
    final now = engine.engineTime;
    s.start(now - second, [
      Cue(Duration.zero, click), // 1 s late: dropped
      Cue(ms * 970, click), // 30 ms late: plays now
      Cue(second, click), // on time
      Cue(ms * 1100, accent),
    ]);
    expect(s.dropped, 1);
    expect(
      [for (final x in engine.scheduled) x.at],
      [ms * 970, second, ms * 1100],
    );
    expect(s.pending, 1); // 970 and 1000 ms have started
    expect(CueScheduler.lateTolerance, ms * 50);
  });

  test('a cue the engine refuses is dropped', () async {
    final gone = await load('gone.wav');
    await engine.unload(gone);
    final s = CueScheduler(engine, clock: clock)
      ..start(Duration.zero, [Cue(ms, gone), Cue(ms * 2, click)]);
    expect(s.dropped, 1);
    expect(engine.scheduled.single.sound, click);
  });

  test('cues out of order throw', () {
    final s = CueScheduler(engine, clock: clock);
    expect(
      () => s.start(Duration.zero, [Cue(second, click), Cue(ms, click)]),
      throwsStateError,
    );
    s.cancelPending();
    // Equal offsets sound together.
    s.start(Duration.zero, [Cue(second, click), Cue(second, accent)]);
    expect(
      engine.scheduled.where((x) => x.at == second && !x.stopped),
      hasLength(2),
    );
  });

  test('one voice ahead at a time still keeps up: the wait floors at '
      'minRefill', () {
    final s = CueScheduler(
      engine,
      clock: clock,
      maxPending: 1,
    )..start(Duration.zero, [for (var i = 1; i <= 50; i++) Cue(ms * i, click)]);
    expect(CueScheduler.minRefill, ms);
    clock.elapse(ms * 100);
    expect(engine.scheduled, hasLength(50));
    expect(s.dropped, 0);
  });

  test('arguments are checked', () {
    expect(
      () => CueScheduler(engine, clock: clock, horizon: Duration.zero),
      throwsArgumentError,
    );
    expect(
      () => CueScheduler(engine, clock: clock, maxPending: 0),
      throwsArgumentError,
    );
    expect(
      () => CueScheduler(engine, clock: clock, maxPending: maxVoices + 1),
      throwsArgumentError,
    );
    expect(
      () => CueScheduler(engine, clock: clock, refill: Duration.zero),
      throwsArgumentError,
    );
    expect(
      () => CueScheduler(engine, clock: clock, refill: second * 3),
      throwsArgumentError,
    );
  });

  test('cues compare by value', () {
    expect(Cue(second, click), Cue(second, click));
    expect(Cue(second, click).hashCode, Cue(second, click).hashCode);
    expect(Cue(second, click), isNot(Cue(second, click, volume: 0.5)));
    expect(Cue(second, click), isNot(Cue(second, accent)));
    expect(Cue(second, click), isNot(Cue(ms, click)));
    expect(
      Cue(second, click).toString(),
      'Cue(+0:00:01.000000, Sound(0, click.wav), volume 1.0)',
    );
  });

  group(
    'breathe: chimes at phase changes from SegmentClock.boundariesFrom',
    () {
      late SegmentClock breath;
      late CueScheduler s;
      late Sound chime;

      // Box breathing, 4 s per side, 3 cycles: in, hold, out, hold.
      final box = [
        for (var c = 0; c < 3; c++)
          for (final side in ['in', 'holdFull', 'out', 'holdEmpty'])
            Segment(duration: second * 4, tag: '$side $c'),
      ];

      setUp(() async {
        chime = await load('chime.wav');
        breath = SegmentClock(clock: clock, segments: box);
        s = CueScheduler(engine, clock: clock);
      });

      tearDown(() => breath.dispose());

      /// The cue plan from the clock's position, offsets from [base] (zero
      /// for a fresh anchor; the position since the anchor for replace).
      CueSource plan([Duration base = Duration.zero]) => [
        for (final b in breath.boundariesFrom(breath.position))
          Cue(base + b.offset, b.isEnd ? chime : click),
      ];

      /// Steps 1 ms at a time; every voice that starts sounding must start on
      /// a phase change of the clock (within 1 ms: exactly, on FakeClock).
      void runFor(Duration d) {
        for (var t = Duration.zero; t < d; t += ms) {
          clock.elapse(ms);
          final now = engine.engineTime;
          for (final x in engine.scheduled) {
            if (x.at != now || x.stopped) continue;
            final p = breath.position;
            if (x.sound == chime) {
              expect(p.finished, isTrue, reason: 'end chime at $now');
            } else {
              expect(p.elapsedInSegment, Duration.zero, reason: 'cue at $now');
            }
          }
        }
      }

      int sounded() => engine.scheduled
          .where((x) => !x.stopped && x.at! <= engine.engineTime)
          .length;

      test('start, pause, resume, extend, skip and the end chime', () {
        breath.start();
        s.start(engine.engineTime, plan());
        runFor(second * 5); // the change at 4 s sounded
        expect(sounded(), 1);

        breath.pause();
        s.cancelPending();
        runFor(second * 10); // nothing sounds while paused
        expect(sounded(), 1);

        breath.resume();
        s.start(engine.engineTime, plan());
        runFor(second * 4); // the change at 8 s of the run, 3 s after resume
        expect(sounded(), 2);

        // Extend the current phase by 2 s: the anchor stays, the plan from
        // the extended phase's end is swapped in.
        breath.extend(second * 2);
        s.replace(plan(engine.engineTime - s.anchor!));
        runFor(second * 2); // the old change at 12 s did not sound
        expect(sounded(), 2);
        runFor(second * 3);
        expect(sounded(), 3); // at 14 s, the extended end

        breath.skip(); // seek: a new anchor from the new position
        s.start(engine.engineTime, plan());
        runFor(second * 40);
        expect(breath.position.finished, isTrue);
        expect(engine.scheduled.where((x) => !x.stopped).last.sound, chime);
        // 12 phases: 11 changes and the end; the skipped change made no cue.
        expect(sounded(), 11);
        expect(s.dropped, 0);
      });
    },
  );
}

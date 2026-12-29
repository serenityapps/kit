import 'dart:async';

import 'package:serenity_core/serenity_core.dart';

import 'audio_engine.dart';

/// One sound of a cue plan, [offset] after the plan's anchor.
final class Cue {
  const Cue(this.offset, this.sound, {this.volume = 1});

  /// From the anchor given to [CueScheduler.start]. Plans compute it from
  /// the anchor every time (never by adding intervals), so no drift builds
  /// up.
  final Duration offset;

  final Sound sound;
  final double volume;

  @override
  bool operator ==(Object other) =>
      other is Cue &&
      other.offset == offset &&
      other.sound == sound &&
      other.volume == volume;

  @override
  int get hashCode => Object.hash(offset, sound, volume);

  @override
  String toString() => 'Cue(+$offset, $sound, volume $volume)';
}

/// A cue plan: cues in order of [Cue.offset] (equal offsets sound
/// together), read lazily, so it may be endless (a metronome).
typedef CueSource = Iterable<Cue>;

/// Plays a [CueSource] sample-accurately: cues are handed to
/// [AudioEngine.playAt] at most [horizon] ahead of the engine clock, never
/// more than [maxPending] at a time, topped up every [refill] (PLATFORM
/// §2.3, interval-timer §8.3).
///
/// Scheduled voices that haven't started count against the engine's
/// [maxVoices], so [maxPending] keeps headroom: 400 BPM sixteenths with a
/// 2 s horizon would be 54 voices, the default cap keeps 24. When the cap,
/// not the horizon, limits the look-ahead, the next top-up comes sooner
/// (half the scheduled span), so dense plans never run dry.
///
/// The engine clock only advances while the output device runs, which a
/// scheduled voice keeps it doing; between sparse cues of an audible
/// session, `AudibleSession` keeps the device alive. Time for the top-ups
/// comes from the injected [Clock].
class CueScheduler {
  CueScheduler(
    this._engine, {
    required Clock clock,
    this.horizon = const Duration(seconds: 2),
    this.maxPending = 24,
    this.refill = const Duration(milliseconds: 500),
  }) : _clock = clock {
    if (horizon <= Duration.zero) {
      throw ArgumentError.value(horizon, 'horizon', 'must be positive');
    }
    if (maxPending < 1 || maxPending > maxVoices) {
      throw ArgumentError.value(
        maxPending,
        'maxPending',
        'must be from 1 to $maxVoices',
      );
    }
    if (refill <= Duration.zero || refill > horizon) {
      throw ArgumentError.value(
        refill,
        'refill',
        'must be positive and no longer than horizon',
      );
    }
  }

  /// A cue read more than this after its time is dropped instead of played
  /// late. Covers the engine clock moving between reading an anchor and
  /// [start].
  static const lateTolerance = Duration(milliseconds: 50);

  /// The shortest wait between two top-ups.
  static const minRefill = Duration(milliseconds: 1);

  final AudioEngine _engine;
  final Clock _clock;

  /// How far ahead of the engine clock cues are scheduled.
  final Duration horizon;

  /// The most scheduled voices that haven't started yet.
  final int maxPending;

  /// How often the schedule is topped up.
  final Duration refill;

  final List<_Pending> _pending = [];
  Duration? _anchor;
  Iterator<Cue>? _cues;
  Cue? _next;
  Duration? _lastOffset;
  Duration? _skipBefore;
  Duration? _notAtOrBefore;
  Timer? _timer;
  int _dropped = 0;

  /// The anchor of the running plan: the engine time of offset zero. Null
  /// before [start] and after [cancelPending].
  Duration? get anchor => _anchor;

  /// Whether a plan is running ([start] called, not cancelled), even after
  /// its last cue was scheduled.
  bool get isActive => _anchor != null;

  /// Scheduled voices that haven't started yet.
  int get pending {
    _prune(_engine.engineTime);
    return _pending.length;
  }

  /// Cues not played: read more than [lateTolerance] after their time, or
  /// refused by the engine (sound not loaded, no voice).
  int get dropped => _dropped;

  /// Plays [source] with offset zero at [engineAnchor] on the engine clock,
  /// replacing any running plan (its voices that haven't started never
  /// sound). The first cues are scheduled before this returns.
  void start(Duration engineAnchor, CueSource source) {
    cancelPending();
    _anchor = engineAnchor;
    _read(source, skipBefore: null, notAtOrBefore: null);
  }

  /// Stops the plan: scheduled voices that haven't started never sound
  /// (one already sounding rings out) and no more cues are read. For pause
  /// and stop (and before the engine is disposed); resume with [start] from
  /// the new position.
  void cancelPending() {
    _timer?.cancel();
    _timer = null;
    final now = _engine.engineTime;
    for (final p in _pending) {
      if (p.at > now) _engine.stop(p.voice);
    }
    _pending.clear();
    _anchor = null;
    _cues = null;
    _next = null;
  }

  /// Swaps the plan's cues from [fromOffset] on, keeping the anchor (tempo
  /// change, a skipped or extended segment). Scheduled voices at or after
  /// [fromOffset] that haven't started are cancelled; [source]'s cues before
  /// [fromOffset], and any at or before the engine time now, are passed
  /// over. [fromOffset] defaults to, and is never earlier than, the plan's
  /// position now. Throws [StateError] when no plan is running.
  void replace(CueSource source, {Duration? fromOffset}) {
    final anchor = _anchor;
    if (anchor == null) {
      throw StateError('CueScheduler.replace before start');
    }
    final now = _engine.engineTime;
    final position = now - anchor;
    final from = fromOffset == null || fromOffset < position
        ? position
        : fromOffset;
    _pending.removeWhere((p) {
      final cancel = p.offset >= from && p.at > now;
      if (cancel) _engine.stop(p.voice);
      return cancel;
    });
    _timer?.cancel();
    _timer = null;
    _read(source, skipBefore: from, notAtOrBefore: now);
  }

  void _read(
    CueSource source, {
    required Duration? skipBefore,
    required Duration? notAtOrBefore,
  }) {
    _cues = source.iterator;
    _next = null;
    _lastOffset = null;
    _skipBefore = skipBefore;
    _notAtOrBefore = notAtOrBefore;
    _fill();
  }

  void _prune(Duration now) => _pending.removeWhere((p) => p.at <= now);

  /// The next cue, read but not consumed; null once the source ends.
  Cue? _peek() {
    final next = _next;
    if (next != null) return next;
    final cues = _cues;
    if (cues == null || !cues.moveNext()) {
      _cues = null;
      return null;
    }
    final cue = cues.current;
    final last = _lastOffset;
    if (last != null && cue.offset < last) {
      _cues = null;
      throw StateError('cues out of order: ${cue.offset} after $last');
    }
    _lastOffset = cue.offset;
    return _next = cue;
  }

  void _fill() {
    _timer = null;
    final anchor = _anchor!;
    final now = _engine.engineTime;
    _prune(now);
    var capped = false;
    while (true) {
      if (_pending.length >= maxPending) {
        capped = true;
        break;
      }
      final cue = _peek();
      if (cue == null) break;
      final at = anchor + cue.offset;
      if (at > now + horizon) break;
      _next = null;
      _schedule(cue, at, now);
    }
    if (_cues == null && _next == null) return; // every cue is scheduled
    var wait = refill;
    if (capped) {
      final half = (_pending.last.at - now) ~/ 2;
      if (half < wait) wait = half;
    }
    if (wait < minRefill) wait = minRefill;
    _timer = _clock.timer(wait, _fill);
  }

  void _schedule(Cue cue, Duration at, Duration now) {
    final skipBefore = _skipBefore;
    if (skipBefore != null && cue.offset < skipBefore) return;
    final notAtOrBefore = _notAtOrBefore;
    if (notAtOrBefore != null && at <= notAtOrBefore) return;
    if (at < now - lateTolerance) {
      _dropped++;
      return;
    }
    final voice = _engine.playAt(cue.sound, at, volume: cue.volume);
    if (voice.isNone) {
      _dropped++;
      return;
    }
    // A cue up to lateTolerance late sounds at once: already started.
    if (at > now) _pending.add(_Pending(voice, at, cue.offset));
  }
}

/// A scheduled voice that may not have started yet.
final class _Pending {
  _Pending(this.voice, this.at, this.offset);

  final Voice voice;
  final Duration at;
  final Duration offset;
}

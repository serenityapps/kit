import 'dart:convert';

import 'package:meta/meta.dart';

import 'result.dart';

/// The state a [ClockSnapshot] records.
enum ClockSnapshotState { idle, running, paused, finished }

/// A `SegmentClock` written down to survive process death: a versioned
/// format (PLATFORM §2.3 "Versioned formats").
///
/// JSON, version 1:
///
/// ```json
/// {"v": 1, "state": "running", "elapsedUs": 9500000,
///  "wallAnchor": "2026-01-01T00:00:09.500Z",
///  "durationsUs": [3000000, 4000000, 0, 4000000], "extensionsUs": {"1": 1000000}}
/// ```
///
/// - `state`: `idle`, `running`, `paused` or `finished`.
/// - `elapsedUs`: microseconds of the run behind the clock (at `wallAnchor`
///   when running); 0 when idle, the whole length when finished.
/// - `wallAnchor`: UTC ISO-8601 wall time the snapshot was taken; only, and
///   always, when running.
/// - `durationsUs`: each segment's own duration, to check the segments a
///   restore is given against (tags aren't stored).
/// - `extensionsUs`: time added with `extend`, by segment index; may be
///   empty or absent.
///
/// [fromJson] reads every version ever written; a reader is never removed,
/// and each version has a frozen fixture under
/// `test/fixtures/formats/ClockSnapshot/`.
@immutable
final class ClockSnapshot {
  /// A snapshot from its parts; throws [ArgumentError] when they don't make
  /// a valid one (the rules [fromJson] checks).
  factory ClockSnapshot.of({
    required ClockSnapshotState state,
    required Duration elapsed,
    required DateTime? wallAnchor,
    required List<Duration> durations,
    Map<int, Duration> extensions = const {},
  }) {
    final problem = _check(state, elapsed, wallAnchor, durations, extensions);
    if (problem != null) throw ArgumentError(problem);
    return ClockSnapshot._(
      state,
      elapsed,
      wallAnchor?.toUtc(),
      List.unmodifiable(durations),
      Map.unmodifiable(extensions),
    );
  }

  const ClockSnapshot._(
    this.state,
    this.elapsed,
    this.wallAnchor,
    this.durations,
    this.extensions,
  );

  /// The version [toJson] writes.
  static const int version = 1;

  /// The most segments a snapshot may hold.
  static const int maxSegments = 100000;

  /// The longest a segment may last, [extensions] included.
  static const Duration maxSegment = Duration(days: 7);

  final ClockSnapshotState state;
  final Duration elapsed;

  /// When the snapshot was taken, in UTC; only for [ClockSnapshotState.running].
  final DateTime? wallAnchor;

  /// Each segment's own duration.
  final List<Duration> durations;

  /// Time added to segments with `extend`, by index; only positive values.
  final Map<int, Duration> extensions;

  /// Reads a snapshot of any version; an [Error] for anything else.
  static Result<ClockSnapshot> fromJson(Map<String, Object?> json) {
    try {
      return Result.ok(_read(json));
    } on FormatException catch (e) {
      return Result.error(e);
    }
  }

  /// This snapshot as version [version] JSON.
  Map<String, Object?> toJson() => {
    'v': version,
    'state': state.name,
    'elapsedUs': elapsed.inMicroseconds,
    if (wallAnchor case final wall?) 'wallAnchor': wall.toIso8601String(),
    'durationsUs': [for (final d in durations) d.inMicroseconds],
    'extensionsUs': {
      for (final e
          in (extensions.entries.toList()
            ..sort((a, b) => a.key.compareTo(b.key))))
        '${e.key}': e.value.inMicroseconds,
    },
  };

  @override
  bool operator ==(Object other) =>
      other is ClockSnapshot &&
      jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;

  @override
  String toString() => 'ClockSnapshot(${jsonEncode(toJson())})';

  static ClockSnapshot _read(Map<String, Object?> json) {
    final v = json['v'];
    if (v is! int) throw const FormatException('"v" must be an integer');
    return switch (v) {
      1 => _readV1(json),
      _ => throw FormatException('unknown ClockSnapshot version $v'),
    };
  }

  static ClockSnapshot _readV1(Map<String, Object?> json) {
    final stateName = json['state'];
    final state = ClockSnapshotState.values
        .where((s) => s.name == stateName)
        .firstOrNull;
    if (state == null) {
      throw FormatException('unknown state ${jsonEncode(stateName)}');
    }
    final elapsed = _micros(json['elapsedUs'], 'elapsedUs');
    final wallText = json['wallAnchor'];
    DateTime? wallAnchor;
    if (wallText != null) {
      wallAnchor = wallText is String ? DateTime.tryParse(wallText) : null;
      if (wallAnchor == null) {
        throw const FormatException('"wallAnchor" must be an ISO-8601 time');
      }
    }
    final rawDurations = json['durationsUs'];
    if (rawDurations is! List<Object?>) {
      throw const FormatException('"durationsUs" must be a list');
    }
    final durations = [for (final d in rawDurations) _micros(d, 'durationsUs')];
    final rawExtensions = json['extensionsUs'] ?? const <String, Object?>{};
    if (rawExtensions is! Map<String, Object?>) {
      throw const FormatException('"extensionsUs" must be an object');
    }
    final extensions = <int, Duration>{};
    for (final MapEntry(:key, :value) in rawExtensions.entries) {
      final index = int.tryParse(key);
      if (index == null) {
        throw FormatException('"extensionsUs" key "$key" is not an index');
      }
      extensions[index] = _micros(value, 'extensionsUs');
    }
    final problem = _check(state, elapsed, wallAnchor, durations, extensions);
    if (problem != null) throw FormatException(problem);
    return ClockSnapshot._(
      state,
      elapsed,
      wallAnchor?.toUtc(),
      List.unmodifiable(durations),
      Map.unmodifiable(extensions),
    );
  }

  static Duration _micros(Object? value, String field) {
    if (value is! int || value < 0) {
      throw FormatException('"$field" values must be non-negative integers');
    }
    return Duration(microseconds: value);
  }

  /// Why these parts make no valid snapshot, or null when they do.
  static String? _check(
    ClockSnapshotState state,
    Duration elapsed,
    DateTime? wallAnchor,
    List<Duration> durations,
    Map<int, Duration> extensions,
  ) {
    if (durations.isEmpty || durations.length > maxSegments) {
      return 'a snapshot holds 1 to $maxSegments segments, '
          'not ${durations.length}';
    }
    var total = Duration.zero;
    for (var i = 0; i < durations.length; i++) {
      final extra = extensions[i] ?? Duration.zero;
      final d = durations[i] + extra;
      if (durations[i].isNegative || extra.isNegative || d > maxSegment) {
        return 'segment $i must last 0 to $maxSegment, extension included';
      }
      total += d;
    }
    for (final MapEntry(:key, :value) in extensions.entries) {
      if (key < 0 || key >= durations.length) {
        return 'extension for segment $key, which does not exist';
      }
      if (value <= Duration.zero) {
        return 'extension for segment $key must be positive';
      }
    }
    if (total == Duration.zero) {
      return 'at least one segment must have a length';
    }
    if ((state == ClockSnapshotState.running) != (wallAnchor != null)) {
      return 'a wall anchor goes with a running snapshot, and only with one';
    }
    final elapsedFits = switch (state) {
      ClockSnapshotState.idle => elapsed == Duration.zero,
      ClockSnapshotState.finished => elapsed == total,
      ClockSnapshotState.running ||
      ClockSnapshotState.paused => !elapsed.isNegative && elapsed < total,
    };
    if (!elapsedFits) {
      return 'elapsed $elapsed does not fit a ${state.name} clock of $total';
    }
    return null;
  }
}

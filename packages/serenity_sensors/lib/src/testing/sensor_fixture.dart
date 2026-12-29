import 'dart:convert';
import 'dart:math' as math;

import 'package:meta/meta.dart';

import '../angles.dart';
import '../samples.dart';
import '../vector3.dart';

/// Recorded or synthetic sensor samples for tests, read from JSON (format
/// `"v": 1`):
///
/// ```json
/// {"v": 1, "name": "flat", "description": "…",
///  "gravity": [{"t_us": 0, "g": [0, 0, 9.80665]}],
///  "heading": [{"t_us": 0, "screenTop": 90, "backCamera": 270, "pitch": 0,
///               "roll": 0, "accuracy": "high", "fieldMicroTesla": 48}],
///  "expect": {}}
/// ```
///
/// `t_us` is the sensor timestamp in microseconds; `g` is m/s² in the
/// `Vector3` frame; `expect` is free-form data the test reads. Every key but
/// `v` and `name` is optional; unknown keys are an error, so typos fail.
@immutable
final class SensorFixture {
  const SensorFixture({
    required this.name,
    this.description = '',
    this.gravity = const [],
    this.heading = const [],
    this.expect = const {},
  });

  /// Reads a fixture from decoded JSON; throws [FormatException] naming the
  /// bad field.
  factory SensorFixture.fromJson(Object? json) {
    final root = _map(json, r'$', const {
      'v',
      'name',
      'description',
      'gravity',
      'heading',
      'expect',
    });
    if (root['v'] != 1) {
      throw FormatException(
        r'$.v: expected 1, got '
        '${root['v']}',
      );
    }
    return SensorFixture(
      name: _string(root['name'], r'$.name'),
      description: root.containsKey('description')
          ? _string(root['description'], r'$.description')
          : '',
      gravity: [
        for (final (i, e) in _list(root['gravity'], r'$.gravity').indexed)
          _gravity(e, '\$.gravity[$i]'),
      ],
      heading: [
        for (final (i, e) in _list(root['heading'], r'$.heading').indexed)
          _heading(e, '\$.heading[$i]'),
      ],
      expect: root.containsKey('expect')
          ? _map(root['expect'], r'$.expect', null)
          : const {},
    );
  }

  /// [SensorFixture.fromJson] of a JSON document.
  factory SensorFixture.parse(String source) =>
      SensorFixture.fromJson(jsonDecode(source));

  final String name;
  final String description;
  final List<GravitySample> gravity;
  final List<Heading> heading;
  final Map<String, Object?> expect;
}

/// The gravity vector of a phone tilted by [pitch] and [roll] degrees (the
/// angles of `TiltReading`), face up unless [faceDown]; the inverse of
/// `TiltReading.fromGravity`, for synthetic fixtures. Throws when no tilt has
/// both angles (`sin²(pitch) + sin²(roll)` above 1).
Vector3 gravityForTilt({
  required double pitch,
  required double roll,
  bool faceDown = false,
  double magnitude = standardGravity,
}) {
  checkFinite(pitch, 'pitch');
  checkFinite(roll, 'roll');
  final y = math.sin(pitch / degreesPerRadian);
  final x = math.sin(roll / degreesPerRadian);
  final zz = 1 - x * x - y * y;
  if (pitch.abs() > 90 || roll.abs() > 90 || zz < -1e-9) {
    throw ArgumentError('no tilt has pitch $pitch° and roll $roll°');
  }
  final z = math.sqrt(math.max(0, zz)) * (faceDown ? -1 : 1);
  return Vector3(x * magnitude, y * magnitude, z * magnitude);
}

GravitySample _gravity(Object? json, String at) {
  final m = _map(json, at, const {'t_us', 'g'});
  final g = _list(m['g'], '$at.g');
  if (g.length != 3) {
    throw FormatException('$at.g: expected 3 numbers, got ${g.length}');
  }
  return GravitySample(
    Vector3(
      _number(g[0], '$at.g[0]'),
      _number(g[1], '$at.g[1]'),
      _number(g[2], '$at.g[2]'),
    ),
    _time(m['t_us'], '$at.t_us'),
  );
}

Heading _heading(Object? json, String at) {
  final m = _map(json, at, const {
    't_us',
    'screenTop',
    'backCamera',
    'pitch',
    'roll',
    'accuracy',
    'fieldMicroTesla',
  });
  final accuracy = _string(m['accuracy'], '$at.accuracy');
  return Heading(
    headingScreenTop: _number(m['screenTop'], '$at.screenTop'),
    headingBackCamera: _number(m['backCamera'], '$at.backCamera'),
    pitch: _number(m['pitch'], '$at.pitch'),
    roll: _number(m['roll'], '$at.roll'),
    accuracy: HeadingAccuracy.values.firstWhere(
      (a) => a.name == accuracy,
      orElse: () => throw FormatException(
        '$at.accuracy: expected one of '
        '${HeadingAccuracy.values.map((a) => a.name).join(', ')}, '
        'got $accuracy',
      ),
    ),
    fieldMicroTesla: _number(m['fieldMicroTesla'], '$at.fieldMicroTesla'),
    timestamp: _time(m['t_us'], '$at.t_us'),
  );
}

Map<String, Object?> _map(Object? json, String at, Set<String>? keys) {
  if (json is! Map<String, Object?>) {
    throw FormatException('$at: expected an object');
  }
  if (keys != null) {
    for (final k in json.keys) {
      if (!keys.contains(k)) throw FormatException('$at: unknown key "$k"');
    }
  }
  return json;
}

List<Object?> _list(Object? json, String at) => json == null
    ? const []
    : json is List<Object?>
    ? json
    : throw FormatException('$at: expected a list');

String _string(Object? json, String at) =>
    json is String ? json : throw FormatException('$at: expected a string');

double _number(Object? json, String at) => json is num && json.isFinite
    ? json.toDouble()
    : throw FormatException('$at: expected a finite number');

Duration _time(Object? json, String at) => json is int
    ? Duration(microseconds: json)
    : throw FormatException('$at: expected whole microseconds');

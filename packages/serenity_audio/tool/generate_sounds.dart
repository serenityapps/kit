// Generates SerenitySounds (and app cue sets) as small WAV files.
//
//   dart run tool/generate_sounds.dart                 # kit set into assets/sounds/
//   dart run tool/generate_sounds.dart --set breathe --out <app>/assets/sounds
//
// Run from packages/serenity_audio. Everything is synthesised here from sine
// partials, exponential envelopes and a seeded xorshift noise source: no
// recording, sample or third-party material, so the files are the project's
// own work under Apache-2.0 (assets/ASSETS.yaml). Output is 22.05 kHz mono
// 16-bit PCM WAV, which the engine decodes without the Xiph codecs
// (no_xiph_libs, kit ADR 0010). The same input gives the same bytes on the
// same platform; across platforms a libm difference can move a sample by one
// step, which test/serenity_sounds_test.dart allows.
//
// After changing a recipe: run this, then `serenity_tool assets --write` at
// the kit root to update the SHA-256s in ASSETS.yaml and NOTICE, and keep the
// lengths in lib/src/serenity_sounds.dart equal to the ones here.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

/// Sample rate of every generated file.
const sampleRate = 22050;

/// One generated sound: [name].wav, [milliseconds] long.
class Recipe {
  const Recipe(this.name, this.milliseconds, this.render);

  final String name;
  final int milliseconds;

  /// The samples, peak-normalised later; [frames] long.
  final List<double> Function(int frames) render;

  int get frames => (milliseconds * sampleRate / 1000).round();
}

/// The sets this script writes: `kit` is SerenitySounds (bundled in
/// serenity_audio); `breathe` is the breathe app's in, out and hold tones,
/// written into the app's own assets/sounds/ (specs/breathe.md §8.2).
final sets = <String, List<Recipe>>{
  'kit': [
    Recipe('click', 25, (n) => _tick(n, hz: 2500, tau: 0.004, peak: 0.7)),
    Recipe('accent', 25, (n) => _tick(n, hz: 3200, tau: 0.005, peak: 0.89)),
    Recipe('sub', 25, (n) => _tick(n, hz: 1800, tau: 0.003, peak: 0.45)),
    const Recipe('woodblock', 60, _woodblock),
    Recipe('beep_short', 120, (n) => _beep(n, hz: 880, release: 0.01)),
    Recipe('beep_long', 500, (n) => _beep(n, hz: 880, release: 0.02)),
    Recipe('work_start', 300, (n) => _twoTone(n, first: 660, second: 990)),
    Recipe('rest_start', 300, (n) => _twoTone(n, first: 990, second: 660)),
    const Recipe('finish', 700, _finish),
    Recipe('chime', 1200, (n) => _chime(n, hz: 784, peak: 0.5)),
  ],
  'breathe': [
    Recipe('breathe_in', 900, (n) => _chime(n, hz: 523.25, peak: 0.45)),
    Recipe('breathe_out', 900, (n) => _chime(n, hz: 392, peak: 0.45)),
    Recipe('breathe_hold', 600, (n) => _chime(n, hz: 659.25, peak: 0.35)),
  ],
};

/// [recipe] as a whole WAV file.
Uint8List renderWav(Recipe recipe) => wav(recipe.render(recipe.frames));

void main(List<String> args) {
  var set = 'kit';
  String? out;
  for (var i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '--set' when i + 1 < args.length:
        set = args[++i];
      case '--out' when i + 1 < args.length:
        out = args[++i];
      default:
        stderr.writeln(
          'usage: dart run tool/generate_sounds.dart [--set kit|breathe] '
          '[--out dir]',
        );
        exit(64);
    }
  }
  final recipes = sets[set];
  if (recipes == null) {
    stderr.writeln('unknown set "$set"; sets: ${sets.keys.join(', ')}');
    exit(64);
  }
  final dir = Directory(out ?? 'assets/sounds')..createSync(recursive: true);
  for (final r in recipes) {
    final bytes = renderWav(r);
    File('${dir.path}/${r.name}.wav').writeAsBytesSync(bytes);
    stdout.writeln('${dir.path}/${r.name}.wav  ${bytes.length} bytes');
  }
}

// ------------------------------------------------------------ synthesis

double _t(int i) => i / sampleRate;

double _sine(double hz, double t) => math.sin(2 * math.pi * hz * t);

/// Raised-cosine fade over [seconds] from the start ([fadeIn]) or to the end.
double _fade(int i, int n, double seconds, {required bool fadeIn}) {
  final len = (seconds * sampleRate).round();
  final k = fadeIn ? i : n - 1 - i;
  if (k >= len) return 1;
  return 0.5 - 0.5 * math.cos(math.pi * k / len);
}

double _edges(int i, int n, double attack, double release) =>
    _fade(i, n, attack, fadeIn: true) * _fade(i, n, release, fadeIn: false);

/// Seeded xorshift32 noise in [-1, 1].
class _Noise {
  int _s = 0x9E3779B9;

  double next() {
    _s ^= (_s << 13) & 0xFFFFFFFF;
    _s ^= _s >> 17;
    _s ^= (_s << 5) & 0xFFFFFFFF;
    return _s / 0x7FFFFFFF - 1;
  }
}

List<double> _normalise(List<double> x, double peak) {
  var max = 0.0;
  for (final v in x) {
    if (v.abs() > max) max = v.abs();
  }
  return [for (final v in x) v * peak / max];
}

/// Metronome tick: a damped sine with a short noise transient.
List<double> _tick(
  int n, {
  required double hz,
  required double tau,
  required double peak,
}) {
  final noise = _Noise();
  return _normalise([
    for (var i = 0; i < n; i++)
      (_sine(hz, _t(i)) * math.exp(-_t(i) / tau) +
              0.3 * noise.next() * math.exp(-_t(i) / 0.0015)) *
          _edges(i, n, 0.0003, 0.003),
  ], peak);
}

/// Two damped inharmonic partials and a knock: a wood block.
List<double> _woodblock(int n) {
  final noise = _Noise();
  return _normalise([
    for (var i = 0; i < n; i++)
      (0.6 * _sine(880, _t(i)) * math.exp(-_t(i) / 0.012) +
              0.4 * _sine(1740, _t(i)) * math.exp(-_t(i) / 0.008) +
              0.15 * noise.next() * math.exp(-_t(i) / 0.001)) *
          _edges(i, n, 0.0003, 0.005),
  ], 0.7);
}

/// A plain sine beep with soft edges.
List<double> _beep(int n, {required double hz, required double release}) =>
    _normalise([
      for (var i = 0; i < n; i++)
        _sine(hz, _t(i)) * _edges(i, n, 0.005, release),
    ], 0.6);

/// Two beeps of 140 ms, 10 ms apart: rising for work, falling for rest.
List<double> _twoTone(int n, {required double first, required double second}) {
  final half = (0.14 * sampleRate).round();
  final gap = (0.01 * sampleRate).round();
  return _normalise([
    for (var i = 0; i < n; i++)
      if (i < half)
        _sine(first, _t(i)) * _edges(i, half, 0.005, 0.01)
      else if (i < half + gap)
        0
      else
        _sine(second, _t(i - half - gap)) *
            _edges(i - half - gap, n - half - gap, 0.005, 0.02),
  ], 0.6);
}

/// Three rising notes (C5, E5, G5) that ring on.
List<double> _finish(int n) {
  const notes = [
    (0.0, 523.25, 0.15),
    (0.16, 659.25, 0.15),
    (0.32, 783.99, 0.25),
  ];
  return _normalise([
    for (var i = 0; i < n; i++)
      _edges(i, n, 0.003, 0.03) *
          notes.fold<double>(0, (sum, note) {
            final t = _t(i) - note.$1;
            if (t < 0) return sum;
            final env = math.exp(-t / note.$3) * math.min(1, t / 0.003);
            return sum +
                env * (_sine(note.$2, t) + 0.3 * _sine(2 * note.$2, t));
          }),
  ], 0.6);
}

/// A soft bell: inharmonic partials, the higher ones dying first.
List<double> _chime(int n, {required double hz, required double peak}) {
  const partials = [
    (1.0, 1.0, 0.6),
    (2.0, 0.5, 0.35),
    (3.0, 0.25, 0.25),
    (4.2, 0.15, 0.15),
    (5.4, 0.08, 0.1),
  ];
  return _normalise([
    for (var i = 0; i < n; i++)
      _edges(i, n, 0.003, 0.03) *
          partials.fold<double>(
            0,
            (sum, p) =>
                sum + p.$2 * _sine(hz * p.$1, _t(i)) * math.exp(-_t(i) / p.$3),
          ),
  ], peak);
}

// ------------------------------------------------------------ WAV

/// [samples] in [-1, 1] as a 16-bit mono PCM WAV file at [sampleRate].
Uint8List wav(List<double> samples) {
  final data = samples.length * 2;
  final b = ByteData(44 + data);
  void ascii(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      b.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  b.setUint32(4, 36 + data, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  b
    ..setUint32(16, 16, Endian.little) // fmt chunk size
    ..setUint16(20, 1, Endian.little) // PCM
    ..setUint16(22, 1, Endian.little) // mono
    ..setUint32(24, sampleRate, Endian.little)
    ..setUint32(28, sampleRate * 2, Endian.little) // byte rate
    ..setUint16(32, 2, Endian.little) // block align
    ..setUint16(34, 16, Endian.little); // bits per sample
  ascii(36, 'data');
  b.setUint32(40, data, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    final v = (samples[i] * 32767).round().clamp(-32768, 32767);
    b.setInt16(44 + 2 * i, v, Endian.little);
  }
  return b.buffer.asUint8List();
}

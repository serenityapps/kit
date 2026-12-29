import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_audio/serenity_audio.dart';
import 'package:serenity_audio/testing.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_time/testing.dart';

import '../tool/generate_sounds.dart' as gen;

void main() {
  test('ten sounds, each named once, keyed under the package', () {
    expect(SerenitySounds.all, hasLength(10));
    expect({for (final s in SerenitySounds.all) s.name}, hasLength(10));
    expect(
      SerenitySounds.chime.path,
      'packages/serenity_audio/assets/sounds/chime.wav',
    );
    expect(SerenitySounds.beepShort.name, 'beep_short');
  });

  test('the bundled files are the generator output (one step of libm '
      'slack) and as long as declared', () {
    final recipes = {for (final r in gen.sets['kit']!) r.name: r};
    expect(recipes.keys.toSet(), {for (final s in SerenitySounds.all) s.name});
    var total = 0;
    for (final s in SerenitySounds.all) {
      final file = File('assets/sounds/${s.name}.wav').readAsBytesSync();
      total += file.length;
      final made = gen.renderWav(recipes[s.name]!);
      expect(file.length, made.length, reason: s.name);
      expect(file.sublist(0, 44), made.sublist(0, 44), reason: s.name);
      final a = ByteData.sublistView(file);
      final b = ByteData.sublistView(made);
      for (var i = 44; i < file.length; i += 2) {
        final d = a.getInt16(i, Endian.little) - b.getInt16(i, Endian.little);
        expect(d.abs(), lessThanOrEqualTo(1), reason: '${s.name} at $i');
      }
      // 22.05 kHz mono 16-bit PCM: decodable without the Xiph codecs.
      expect(String.fromCharCodes(file.sublist(0, 4)), 'RIFF');
      expect(a.getUint16(20, Endian.little), 1);
      expect(a.getUint16(22, Endian.little), 1);
      expect(a.getUint32(24, Endian.little), 22050);
      expect(a.getUint16(34, Endian.little), 16);
      final frames = a.getUint32(40, Endian.little) ~/ 2;
      final length = Duration(microseconds: frames * 1000000 ~/ 22050);
      expect(
        (length - s.length).abs(),
        lessThan(const Duration(milliseconds: 1)),
        reason: s.name,
      );
      expect(recipes[s.name]!.milliseconds, s.length.inMilliseconds);
    }
    expect(total, lessThan(160 * 1024), reason: 'keep the kit small');
  });

  test("the breathe set renders the app's in, out and hold tones", () {
    final names = [for (final r in gen.sets['breathe']!) r.name];
    expect(names, ['breathe_in', 'breathe_out', 'breathe_hold']);
    for (final r in gen.sets['breathe']!) {
      final wav = gen.renderWav(r);
      expect(wav.length, 44 + r.frames * 2);
    }
  });

  test('pubspec bundles assets/sounds/', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('    - assets/sounds/'));
  });

  group('load', () {
    late FakeAudioEngine engine;

    setUp(() {
      engine = FakeAudioEngine(profile: AudioProfile.cues, clock: FakeClock());
    });

    test('every sound by its asset key', () async {
      final r = await SerenitySounds.load(engine);
      final sounds = (r as Ok<Map<SoundAsset, Sound>>).value;
      expect(sounds.keys, SerenitySounds.all);
      expect(sounds[SerenitySounds.click]!.source, SerenitySounds.click.path);
      final one = await SerenitySounds.chime.load(engine);
      expect((one as Ok<Sound>).value.source, SerenitySounds.chime.path);
    });

    test('a sound that fails frees the ones loaded before it', () async {
      engine.missingAssets.add(SerenitySounds.chime.path);
      final r = await SerenitySounds.load(engine, [
        SerenitySounds.click,
        SerenitySounds.chime,
        SerenitySounds.accent,
      ]);
      expect(
        (r as Error<Map<SoundAsset, Sound>>).error,
        isA<AudioLoadFailed>(),
      );
      expect(engine.loaded, isEmpty);
    });
  });

  test('sound assets compare by value', () {
    const a = SoundAsset('chime', Duration(milliseconds: 1200));
    expect(a, SerenitySounds.chime);
    expect(a.hashCode, SerenitySounds.chime.hashCode);
    expect(a, isNot(const SoundAsset('chime', Duration(seconds: 1))));
    expect(a.toString(), 'SoundAsset(chime, 0:00:01.200000)');
  });
}

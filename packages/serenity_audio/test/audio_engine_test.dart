import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_audio/serenity_audio.dart';
import 'package:serenity_core/serenity_core.dart';

void main() {
  test('profiles apply their session policy', () {
    expect(AudioProfile.cues.sessionPolicy, AudioSessionPolicy.mixWithOthers);
    expect(AudioProfile.playback.sessionPolicy, AudioSessionPolicy.playback);
    expect(
      AudioProfile.mixWithOthers.sessionPolicy,
      AudioSessionPolicy.mixWithOthers,
    );
    expect(AudioProfile.cues.lowLatency, isTrue);
    expect(AudioProfile.cues.bufferFrames, lessThan(1024));
    expect(maxVoices, 64);
  });

  test('sounds and voices compare by id', () {
    expect(const Sound(1, source: 'a'), const Sound(1, source: 'b'));
    expect(const Sound(1).hashCode, const Sound(1, source: 'x').hashCode);
    expect(const Sound(1), isNot(const Sound(2)));
    expect(const Sound(3, source: 'a.wav').toString(), 'Sound(3, a.wav)');
    expect(const Voice(1), const Voice(1));
    expect(const Voice(1).hashCode, const Voice(1).hashCode);
    expect(Voice.none.isNone, isTrue);
    expect(const Voice(0).isNone, isFalse);
    expect(const Voice(7).toString(), 'Voice(7)');
  });

  test('interruptions compare by value', () {
    const a = AudioInterruption(
      phase: InterruptionPhase.ended,
      shouldResume: true,
    );
    const b = AudioInterruption(
      phase: InterruptionPhase.ended,
      shouldResume: true,
    );
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a, isNot(const AudioInterruption(phase: InterruptionPhase.ended)));
    expect(a.duckOnly, isFalse);
    expect(
      a.toString(),
      'AudioInterruption(ended, duckOnly: false, shouldResume: true)',
    );
  });

  test('exceptions say what failed', () {
    expect(const AudioEngineInUse().toString(), 'AudioEngineInUse');
    expect(
      const AudioEngineUnavailable('no device').toString(),
      'AudioEngineUnavailable: no device',
    );
    expect(
      const AudioLoadFailed('a.ogg', 'no decoder').toString(),
      'AudioLoadFailed(a.ogg): no decoder',
    );
  });
}

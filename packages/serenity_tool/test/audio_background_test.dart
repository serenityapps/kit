import 'dart:io';

import 'package:serenity_tool/src/sync/audio_background.dart';
import 'package:test/test.dart';

import 'support.dart';

const manifest = 'android/app/src/main/AndroidManifest.xml';
const activity =
    'android/app/src/main/kotlin/org/serenityapps/syncapp/MainActivity.kt';
const plist = 'ios/Runner/Info.plist';

void yaml(String dir, String text) =>
    File('$dir/serenity.yaml')
        .writeAsStringSync('kind: app\nid: org.serenityapps.syncapp\n$text\n');

/// The sync fixture app with [text] in serenity.yaml, synced; with [plugin],
/// its lock has audio_service (as serenity_audio brings it).
Future<String> synced(String text, {bool plugin = true}) async {
  final dir = syncApp(syncKit(), edit: (d) => yaml(d, text));
  final r = await tool(['sync', '--project', dir]);
  expect(r.code, 0, reason: r.err);
  // After sync, which seeds the lock from the kit lock (PLATFORM §3.1).
  if (plugin) addLockEntry(dir, audioServicePackage, '0.18.19');
  return dir;
}

Future<String> check(String dir) async =>
    (await tool(['check', '--project', dir])).out;

void main() {
  group('check: audio.background (PLT-31b)', () {
    test('synced with serenity_audio in the lock: no audio-background '
        'finding', () async {
      final dir = await synced('audio: {background: true}');
      expect(missingAudioPieces(dir), isEmpty);
      expect(await check(dir), isNot(contains('audio-background')));
    });

    test('without audio_service in the lock it fails', () async {
      final dir = await synced('audio: {background: true}', plugin: false);
      expect(
        await check(dir),
        contains(
          'FAIL audio-background: serenity.yaml audio.background is true but '
          'pubspec.lock has no audio_service',
        ),
      );
    });

    test('each piece sync writes is reported when missing', () async {
      final dir = await synced('audio: {background: true}');
      replaceIn(
        '$dir/$activity',
        ': AudioServiceActivity()',
        ': FlutterActivity()',
      );
      replaceIn(
        '$dir/$manifest',
        'android:foregroundServiceType="mediaPlayback"',
        '',
      );
      replaceIn(
        '$dir/$manifest',
        'android:name="com.ryanheise.audioservice.MediaButtonReceiver"',
        'android:name="x.Receiver"',
      );
      replaceIn(
        '$dir/$manifest',
        '"android.permission.WAKE_LOCK"',
        '"android.permission.X"',
      );
      replaceIn(
        '$dir/$plist',
        '<string>audio</string>',
        '<string>fetch</string>',
      );
      expect(missingAudioPieces(dir), [
        'MainActivity does not extend AudioServiceActivity',
        'the manifest has no com.ryanheise.audioservice.AudioService '
            'mediaPlayback service',
        'the manifest has no com.ryanheise.audioservice.MediaButtonReceiver',
        'the manifest lacks android.permission.WAKE_LOCK',
        'Info.plist has no UIBackgroundModes audio',
      ]);
      final out = await check(dir);
      expect(
        out,
        allOf(
          contains(
            'FAIL audio-background: audio.background is true but MainActivity '
            'does not extend AudioServiceActivity; run `serenity_tool sync`',
          ),
          contains('the manifest lacks android.permission.WAKE_LOCK'),
          contains('FAIL managed-file'),
        ),
      );
    });

    test('the fragment base class and audio after another background mode '
        'count', () async {
      final dir = await synced('audio: {background: true}');
      replaceIn(
        '$dir/$activity',
        ': AudioServiceActivity()',
        ': AudioServiceFragmentActivity()',
      );
      replaceIn(
        '$dir/$plist',
        '<array>\n\t\t<string>audio</string>',
        '<array>\n\t\t<string>fetch</string>\n\t\t<string>audio</string>',
      );
      expect(missingAudioPieces(dir), isEmpty);
    });

    test('missing files are left to the managed-file check', () async {
      final dir = await synced('audio: {background: true}');
      File('$dir/$manifest').deleteSync();
      File('$dir/$plist').deleteSync();
      Directory('$dir/android/app/src/main/kotlin').deleteSync(recursive: true);
      expect(missingAudioPieces(dir), isEmpty);
    });

    test('an app that constructs AudioServiceBackgroundPlayback without '
        'audio.background fails; a comment or no plugin does not', () async {
      final dir = await synced('');
      final main = File('$dir/lib/main.dart')..createSync(recursive: true);
      main.writeAsStringSync(
        '// AudioServiceBackgroundPlayback comes later.\nvoid main() {}\n',
      );
      expect(await check(dir), isNot(contains('audio-background')));
      main.writeAsStringSync(
        'final p = AudioServiceBackgroundPlayback(channelName: "x");\n',
      );
      expect(
        await check(dir),
        contains(
          'FAIL audio-background: lib/ constructs AudioServiceBackgroundPlayback '
          'but serenity.yaml audio.background is false',
        ),
      );
      final plain = await synced('', plugin: false);
      File('$plain/lib/main.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync(main.readAsStringSync());
      expect(await check(plain), isNot(contains('audio-background')));
    });

    test('a broken serenity.yaml is not reported here', () async {
      final dir = await synced('');
      File('$dir/serenity.yaml').writeAsStringSync('android: {tiles: [x]}\n');
      final out = await check(dir);
      expect(out, isNot(contains('audio-background')));
      expect(out, contains('FAIL serenity-yaml'));
    });
  });
}

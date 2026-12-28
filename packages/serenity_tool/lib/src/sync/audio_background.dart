import 'dart:io';

import '../check/check.dart' show Project;
import '../files.dart';
import '../finding.dart';
import '../policy/policy.dart' show libFiles;
import 'app_config.dart';
import 'plan.dart' show infoPlistPath, manifestPath;

/// The plugin `audio.background` sets up; serenity_audio brings it.
const audioServicePackage = 'audio_service';

/// The class an app constructs for the background media session
/// (serenity_audio, PLT-31b).
const backgroundPlaybackClass = 'AudioServiceBackgroundPlayback';

/// `check`: `serenity.yaml audio.background` and the app agree (PLATFORM §6,
/// §7.2, PLT-31b). With `audio.background: true` the lock must have
/// `audio_service` (through serenity_audio) and the pieces sync writes for
/// it must be there: without them `AudioService.init` fails or Android
/// refuses the foreground service. With it false, an app that constructs
/// [backgroundPlaybackClass] would ship without them. A missing or broken
/// `serenity.yaml` is `derivedDuplicates`' finding, not this one's.
List<Finding> audioBackground(Project project) {
  final AppConfig config;
  try {
    config = AppConfig.read(project.dir);
  } on ToolException {
    return const [];
  }
  final plugin = project.lock.containsKey(audioServicePackage);
  if (!config.audioBackground) {
    return [
      if (plugin && _constructsPlayback(project.dir))
        const Finding(
          'audio-background',
          'lib/ constructs $backgroundPlaybackClass but serenity.yaml '
              'audio.background is false: set it to true and run '
              '`serenity_tool sync` (foreground service, media button '
              'receiver, their permissions, MainActivity : '
              'AudioServiceActivity, UIBackgroundModes audio)',
        ),
    ];
  }
  return [
    if (!plugin)
      const Finding(
        'audio-background',
        'serenity.yaml audio.background is true but pubspec.lock has no '
            '$audioServicePackage: depend on serenity_audio (its '
            '$backgroundPlaybackClass), or set audio.background: false',
      ),
    for (final missing in missingAudioPieces(project.dir))
      Finding(
        'audio-background',
        'audio.background is true but $missing; run `serenity_tool sync`',
      ),
  ];
}

const _service = 'com.ryanheise.audioservice.AudioService';
const _receiver = 'com.ryanheise.audioservice.MediaButtonReceiver';
final _audioActivity = RegExp(
  r'class MainActivity\s*:\s*AudioService(Fragment)?Activity\(\)',
);
final _serviceLine = RegExp(
  '<service android:name="${RegExp.escape(_service)}"[^>]*'
  'android:foregroundServiceType="mediaPlayback"',
);
final _audioMode = RegExp(
  r'<key>UIBackgroundModes</key>\s*<array>(\s*<string>[^<]*</string>)*?'
  r'\s*<string>audio</string>',
);

/// What sync writes for `audio.background` that the app's files lack, in
/// words; files that are missing altogether are the managed-file check's.
List<String> missingAudioPieces(String dir) {
  String? read(String path) {
    final f = File(join(dir, path));
    return f.existsSync() ? f.readAsStringSync() : null;
  }

  final manifest = read(manifestPath);
  final plist = read(infoPlistPath);
  final kotlin = Directory(join(dir, 'android/app/src/main/kotlin'));
  final activities = kotlin.existsSync()
      ? [
          for (final f in kotlin.listSync(recursive: true).whereType<File>())
            if (f.path.endsWith('/MainActivity.kt')) f.readAsStringSync(),
        ]
      : const <String>[];
  return [
    if (activities.length == 1 && !_audioActivity.hasMatch(activities.single))
      'MainActivity does not extend AudioServiceActivity',
    if (manifest != null) ...[
      if (!_serviceLine.hasMatch(manifest))
        'the manifest has no $_service mediaPlayback service',
      if (!manifest.contains('android:name="$_receiver"'))
        'the manifest has no $_receiver',
      for (final p in const [
        'FOREGROUND_SERVICE',
        'FOREGROUND_SERVICE_MEDIA_PLAYBACK',
        'WAKE_LOCK',
      ])
        if (!manifest.contains('"android.permission.$p"'))
          'the manifest lacks android.permission.$p',
    ],
    if (plist != null && !_audioMode.hasMatch(plist))
      'Info.plist has no UIBackgroundModes audio',
  ];
}

bool _constructsPlayback(String dir) => libFiles(
  dir,
  dir,
  'app',
).any((f) => f.source.tokens.any((t) => t.isIdent(backgroundPlaybackClass)));

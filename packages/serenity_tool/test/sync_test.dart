import 'dart:convert';
import 'dart:io';

import 'package:serenity_tool/src/files.dart';
import 'package:serenity_tool/src/lockfile.dart';
import 'package:serenity_tool/src/sync/ancestry.dart';
import 'package:serenity_tool/src/sync/locales.dart';
import 'package:serenity_tool/src/sync/pubspec_edit.dart';
import 'package:serenity_tool/src/sync/render.dart';
import 'package:test/test.dart';

import 'support.dart';

const ref1 = '1111111111111111111111111111111111111111';

Future<Run> sync(String dir, [List<String> extra = const []]) =>
    tool(['sync', '--project', dir, ...extra]);

void yaml(String dir, String text) =>
    File('$dir/serenity.yaml')
        .writeAsStringSync('kind: app\nid: org.serenityapps.syncapp\n$text\n');

const manifest = 'android/app/src/main/AndroidManifest.xml';
const activity =
    'android/app/src/main/kotlin/org/serenityapps/syncapp/MainActivity.kt';

/// Runs sync on a fresh app whose serenity.yaml has [text]; expects exit 0.
Future<String> synced(String text, {void Function(String dir)? edit}) async {
  final kit = syncKit();
  final dir = syncApp(
    kit,
    edit: (d) {
      yaml(d, text);
      edit?.call(d);
    },
  );
  final r = await sync(dir);
  expect(r.code, 0, reason: r.err);
  return dir;
}

void main() {
  group('sync v1 (PLT-14b)', () {
    test('writes the managed files; a second run changes nothing; check then '
        'passes', () async {
      final kit = syncKit();
      final dir = syncApp(kit);
      final first = await sync(dir);
      expect(first.code, 0, reason: first.err);
      expect(
        first.out,
        allOf(
          contains('wrote .github/workflows/app.yml'),
          contains('wrote android/app/build.gradle.kts'),
          contains('wrote ios/Runner/PrivacyInfo.xcprivacy'),
          isNot(contains('wrote pubspec.lock')),
          isNot(contains('flutter pub get')),
        ),
      );
      expect(
        read(dir, '.github/workflows/app.yml'),
        contains('ci.yml@af0374e68feabf7c48fbf9619d3a9b5783dfa9d8'),
      );
      expect(
        read(dir, 'android/gradle/wrapper/gradle-wrapper.properties'),
        contains('gradle-9.5.0-all.zip'),
      );
      final gradle = read(dir, 'android/app/build.gradle.kts');
      expect(gradle, contains('    compileSdk = 36\n'));
      expect(gradle, contains('        minSdk = 24\n'));
      expect(gradle, isNot(contains('flutter.minSdkVersion')));
      expect(gradle, isNot(contains('isCoreLibraryDesugaringEnabled')));
      expect(gradle, isNot(contains('\n\n\n')));
      expect(
        RegExp('compileOptions').allMatches(gradle).length,
        1,
        reason: gradle,
      );
      expect(
        read(dir, 'ios/Runner/PrivacyInfo.xcprivacy'),
        allOf(
          contains('<string>CA92.1</string>'),
          contains('<string>C617.1</string>'),
          isNot(contains('DiskSpace')),
          contains('<key>NSPrivacyTracking</key>\n\t<false/>'),
        ),
      );
      expect(read(dir, activity), contains(': FlutterActivity()'));
      final second = await sync(dir);
      expect(second.out, contains('serenity_tool sync: up to date'));
      final check = await tool(['check', '--project', dir]);
      expect(check.out, contains('serenity_tool check: passed'));
    });

    test('the managed l10n.yaml is strict (PLATFORM §7.10, ENGINEERING '
        '§10)', () async {
      final dir = await synced('');
      expect(
        read(dir, 'l10n.yaml'),
        allOf(
          matches(
            RegExp(r'^required-resource-attributes: true\b', multiLine: true),
          ),
          matches(
            RegExp(
              r'^untranslated-messages-file: build/untranslated.json\b',
              multiLine: true,
            ),
          ),
          matches(RegExp(r'^use-escaping: true\b', multiLine: true)),
        ),
      );
    });

    test(
      'check fails when a managed file differs or cannot be planned',
      () async {
        final kit = syncKit();
        final dir = syncApp(kit);
        await sync(dir);
        File('$dir/analysis_options.yaml').writeAsStringSync('# mine\n');
        final r = await tool(['check', '--project', dir]);
        expect(r.code, 1);
        expect(
          r.out,
          contains(
            'FAIL managed-file: analysis_options.yaml differs from what '
            '`serenity_tool sync` writes',
          ),
        );
        File('$dir/$manifest').deleteSync();
        expect(
          (await tool(['check', '--project', dir])).out,
          contains('FAIL managed-file: missing $manifest'),
        );
      },
    );

    test('--kit-dir and --app are honoured', () async {
      final kit = syncKit();
      final dir = syncApp(kit);
      final r = await sync(dir, ['--kit-dir', kit, '--app', 'other']);
      expect(r.code, 0, reason: r.err);
      expect(r.out, contains('from the kit at $kit'));
    });

    test('audio.background: permissions, service, base class, background '
        'mode', () async {
      final dir = await synced('audio: {background: true}');
      final m = read(dir, manifest);
      for (final p in [
        'FOREGROUND_SERVICE',
        'FOREGROUND_SERVICE_MEDIA_PLAYBACK',
        'WAKE_LOCK',
      ]) {
        expect(
          m,
          contains('<uses-permission android:name="android.permission.$p"/>'),
        );
      }
      expect(
        m,
        contains(
          '<service android:name="com.ryanheise.audioservice.AudioService" '
          'android:exported="false" android:foregroundServiceType='
          '"mediaPlayback">',
        ),
      );
      expect(
        m,
        contains('<action android:name="android.intent.action.MEDIA_BUTTON"/>'),
      );
      final a = read(dir, activity);
      expect(
        a,
        contains('import com.ryanheise.audioservice.AudioServiceActivity'),
      );
      expect(a, contains('class MainActivity : AudioServiceActivity()'));
      expect(a, isNot(contains('FlutterActivity')));
      expect(
        read(dir, 'ios/Runner/Info.plist'),
        contains(
          '\t<key>UIBackgroundModes</key>\n\t<array>\n\t\t<string>audio</string>',
        ),
      );
    });

    test('audio.speech: the TTS <queries> intent', () async {
      final dir = await synced('audio: {speech: true}');
      expect(
        read(dir, manifest),
        contains('<action android:name="android.intent.action.TTS_SERVICE"/>'),
      );
    });

    test('android.foreground_services and exact_alarm', () async {
      var dir = await synced(
        'android: {foreground_services: [microphone, health], exact_alarm: use}',
      );
      var m = read(dir, manifest);
      expect(
        RegExp('android.permission.FOREGROUND_SERVICE"').allMatches(m).length,
        1,
      );
      expect(m, contains('FOREGROUND_SERVICE_MICROPHONE'));
      expect(m, contains('FOREGROUND_SERVICE_HEALTH'));
      expect(m, contains('USE_EXACT_ALARM'));
      expect(
        m,
        contains(
          '"android.permission.SCHEDULE_EXACT_ALARM" '
          'android:maxSdkVersion="32"/>',
        ),
      );
      dir = await synced('android: {exact_alarm: schedule}');
      m = read(dir, manifest);
      expect(m, contains('"android.permission.SCHEDULE_EXACT_ALARM"/>'));
      expect(m, isNot(contains('USE_EXACT_ALARM')));
    });

    test('notify.system_changes: boot permission, kit receiver, background '
        'entrypoints; turning it off deletes the generated file', () async {
      final dir = await synced('notify: {system_changes: true}');
      final m = read(dir, manifest);
      expect(m, contains('android.permission.RECEIVE_BOOT_COMPLETED'));
      expect(
        m,
        contains(
          '<receiver android:name="org.serenityapps.notify.SystemChangeReceiver" '
          'android:exported="false">',
        ),
      );
      expect(m, contains('"android.intent.action.MY_PACKAGE_REPLACED"'));
      final e = read(dir, 'lib/background_entrypoints.dart');
      expect(e, contains('serenitySystemChange'));
      expect(e, isNot(contains('serenityWidgetAction')));
      expect(e, isNot(contains('%%')));
      yaml(dir, 'notify: {system_changes: false}');
      final r = await sync(dir);
      expect(r.out, contains('wrote lib/background_entrypoints.dart'));
      expect(
        File('$dir/lib/background_entrypoints.dart').existsSync(),
        isFalse,
      );
    });

    test('a hand-written background_entrypoints.dart is left alone', () async {
      final dir = await synced(
        '',
        edit: (d) => File('$d/lib/background_entrypoints.dart')
          ..createSync(recursive: true)
          ..writeAsStringSync('// mine\n'),
      );
      expect(read(dir, 'lib/background_entrypoints.dart'), '// mine\n');
    });

    test('homewidget: background receiver and widget entry point', () async {
      final dir = await synced('homewidget: {android: [counter]}');
      expect(read(dir, manifest), contains('HomeWidgetBackgroundReceiver'));
      final e = read(dir, 'lib/background_entrypoints.dart');
      expect(e, contains('serenityWidgetAction'));
      expect(e, isNot(contains('serenitySystemChange')));
    });

    test('capabilities: notify derives permissions and desugaring; files adds '
        'a privacy row', () async {
      final dir = await synced('capabilities: [notify, files]');
      final m = read(dir, manifest);
      expect(m, contains('android.permission.POST_NOTIFICATIONS'));
      expect(m, contains('android.permission.VIBRATE'));
      expect(
        read(dir, 'android/app/build.gradle.kts'),
        contains('        isCoreLibraryDesugaringEnabled = true'),
      );
      expect(
        read(dir, 'ios/Runner/PrivacyInfo.xcprivacy'),
        contains('<string>E174.1</string>'),
      );
    });

    test('serenity_billing in the lock derives the Play Billing permissions; '
        'idempotent; check passes (kit ADR 0008)', () async {
      final dir = await synced('capabilities: [text]', edit: addBilling);
      final m = read(dir, manifest);
      for (final p in [
        'com.android.vending.BILLING',
        'android.permission.INTERNET',
        'android.permission.ACCESS_NETWORK_STATE',
      ]) {
        expect(m, contains('<uses-permission android:name="$p"/>'));
      }
      expect((await sync(dir)).out, contains('up to date'));
      expect(
        (await tool(['check', '--project', dir])).out,
        contains('serenity_tool check: passed'),
      );
    });

    test('without serenity_billing there is no billing or network permission; '
        'check fails while the manifest still has them', () async {
      final dir = await synced('capabilities: [text]', edit: addBilling);
      final billing = read(dir, manifest);
      replaceIn(
        '$dir/pubspec.lock',
        RegExp(r'  serenity_billing:\n(    .*\n)+'),
        '',
      );
      expect(
        (await tool(['check', '--project', dir])).out,
        contains('FAIL managed-file: $manifest differs'),
      );
      expect((await sync(dir)).code, 0);
      final plain = read(dir, manifest);
      expect(plain, isNot(contains('BILLING')));
      expect(plain, isNot(contains('INTERNET')));
      expect(plain, isNot(contains('ACCESS_NETWORK_STATE')));
      expect(plain, isNot(billing));
    });

    test('flutter_soloud in the lock: sync adds the no_xiph_libs hooks block '
        'once; check fails without it (kit ADR 0010)', () async {
      final kit = syncKit();
      final dir = syncApp(
        kit,
        edit: (d) {
          yaml(d, 'capabilities: [audio]');
          addLockEntry(d, 'flutter_soloud', '5.6.1');
          final pubspec = File('$d/pubspec.yaml');
          final text = pubspec.readAsStringSync();
          pubspec.writeAsStringSync(text.trimRight());
        },
      );
      final before = await tool(['check', '--project', dir]);
      expect(
        before.out,
        contains(
          'FAIL soloud-hooks: pubspec.yaml: the lock has flutter_soloud but '
          'hooks.user_defines.flutter_soloud.no_xiph_libs is not true (run '
          '`serenity_tool sync`, which adds it)',
        ),
      );
      expect((await sync(dir)).code, 0);
      final pubspec = read(dir, 'pubspec.yaml');
      expect(pubspec, endsWith('\n\n$noXiphBlock'));
      expect((await sync(dir)).out, contains('up to date'));
      expect(read(dir, 'pubspec.yaml'), pubspec);
      final after = await tool(['check', '--project', dir]);
      expect(after.out, isNot(contains('soloud-hooks')));
    });

    test('without flutter_soloud no hooks block is added', () async {
      final dir = await synced('');
      expect(read(dir, 'pubspec.yaml'), isNot(contains('hooks:')));
    });

    test('a hooks section without no_xiph_libs is not merged into; a '
        'malformed one is a check finding', () async {
      final kit = syncKit();
      final dir = syncApp(
        kit,
        edit: (d) {
          addLockEntry(d, 'flutter_soloud', '5.6.1');
          File('$d/pubspec.yaml').writeAsStringSync(
            '${read(d, 'pubspec.yaml')}\nhooks:\n  user_defines: {}\n',
          );
        },
      );
      final r = await sync(dir);
      expect(r.code, 1);
      expect(r.err, contains('has a hooks section without'));
      File('$dir/pubspec.yaml').writeAsStringSync(
        read(
          dir,
          'pubspec.yaml',
        ).replaceFirst('hooks:\n  user_defines: {}', 'hooks: 1'),
      );
      expect(
        (await tool(['check', '--project', dir])).out,
        contains('FAIL soloud-hooks: pubspec.yaml: `hooks` is not a map'),
      );
    });

    test('app components: exported false, fgs type, boot receiver derives the '
        'permission', () async {
      final dir = await synced(
        'android:\n'
        '  components:\n'
        '    - {kind: service, class: .StepCounterService, fgs_type: health}\n'
        '    - {kind: receiver, class: .StepBootReceiver, actions: '
        '[BOOT_COMPLETED], exported: false}',
      );
      final m = read(dir, manifest);
      expect(
        m,
        contains(
          '<service android:name=".StepCounterService" android:exported="false" '
          'android:foregroundServiceType="health"/>',
        ),
      );
      expect(m, contains('<receiver android:name=".StepBootReceiver"'));
      expect(m, contains('android.permission.RECEIVE_BOOT_COMPLETED'));
    });

    test('permissions: short, full and capped names; the uncapped or higher '
        'cap wins', () async {
      final dir = await synced(
        'permissions:\n'
        '  android: [CAMERA, android.permission.NFC, '
        '{name: WRITE_EXTERNAL_STORAGE, max_sdk: 28}, '
        '{name: WRITE_EXTERNAL_STORAGE, max_sdk: 29}, '
        '{name: SCHEDULE_EXACT_ALARM}]\n'
        '  ios: [NSCameraUsageDescription]\n'
        'android: {exact_alarm: use}\n'
        'ios: {background_modes: [fetch]}',
      );
      final m = read(dir, manifest);
      expect(m, contains('"android.permission.CAMERA"/>'));
      expect(m, contains('"android.permission.NFC"/>'));
      expect(m, contains('WRITE_EXTERNAL_STORAGE" android:maxSdkVersion="29"'));
      expect(m, contains('"android.permission.SCHEDULE_EXACT_ALARM"/>'));
      final plist = read(dir, 'ios/Runner/Info.plist');
      expect(
        plist,
        contains(
          '\t<key>NSCameraUsageDescription</key>\n'
          '\t<string>Scans codes with the camera &amp; nothing else.</string>',
        ),
      );
      expect(plist, contains('<string>fetch</string>'));
    });

    test('a capped permission does not replace an uncapped one', () async {
      final dir = await synced(
        'permissions: {android: [CAMERA, {name: CAMERA, max_sdk: 28}]}',
      );
      expect(read(dir, manifest), contains('"android.permission.CAMERA"/>'));
    });

    test('compile switches go to the managed Podfile', () async {
      final dir = await synced(
        '',
        edit: (d) {
          addLockEntry(d, 'audio_session', '0.2.4');
          File('$d/ios/Podfile').writeAsStringSync('# old\n');
        },
      );
      final pod = read(dir, 'ios/Podfile');
      expect(
        pod,
        contains(
          "SERENITY_SWITCHES = { 'audio_session' => "
          "['AUDIO_SESSION_MICROPHONE=0'] }",
        ),
      );
      expect(pod, contains("platform :ios, '15.0'"));
      final mic = await synced(
        'permissions: {ios: [NSMicrophoneUsageDescription]}',
        edit: (d) {
          addLockEntry(d, 'audio_session', '0.2.4');
          File('$d/ios/Podfile').writeAsStringSync('# old\n');
          File('$d/l10n/app_en.arb').writeAsStringSync(
            '{"infoPlistNSMicrophoneUsageDescription": "Measures sound."}',
          );
        },
      );
      expect(read(mic, 'ios/Podfile'), contains('SERENITY_SWITCHES = {}'));
    });

    test('a MainActivity without a known base import gets one', () async {
      final dir = await synced(
        '',
        edit: (d) => File('$d/$activity').writeAsStringSync(
          'package org.serenityapps.syncapp\n\nclass MainActivity : Foo()\n',
        ),
      );
      expect(
        read(dir, activity),
        'package org.serenityapps.syncapp\n\n'
        'import io.flutter.embedding.android.FlutterActivity\n\n'
        'class MainActivity : FlutterActivity()\n',
      );
    });

    test('an existing SDK block is replaced in place', () async {
      final dir = await synced('');
      replaceIn(
        '$dir/android/app/build.gradle.kts',
        'compileSdk = 36',
        'compileSdk = 1',
      );
      expect(
        (await sync(dir)).out,
        contains('wrote android/app/build.gradle.kts'),
      );
      expect(
        read(dir, 'android/app/build.gradle.kts'),
        contains('compileSdk = 36'),
      );
    });
  });

  group('per-app language (D34)', () {
    const config = 'android/app/src/main/res/xml/locales_config.xml';
    const values = 'android/app/src/main/res/values';
    const plist = 'ios/Runner/Info.plist';

    test('locales_config.xml, localeConfig and the app name on both '
        'platforms; idempotent; check passes', () async {
      final kit = syncKit();
      final dir = syncApp(kit);
      final first = await sync(dir);
      expect(first.code, 0, reason: first.err);
      expect(
        read(dir, config),
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<!-- GENERATED by serenity_tool sync from serenity.yaml locales and '
        'l10n/app_*.arb appTitle; do not edit. -->\n'
        '<locale-config xmlns:android="http://schemas.android.com/apk/res/'
        'android">\n'
        '    <locale android:name="en"/>\n'
        '    <locale android:name="pt"/>\n'
        '    <locale android:name="es"/>\n'
        '</locale-config>\n',
      );
      final m = read(dir, manifest);
      expect(
        m,
        contains(
          '    <application\n'
          '        android:localeConfig="@xml/locales_config"\n'
          '        android:label="@string/app_name"\n'
          '        android:name="\${applicationName}"\n',
        ),
      );
      expect(m, isNot(contains('android:label="units"')));
      expect(
        read(dir, '$values/strings.xml'),
        contains('<string name="app_name">Units</string>'),
      );
      expect(
        read(dir, '$values-pt/strings.xml'),
        contains('<string name="app_name">Unidades</string>'),
      );
      expect(File('$dir/$values-en/strings.xml').existsSync(), isFalse);
      expect(
        read(dir, 'ios/Runner/es.lproj/InfoPlist.strings'),
        endsWith('*/\n"CFBundleDisplayName" = "Unidades";\n'),
      );
      expect(
        read(dir, 'ios/Runner/en.lproj/InfoPlist.strings'),
        contains('"CFBundleDisplayName" = "Units";'),
      );
      expect(
        read(dir, plist),
        contains(
          '\t<key>CFBundleLocalizations</key>\n\t<array>\n'
          '\t\t<string>en</string>\n\t\t<string>pt</string>\n'
          '\t\t<string>es</string>\n\t</array>\n',
        ),
      );

      final second = await sync(dir);
      expect(second.code, 0, reason: second.err);
      expect(second.out, isNot(contains('wrote')));
      final check = await tool(['check', '--project', dir, '--kit', kit]);
      expect(check.out, isNot(contains('managed-file')), reason: check.out);
    });

    test('string escaping for Android resources and .strings files', () {
      expect(androidString('@home'), r'\@home');
      expect(androidString('?mark'), r'\?mark');
      expect(androidString('a@b\nc'), r'a@b\nc');
      expect(appleString('a\nb'), r'a\nb');
      expect(androidQualifier('pt-BR'), 'pt-rBR');
      expect(androidQualifier('es'), 'es');
    });

    test('a region, a dropped locale, a changed name and escaping', () async {
      final dir = await synced(
        'locales: [en, pt-BR, es]',
        edit: (d) {
          File('$d/l10n/app_pt.arb').renameSync('$d/l10n/app_pt_BR.arb');
        },
      );
      expect(read(dir, config), contains('<locale android:name="pt-BR"/>'));
      expect(File('$dir/$values-pt-rBR/strings.xml').existsSync(), isTrue);
      expect(
        File('$dir/ios/Runner/pt-BR.lproj/InfoPlist.strings').existsSync(),
        isTrue,
      );

      yaml(dir, 'locales: [en, pt-BR]');
      File('$dir/l10n/app_en.arb').writeAsStringSync(
        jsonEncode({'appTitle': 'Tom\'s "Units" & <more>\\'}),
      );
      final r = await sync(dir);
      expect(r.code, 0, reason: r.err);
      expect(File('$dir/$values-es/strings.xml').existsSync(), isFalse);
      expect(
        File('$dir/ios/Runner/es.lproj/InfoPlist.strings').existsSync(),
        isFalse,
      );
      expect(
        read(dir, '$values/strings.xml'),
        contains(
          r'''<string name="app_name">Tom\'s \"Units\" &amp; &lt;more&gt;\\'''
          '</string>',
        ),
      );
      expect(
        read(dir, 'ios/Runner/en.lproj/InfoPlist.strings'),
        contains(r'''"CFBundleDisplayName" = "Tom's \"Units\" & <more>\\";'''),
      );
      expect(read(dir, config), isNot(contains('"es"')));
    });

    test(
      'no locales: no files, generated ones go, the manifest stays',
      () async {
        final kit = syncKit();
        final dir = syncApp(kit);
        expect((await sync(dir)).code, 0);
        yaml(dir, '');
        replaceIn(
          '$dir/$manifest',
          'android:label="@string/app_name"',
          'android:label="units"',
        );
        final r = await sync(dir);
        expect(r.code, 0, reason: r.err);
        expect(File('$dir/$config').existsSync(), isFalse);
        expect(File('$dir/$values/strings.xml').existsSync(), isFalse);
        expect(
          File('$dir/ios/Runner/pt.lproj/InfoPlist.strings').existsSync(),
          isFalse,
        );
        expect(read(dir, manifest), contains('android:label="units"'));
        expect(read(dir, plist), isNot(contains('CFBundleLocalizations')));
      },
    );

    test('attributes on a one-line tag, and values already there', () async {
      final dir = await synced(
        'locales: [en]',
        edit: (d) {
          replaceIn(
            '$d/$manifest',
            RegExp(r'<application\s+android:label="units"\s+'),
            '<application android:localeConfig="@xml/old" android:label="x" ',
          );
        },
      );
      expect(
        read(dir, manifest),
        contains(
          '<application android:localeConfig="@xml/locales_config" '
          'android:label="@string/app_name" android:name=',
        ),
      );

      final bare = await synced(
        'locales: [en]',
        edit: (d) {
          replaceIn(
            '$d/$manifest',
            RegExp(r'<application[^>]*>'),
            '<application>',
          );
        },
      );
      expect(
        read(bare, manifest),
        contains(
          '<application android:localeConfig="@xml/locales_config" '
          'android:label="@string/app_name">',
        ),
      );
    });
  });

  group('sync errors', () {
    Future<Run> failing(String text, {void Function(String dir)? edit}) async {
      final kit = syncKit();
      final dir = syncApp(
        kit,
        edit: (d) {
          yaml(d, text);
          edit?.call(d);
        },
      );
      final r = await sync(dir);
      expect(r.code, 1, reason: r.out);
      return r;
    }

    test('keys sync v1 does not handle yet fail', () async {
      final r = await failing(
        'android: {tiles: [x], remove: {components: [x]}}\n'
        'files: {incoming: [x], open_with: [x]}\nbackup: {exclude: [x]}\n'
        'app_lock: true\nios: {app_group: g, time_sensitive: true}\n'
        'tests: {android_unit: true}',
      );
      expect(
        r.err,
        allOf(
          contains('android.tiles (PLT-20), android.remove (PLT-14d)'),
          contains('app_lock (PLT-14d), ios.app_group, ios.time_sensitive'),
          contains('tests.android_unit (PLT-14d) yet'),
        ),
      );
      expect(
        (await failing('android: {remove: {permissions: [x]}}')).err,
        contains('android.remove'),
      );
    });

    test('bad values fail', () async {
      expect(
        (await failing('android: {foreground_services: [camera]}')).err,
        contains('"camera" is not one of mediaPlayback, microphone, health'),
      );
      expect(
        (await failing('android: {exact_alarm: always}')).err,
        contains('exact_alarm must be none, schedule or use, not "always"'),
      );
      expect(
        (await failing('android: {components: [x]}')).err,
        contains('android.components[0]: a component must be a map'),
      );
      expect(
        (await failing('android: {components: [{kind: activity, class: .A}]}'))
            .err,
        contains('kind must be service or receiver, not "activity"'),
      );
      expect(
        (await failing(
          'android: {components: [{kind: service, class: .A, exported: true}]}',
        )).err,
        contains('exported: false is the only value accepted (SEC-08)'),
      );
      expect(
        (await failing('permissions: {android: [{name: X, max_sdk: lots}]}'))
            .err,
        contains('max_sdk "lots" is not a number'),
      );
    });

    test('iOS usage strings come from l10n/app_en.arb', () async {
      expect(
        (await failing('permissions: {ios: [NSFooUsageDescription]}')).err,
        contains('no "infoPlistNSFooUsageDescription" string'),
      );
      expect(
        (await failing(
          'permissions: {ios: [NSCameraUsageDescription]}',
          edit: (d) => File('$d/l10n/app_en.arb').deleteSync(),
        )).err,
        contains('missing l10n/app_en.arb'),
      );
    });

    test('locales: bad codes, duplicates, missing or bad ARB, hand-written '
        'files, no <application>', () async {
      expect(
        (await failing('locales: [en, pt_BR]')).err,
        contains('locales "pt_BR" is not a language code like en or pt-BR'),
      );
      expect(
        (await failing('locales: [en, en]')).err,
        contains('locales lists a locale twice'),
      );
      expect(
        (await failing('locales: [en, fr]')).err,
        contains('missing l10n/app_fr.arb (serenity.yaml locales lists fr'),
      );
      expect(
        (await failing(
          'locales: [en]',
          edit: (d) => File('$d/l10n/app_en.arb').writeAsStringSync('{"a":1}'),
        )).err,
        contains('l10n/app_en.arb has no "appTitle" string'),
      );
      expect(
        (await failing(
          'locales: [en]',
          edit: (d) => File('$d/l10n/app_en.arb').writeAsStringSync('[1]'),
        )).err,
        contains('l10n/app_en.arb has no "appTitle" string'),
      );
      expect(
        (await failing(
          'locales: [en]',
          edit: (d) => File('$d/l10n/app_en.arb').writeAsStringSync('{'),
        )).err,
        contains('l10n/app_en.arb: not JSON'),
      );
      expect(
        (await failing(
          'locales: [en]',
          edit: (d) => File('$d/android/app/src/main/res/values/strings.xml')
            ..parent.createSync(recursive: true)
            ..writeAsStringSync('<resources/>\n'),
        )).err,
        contains(
          'android/app/src/main/res/values/strings.xml was not written by '
          'sync',
        ),
      );
      // Managed blocks already there, the <application> tag gone.
      final dir = await synced('locales: [en]');
      replaceIn('$dir/$manifest', RegExp(r'<application[^>]*>'), '<app>');
      final r = await sync(dir);
      expect(r.code, 1);
      expect(r.err, contains('$manifest: no <application> tag'));
    });

    test('managed values set outside their blocks fail', () async {
      expect(
        (await failing(
          '',
          edit: (d) => replaceIn(
            '$d/$manifest',
            '<application',
            '<uses-permission android:name="android.permission.CAMERA"/>\n'
                '    <application',
          ),
        )).err,
        contains('a permission outside the managed block'),
      );
      expect(
        (await failing(
          'audio: {background: true}',
          edit: (d) => replaceIn(
            '$d/ios/Runner/Info.plist',
            '<key>LSRequiresIPhoneOS</key>',
            '<key>UIBackgroundModes</key><array/>\n\t<key>LSRequiresIPhoneOS</key>',
          ),
        )).err,
        contains('UIBackgroundModes is set outside the managed block'),
      );
    });

    test('MainActivity must be found once, with a class line', () async {
      expect(
        (await failing('', edit: (d) => File('$d/$activity').deleteSync())).err,
        contains(
          'expected one MainActivity.kt under android/app/src/main/'
          'kotlin, found 0',
        ),
      );
      expect(
        (await failing(
          '',
          edit: (d) =>
              Directory('$d/android/app/src/main/kotlin')
                  .deleteSync(recursive: true),
        )).err,
        contains('found 0'),
      );
      expect(
        (await failing(
          '',
          edit: (d) => File('$d/$activity').writeAsStringSync(
            'package x\nimport io.flutter.embedding.android.FlutterActivity\n'
            'class Other : FlutterActivity()\n',
          ),
        )).err,
        contains('no "class MainActivity : <Base>()" line'),
      );
    });

    test('blocks need their end marker and a place to go', () async {
      expect(
        (await failing(
          '',
          edit: (d) => replaceIn(
            '$d/android/app/build.gradle.kts',
            'android {',
            'android {\n    // BEGIN serenity managed: sdk (x)',
          ),
        )).err,
        contains('managed block "sdk" has no end marker'),
      );
      expect(
        (await failing(
          '',
          edit: (d) => replaceIn('$d/$manifest', '</application>', '</app>'),
        )).err,
        contains('no place for managed block "components"'),
      );
    });

    test('compile switches without a Podfile fail', () async {
      expect(
        (await failing(
          '',
          edit: (d) => addLockEntry(d, 'audio_session', '0.2.4'),
        )).err,
        contains('need ios/Podfile'),
      );
    });

    test('the kit templates must exist and be well-formed', () async {
      final kit = syncKit();
      final dir = syncApp(kit);
      File('$kit/templates/app/gradle_sdk.kts').deleteSync();
      expect((await sync(dir)).err, contains('missing template'));
      File('$kit/templates/app/gradle_sdk.kts').writeAsStringSync('%%nope%%\n');
      expect((await sync(dir)).err, contains('unknown value "nope"'));
      File('$kit/templates/app/sync.yaml')
          .writeAsStringSync('components: {x: 1}');
      expect((await sync(dir)).err, contains('components.x is not a list'));
      File('$kit/templates/app/sync.yaml')
          .writeAsStringSync('privacy: {core: [1]}');
      expect((await sync(dir)).err, contains('every row must be a map'));
      File('$kit/templates/app/sync.yaml')
          .writeAsStringSync('ios_switches: [1]');
      expect((await sync(dir)).err, contains('every entry must be a map'));
    });

    test('sync runs in an app, with one kit option', () async {
      final kit = syncKit();
      final dir = syncApp(kit);
      expect(
        (await tool(['sync', '--project', realKit])).err,
        contains('sync runs in an app'),
      );
      expect(
        (await sync(dir, ['--kit', ref1, '--kit-dir', kit])).err,
        contains('not both'),
      );
      expect(
        (await sync(dir, ['--kit', 'abc'])).err,
        contains('--kit needs a full 40-character'),
      );
      expect((await sync(dir, ['extra'])).err, contains('unexpected "extra"'));
      expect(
        (await tool(['kit-ancestry', 'extra'])).err,
        contains('unexpected "extra"'),
      );
    });
  });

  group('managed dev dependencies (ENGINEERING §2)', () {
    void dropVga(String d) =>
        replaceIn('$d/pubspec.yaml', '  very_good_analysis: ^10.0.0\n', '');

    test('the managed analysis_options.yaml includes very_good_analysis and '
        'makes discarded_futures an error', () async {
      final dir = await synced('');
      expect(
        read(dir, 'analysis_options.yaml'),
        allOf(
          contains('include: package:very_good_analysis/analysis_options.yaml'),
          contains('    discarded_futures: error'),
          contains('    unawaited_futures: error'),
        ),
      );
    });

    test('check fails while very_good_analysis is missing; sync adds it at '
        'the kit lock version and check passes', () async {
      final kit = syncKit();
      final dir = syncApp(kit, edit: dropVga);
      await sync(dir);
      dropVga(dir);
      final before = await tool(['check', '--project', dir]);
      expect(
        before.out,
        contains(
          'FAIL managed-dev-dependency: dev_dependencies: very_good_analysis '
          'is missing; the managed files need it (run `serenity_tool sync`, '
          'which adds very_good_analysis: ^10.0.0)',
        ),
      );
      final r = await sync(dir);
      expect(r.out, contains('wrote pubspec.yaml'));
      expect(
        read(dir, 'pubspec.yaml'),
        endsWith(
          '  integration_test:\n    sdk: flutter\n'
          '  very_good_analysis: ^10.0.0\n',
        ),
      );
      expect(
        (await tool(['check', '--project', dir])).out,
        contains('serenity_tool check: passed'),
      );
      expect((await sync(dir)).out, contains('up to date'));
    });

    test('a pubspec without dev_dependencies gets the section', () async {
      final dir = await synced(
        '',
        edit: (d) => File('$d/pubspec.yaml').writeAsStringSync(
          read(d, 'pubspec.yaml').split('\ndev_dependencies:').first,
        ),
      );
      expect(
        read(dir, 'pubspec.yaml'),
        endsWith(
          'path: packages/serenity_ui}\n\ndev_dependencies:\n'
          '  very_good_analysis: ^10.0.0\n',
        ),
      );
    });

    test('the line goes in sorted order, before blank lines ending the '
        'block; a package under dependencies counts', () async {
      final dir = await synced(
        '',
        edit: (d) {
          dropVga(d);
          File('$d/pubspec.yaml')
              .writeAsStringSync('${read(d, 'pubspec.yaml')}\n\nflutter: {}\n');
        },
      );
      expect(
        read(dir, 'pubspec.yaml'),
        contains(
          '    sdk: flutter\n  very_good_analysis: ^10.0.0\n\n\nflutter: {}\n',
        ),
      );
      final sorted = await synced(
        '',
        edit: (d) => replaceIn(
          '$d/pubspec.yaml',
          '  very_good_analysis: ^10.0.0\n',
          '  zz_tool: ^1.0.0\n',
        ),
      );
      expect(
        read(sorted, 'pubspec.yaml'),
        endsWith(
          '    sdk: flutter\n  very_good_analysis: ^10.0.0\n'
          '  zz_tool: ^1.0.0\n',
        ),
      );
      final listed = await synced(
        '',
        edit: (d) {
          dropVga(d);
          replaceIn(
            '$d/pubspec.yaml',
            '  intl: ^0.20.2\n',
            '  intl: ^0.20.2\n  very_good_analysis: ^10.0.0\n',
          );
        },
      );
      expect(
        RegExp('very_good_analysis').allMatches(read(listed, 'pubspec.yaml')),
        hasLength(1),
      );
    });

    test('a flow-style dev_dependencies or a package the kit lock lacks '
        'fails', () async {
      final kit = syncKit();
      final flow = syncApp(
        kit,
        edit: (d) {
          dropVga(d);
          File('$d/pubspec.yaml').writeAsStringSync(
            '${read(d, 'pubspec.yaml').split('\ndev_dependencies:').first}\n'
            'dev_dependencies: {}\n',
          );
        },
      );
      expect(
        (await sync(flow)).err,
        contains(
          'write dev_dependencies as a block (one package per line) so sync '
          'can add very_good_analysis',
        ),
      );
      final dir = syncApp(kit, edit: dropVga);
      replaceIn(
        '$kit/templates/app/sync.yaml',
        'dev_dependencies: [very_good_analysis]',
        'dev_dependencies: [very_good_analysis, nope]',
      );
      expect(
        (await sync(dir)).err,
        contains(
          'sync.yaml dev_dependencies names nope, which is not in the kit '
          'lock: add it to serenity_versions first',
        ),
      );
    });
  });

  group('templates', () {
    test('sections, values and their errors', () {
      expect(
        render(
          'a\n%%#on%%\nb %%x%%\n%%/on%%\n%%#off%%\nc\n%%/off%%\nd',
          {'x': '1'},
          't',
          flags: {'on': true, 'off': false},
        ),
        'a\nb 1\nd',
      );
      expect(
        () => render('%%#zz%%\n%%/zz%%', {}, 't'),
        throwsA(
          isA<ToolException>().having(
            (e) => e.message,
            'm',
            contains('unknown flag "zz"'),
          ),
        ),
      );
      expect(
        () => render('%%/a%%', {}, 't'),
        throwsA(
          isA<ToolException>().having(
            (e) => e.message,
            'm',
            contains('t:1: unexpected %%/a%%'),
          ),
        ),
      );
      expect(
        () => render('%%#a%%\nx', {}, 't', flags: {'a': true}),
        throwsA(
          isA<ToolException>().having(
            (e) => e.message,
            'm',
            contains('%%#a%% is never closed'),
          ),
        ),
      );
    });
  });

  group('pubspec and lock', () {
    test('rewritePubspec sets the environment and moves refs', () {
      expect(
        rewritePubspec(
          'name: a\nenvironment:\n    sdk: ^3.0.0\n\ndependencies:\n  x: {ref: $ref1}\n',
          sdk: '^3.14.0',
          flutter: '3.50.4',
          fromRef: ref1,
          toRef: 'b' * 40,
        ),
        'name: a\nenvironment:\n    flutter: 3.50.4\n    sdk: ^3.14.0\n\n'
        'dependencies:\n  x: {ref: ${'b' * 40}}\n',
      );
      expect(
        rewritePubspec('name: a', sdk: 's', flutter: 'f'),
        'name: a\nenvironment:\n  sdk: s\n  flutter: f\n',
      );
      expect(
        rewritePubspec('name: a\n', sdk: 's', flutter: 'f'),
        'name: a\nenvironment:\n  sdk: s\n  flutter: f\n',
      );
    });

    test('kitRef: one SHA, none, or differing refs', () {
      Map<String, Object?> dep(String ref) => {
        'git': {'url': 'u', 'ref': ref},
      };
      expect(kitRef({}), isNull);
      expect(
        kitRef({
          'dependencies': {'serenity_a': dep(ref1), 'intl': '^1.0.0'},
          'dev_dependencies': {'serenity_b': dep(ref1)},
        }),
        ref1,
      );
      expect(
        () => kitRef({
          'dependencies': {'serenity_a': dep(ref1), 'serenity_b': 'x'},
        }),
        throwsA(isA<ToolException>()),
      );
    });

    test('seedLock seeds from the kit lock, or leaves an agreeing lock', () {
      final kit = syncKit();
      final dir = syncApp(kit);
      final lock = '$dir/pubspec.lock';
      expect(
        seedLock(
          appLockPath: lock,
          kitLockPath: '$kit/pubspec.lock',
          sha: ref1,
        ),
        isNull,
      );
      addLockEntry(dir, 'zzz_extra', '1.0.0');
      replaceIn(lock, 'version: "1.19.1"', 'version: "1.18.0"');
      final seeded = seedLock(
        appLockPath: lock,
        kitLockPath: '$kit/pubspec.lock',
        sha: 'c' * 40,
      )!;
      expect(seeded, contains('  camera:\n    dependency: "transitive"'));
      expect(seeded, contains('  intl:\n    dependency: "direct main"'));
      expect(seeded, contains('version: "1.19.1"'));
      expect(seeded, isNot(contains('zzz_extra')));
      expect(seeded, contains('      resolved-ref: "${'c' * 40}"'));
      expect(
        seeded,
        contains(
          '  flutter_driver:\n    dependency: "transitive"\n'
          '    description: "flutter"',
        ),
      );
      expect(seeded, contains('sdks:\n  dart: ">=3.14.0 <4.0.0"'));
    });
  });

  group('kit ancestry (PLT-15b)', () {
    late String repo;
    late String c1;
    late String c2;
    late String c3;

    Future<String> git(List<String> args) async {
      final r = await Process.run('git', [
        '-c',
        'user.name=t',
        '-c',
        'user.email=t@t',
        '-c',
        'init.defaultBranch=main',
        '-C',
        repo,
        ...args,
      ]);
      expect(r.exitCode, 0, reason: '${r.stderr}');
      return (r.stdout as String).trim();
    }

    setUp(() async {
      repo = syncKit();
      await git(['init', '-q']);
      await git(['add', '-A']);
      await git(['commit', '-qm', 'c1']);
      c1 = await git(['rev-parse', 'HEAD']);
      File('$repo/NOTE').writeAsStringSync('2');
      await git(['add', '-A']);
      await git(['commit', '-qm', 'c2']);
      c2 = await git(['rev-parse', 'HEAD']);
      await git(['checkout', '-qb', 'pr']);
      File('$repo/NOTE').writeAsStringSync('3');
      await git(['commit', '-qam', 'c3']);
      c3 = await git(['rev-parse', 'HEAD']);
      await git(['checkout', '-q', 'main']);
    });

    String appAt(String ref) => syncApp(
      repo,
      edit: (d) {
        for (final f in ['pubspec.yaml', 'pubspec.lock']) {
          File('$d/$f').writeAsStringSync(read(d, f).replaceAll(ref1, ref));
        }
      },
    );

    test('sync --kit moves the refs and seeds the lock', () async {
      final dir = appAt(c1);
      final r = await sync(dir, ['--kit', c2, '--kit-repo', repo]);
      expect(r.code, 0, reason: r.err);
      expect(r.out, contains('wrote pubspec.yaml'));
      expect(r.out, contains('wrote pubspec.lock'));
      expect(r.out, contains('Next: run `flutter pub get`'));
      expect(read(dir, 'pubspec.yaml'), contains('ref: $c2'));
      expect(read(dir, 'pubspec.yaml'), isNot(contains(c1)));
      expect(read(dir, 'pubspec.lock'), contains('resolved-ref: "$c2"'));
    });

    test('sync --kit refuses a SHA off main, an unknown one, and a '
        'downgrade', () async {
      final dir = appAt(c2);
      expect(
        (await sync(dir, ['--kit', c3, '--kit-repo', repo])).err,
        contains('kit $c3 is not on main\n'),
      );
      expect(
        (await sync(dir, ['--kit', 'd' * 40, '--kit-repo', repo])).err,
        contains('is not on main (unknown commit: merge-base exit 128)'),
      );
      expect(
        (await sync(dir, ['--kit', c1, '--kit-repo', repo])).err,
        contains("kit $c1 is older than this app's ref $c2"),
      );
      expect((await sync(dir, ['--kit', c2, '--kit-repo', repo])).code, 0);
    });

    test(
      'sync --kit needs a serenity_* dependency and a reachable repo',
      () async {
        final dir = appAt(c1);
        expect(
          (await sync(dir, [
            '--kit',
            c2,
            '--kit-repo',
            '${tempDir()}/nope',
          ])).err,
          contains('git clone'),
        );
        File('$dir/pubspec.yaml').writeAsStringSync(
          'name: sync_app\nenvironment:\n  sdk: ^3.14.0\n  flutter: 3.50.4\n',
        );
        expect(
          (await sync(dir, ['--kit', c2, '--kit-repo', repo])).err,
          contains('has no serenity_* dependency'),
        );
      },
    );

    test('kit-ancestry passes on main and fails off main', () async {
      expect(
        (await tool([
          'kit-ancestry',
          '--project',
          appAt(c2),
          '--kit-repo',
          repo,
        ])).out,
        contains('kit $c2 is on main'),
      );
      final r = await tool([
        'kit-ancestry',
        '--project',
        appAt(c3),
        '--kit-repo',
        repo,
      ]);
      expect(r.code, 1);
      expect(r.err, contains('is not on main'));
    });

    test('checkout failures are reported', () async {
      expect(
        () => const KitGit().checkout('${tempDir()}/none', c1),
        throwsA(isA<ToolException>()),
      );
    });
  });

  group('ancestry refs (step 1)', () {
    Map<String, Object?> pubspec(Object? git) => {
      'dependencies': {
        'serenity_core': {'git': git},
        'intl': '^0.20.2',
      },
    };
    final lockDir = '$fixtures/apps/template_app';

    test('one full SHA on the kit repo', () async {
      final lock = readLock('$lockDir/pubspec.lock');
      expect(
        ancestryRef(
          pubspec({'url': 'https://github.com/serenityapps/kit', 'ref': ref1}),
          lock,
        ),
        ref1,
      );
      expect(
        () => ancestryRef({}, lock),
        throwsA(
          isA<ToolException>().having(
            (e) => e.message,
            'm',
            contains('no serenity_* git ref'),
          ),
        ),
      );
      expect(
        () => ancestryRef(
          pubspec({
            'url': 'https://github.com/serenityapps/kit',
            'ref': 'b' * 40,
          }),
          lock,
        ),
        throwsA(
          isA<ToolException>().having(
            (e) => e.message,
            'm',
            contains('not one full SHA'),
          ),
        ),
      );
      expect(
        () => ancestryRef(pubspec('https://example.com/kit'), lock),
        throwsA(isA<ToolException>()),
      );
      expect(
        () => ancestryRef(
          pubspec({'url': 'https://example.com/kit', 'ref': ref1}),
          lock,
        ),
        throwsA(
          isA<ToolException>().having(
            (e) => e.message,
            'm',
            contains('url is not'),
          ),
        ),
      );
    });
  });

  group('check: derived duplicates (ARC-12)', () {
    test('a listed permission another key derives fails; so does audio in '
        'background_modes with audio.background', () async {
      final kit = syncKit();
      final dir = syncApp(
        kit,
        edit: (d) => yaml(
          d,
          'capabilities: [notify]\naudio: {background: true}\n'
          'permissions: {android: [POST_NOTIFICATIONS]}\n'
          'ios: {background_modes: [audio]}',
        ),
      );
      final r = await tool(['check', '--project', dir]);
      expect(
        r.out,
        allOf(
          contains(
            'FAIL derived-permission: serenity.yaml permissions.android '
            'lists POST_NOTIFICATIONS',
          ),
          contains('ios.background_modes lists audio'),
        ),
      );
    });

    test('a billing app listing a billing permission itself fails', () async {
      final kit = syncKit();
      final dir = syncApp(
        kit,
        edit: (d) {
          yaml(
            d,
            'permissions: {android: [INTERNET, com.android.vending.BILLING]}',
          );
          addBilling(d);
        },
      );
      final r = await tool(['check', '--project', dir]);
      expect(
        r.out,
        allOf(
          contains('permissions.android lists INTERNET, which another key'),
          contains('lists com.android.vending.BILLING, which another key'),
        ),
      );
    });

    test('an unreadable serenity.yaml is a finding', () async {
      final kit = syncKit();
      final dir = syncApp(kit, edit: (d) => yaml(d, 'app_lock: true'));
      expect(
        (await tool(['check', '--project', dir])).out,
        contains('FAIL serenity-yaml: '),
      );
    });
  });
}

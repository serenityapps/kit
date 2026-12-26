import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_test/serenity_test.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

const _countKey = PrefKey<int>(
  'launchCount',
  version: 1,
  fallback: 0,
  codec: PrefCodec.integer,
);

const _draftKey = PrefKey<String>(
  'draft',
  version: 1,
  fallback: '',
  codec: PrefCodec.string,
  store: PrefStore.session,
);

/// A tiny app: shows how often it was launched and its session draft, and
/// counts this launch.
Future<Widget> _compose(TestLaunch launch, List<String> log) async {
  final prefs = Prefs(appKey: 'demo', stores: launch.stores);
  final count = prefs.read(_countKey) + 1;
  await prefs.write(_countKey, count);
  launch
    ..onDispose(() => log.add('first ${launch.number}'))
    ..onDispose(() async => log.add('second ${launch.number}'));
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Text('launch $count draft ${prefs.read(_draftKey)}'),
  );
}

void main() {
  testWidgets('a value written before relaunch reads back after it', (
    tester,
  ) async {
    final log = <String>[];
    final first = await launchApp(tester, (l) => _compose(l, log));
    expect(first.number, 1);
    expect(find.text('launch 1 draft '), findsOneWidget);
    await Prefs(appKey: 'demo', stores: first.stores).write(_draftKey, 'abc');

    final second = await relaunch(tester);
    expect(second.number, 2);
    expect(second.directory.path, first.directory.path);
    expect(second.clock, same(first.clock));
    expect(find.text('launch 2 draft abc'), findsOneWidget);
    expect(log, ['second 1', 'first 1']);
    expect(tester.binding.lifecycleState, AppLifecycleState.resumed);

    // Session state older than an hour is gone after a relaunch.
    await relaunch(tester, advance: const Duration(hours: 2));
    expect(find.text('launch 3 draft '), findsOneWidget);
  });

  testWidgets('relaunch needs launchApp', (tester) async {
    await expectLater(relaunch(tester), throwsStateError);
  });

  testWidgets('a damaged preferences file stops the relaunch', (tester) async {
    final launch = await launchApp(
      tester,
      (_) => const SizedBox(),
      clock: FakeClock(start: DateTime.utc(2030)),
    );
    expect(launch.clock.now(), DateTime.utc(2030));
    File('${launch.directory.path}/shared_preferences.json')
        .writeAsStringSync('{not json');
    Object? error;
    try {
      await relaunch(tester);
    } on StateError catch (e) {
      error = e;
    }
    expect('$error', contains('stores did not open'));
  });

  group('FilePreferencesPlatform', () {
    late Directory dir;
    late FilePreferencesPlatform p;
    const o = SharedPreferencesOptions();
    const all = GetPreferencesParameters(filter: PreferencesFilters());

    setUp(() {
      dir = Directory.systemTemp.createTempSync('prefs_test_');
      p = FilePreferencesPlatform(File('${dir.path}/p.json'));
    });
    tearDown(() => dir.deleteSync(recursive: true));

    test('stores every type and reads it back from the file', () async {
      expect(await p.getString('s', o), isNull);
      await p.setString('s', 'x', o);
      await p.setBool('b', true, o);
      await p.setDouble('d', 2.5, o);
      await p.setInt('i', 3, o);
      await p.setStringList('l', ['a', 'b'], o);
      final again = FilePreferencesPlatform(p.file);
      expect(await again.getString('s', o), 'x');
      expect(await again.getBool('b', o), isTrue);
      expect(await again.getDouble('d', o), 2.5);
      expect(await again.getInt('i', o), 3);
      expect(await again.getStringList('l', o), ['a', 'b']);
      expect(await again.getKeys(all, o), {'s', 'b', 'd', 'i', 'l'});
    });

    test('filters and clears by allow list', () async {
      await p.setInt('a', 1, o);
      await p.setInt('b', 2, o);
      const onlyA = PreferencesFilters(allowList: {'a'});
      expect(
        await p.getPreferences(
          const GetPreferencesParameters(filter: onlyA),
          o,
        ),
        {'a': 1},
      );
      await p.clear(const ClearPreferencesParameters(filter: onlyA), o);
      expect(await p.getPreferences(all, o), {'b': 2});
      await p.clear(
        const ClearPreferencesParameters(filter: PreferencesFilters()),
        o,
      );
      expect(await p.getKeys(all, o), isEmpty);
    });

    test('is a SharedPreferencesAsyncPlatform', () {
      expect(p, isA<SharedPreferencesAsyncPlatform>());
    });
  });
}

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

  testWidgets('every launch sees only lifecycle transitions '
      'AppLifecycleListener accepts', (tester) async {
    final log = <String>[];
    Widget app(TestLaunch launch) => _Lifecycle(launch.number, log);
    await launchApp(tester, app);
    await relaunch(tester);
    await relaunch(tester);
    expect(tester.takeException(), isNull);
    // Each launch is a new State, unmounted before the next one is built.
    expect(log, [
      '1 init',
      '1 inactive',
      '1 hide',
      '1 pause',
      '1 detach',
      '1 dispose',
      '2 init',
      '2 resume',
      '2 inactive',
      '2 hide',
      '2 pause',
      '2 detach',
      '2 dispose',
      '3 init',
      '3 resume',
    ]);
    expect(tester.binding.lifecycleState, AppLifecycleState.resumed);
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

/// Logs what an [AppLifecycleListener] made at launch [number] hears; its
/// asserts fail the test on a transition it doesn't accept.
class _Lifecycle extends StatefulWidget {
  const _Lifecycle(this.number, this.log);

  final int number;
  final List<String> log;

  @override
  State<_Lifecycle> createState() => _LifecycleState();
}

class _LifecycleState extends State<_Lifecycle> {
  late final AppLifecycleListener _listener;

  void _add(String event) => widget.log.add('${widget.number} $event');

  @override
  void initState() {
    super.initState();
    _add('init');
    _listener = AppLifecycleListener(
      onResume: () => _add('resume'),
      onInactive: () => _add('inactive'),
      onHide: () => _add('hide'),
      onShow: () => _add('show'),
      onPause: () => _add('pause'),
      onRestart: () => _add('restart'),
      onDetach: () => _add('detach'),
    );
  }

  @override
  void dispose() {
    _add('dispose');
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}

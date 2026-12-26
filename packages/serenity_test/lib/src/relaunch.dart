import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';
import 'package:serenity_time/testing.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

/// What one launch hands the app's composition root: the same [clock] and
/// on-disk [directory] on every launch, and [stores] freshly opened from that
/// directory through the real `KeyValueStoreOpener` and
/// `SharedPreferencesWithCache`.
final class TestLaunch {
  TestLaunch._(this.number, this.clock, this.directory, this.stores);

  /// 1 for the first launch, 2 after the first [relaunch], and so on.
  final int number;
  final FakeClock clock;

  /// The test's private directory; deleted when the test ends.
  final Directory directory;
  final KeyValueStores stores;

  final List<FutureOr<void> Function()> _disposers = [];

  /// Registers [dispose] to run when this launch ends (in reverse order of
  /// registration), as if the app's dependencies were torn down.
  void onDispose(FutureOr<void> Function() dispose) => _disposers.add(dispose);
}

/// Builds the app for one launch, as `main.dart` would.
typedef ComposeApp = FutureOr<Widget> Function(TestLaunch launch);

final Expando<_Session> _sessions = Expando('serenity_test launches');

/// Starts the app built by [compose] for the first time: points
/// `SharedPreferencesAsyncPlatform` at a JSON file in a new temporary
/// directory, opens the key-value stores from it and pumps the app. Use
/// [relaunch] afterwards. Everything is restored when the test ends.
Future<TestLaunch> launchApp(
  WidgetTester tester,
  ComposeApp compose, {
  FakeClock? clock,
}) async {
  final directory = Directory.systemTemp.createTempSync('serenity_test_');
  final previous = SharedPreferencesAsyncPlatform.instance;
  SharedPreferencesAsyncPlatform.instance = FilePreferencesPlatform(
    File('${directory.path}/shared_preferences.json'),
  );
  addTearDown(() {
    SharedPreferencesAsyncPlatform.instance = previous;
    directory.deleteSync(recursive: true);
  });
  final session = _Session(compose, clock ?? FakeClock(), directory);
  _sessions[tester] = session;
  return session.start(tester);
}

/// Kills and restarts the app started by [launchApp] (PLATFORM §2.3, SE-08):
/// sends the app to the background (inactive → hidden →
/// [AppLifecycleState.paused]), ends the process
/// ([AppLifecycleState.detached]), unmounts it, runs the launch's disposers,
/// advances the clock by [advance], re-opens the key-value stores from the
/// same directory, pumps the composition root again and resumes it
/// (detached → resumed, as a cold start). Every step is a transition
/// [AppLifecycleListener] accepts, in the old launch and in the new one. Only
/// what reached the preferences file survives.
Future<TestLaunch> relaunch(
  WidgetTester tester, {
  Duration advance = Duration.zero,
}) async {
  final session = _sessions[tester];
  if (session == null) {
    throw StateError('relaunch needs launchApp first in this test');
  }
  for (final state in const [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pump();
  // The old process ends: a new launch starts from detached, from which
  // resumed is a valid transition (paused → resumed is not).
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.detached);
  await tester.pump();
  // Frames are off while paused or detached, so the unmount and the new
  // launch's first build need forced frames; otherwise the new app would only
  // be built after resume, reusing the old launch's State objects.
  tester.binding.scheduleForcedFrame();
  await tester.pumpWidget(const SizedBox.shrink());
  final ended = session.current!;
  for (final dispose in ended._disposers.reversed) {
    await dispose();
  }
  session.clock.elapse(advance);
  final launch = await session.start(tester);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await tester.pump();
  return launch;
}

class _Session {
  _Session(this.compose, this.clock, this.directory);

  final ComposeApp compose;
  final FakeClock clock;
  final Directory directory;
  TestLaunch? current;

  Future<TestLaunch> start(WidgetTester tester) async {
    final opened = await KeyValueStoreOpener(now: clock.now).open();
    final stores = switch (opened) {
      Ok(:final value) => value,
      Error(:final error) => throw StateError('stores did not open: $error'),
    };
    final launch = TestLaunch._(
      (current?.number ?? 0) + 1,
      clock,
      directory,
      stores,
    );
    current = launch;
    final app = await compose(launch);
    tester.binding.scheduleForcedFrame();
    await tester.pumpWidget(app);
    return launch;
  }
}

/// A `SharedPreferencesAsyncPlatform` that keeps its values in a JSON
/// [file], read and written synchronously so it works inside widget tests'
/// fake async zone. Values survive as long as the file does: the "disk" that
/// [relaunch] re-opens.
final class FilePreferencesPlatform extends SharedPreferencesAsyncPlatform {
  FilePreferencesPlatform(this.file);

  final File file;

  Map<String, Object> _read() {
    if (!file.existsSync()) return {};
    final decoded = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    return {
      for (final e in decoded.entries)
        e.key: switch (e.value) {
          final List<Object?> list => list.cast<String>(),
          final value => value!,
        },
    };
  }

  Future<void> _write(void Function(Map<String, Object> values) change) {
    final values = _read();
    change(values);
    file.writeAsStringSync(jsonEncode(values));
    return Future.value();
  }

  Future<void> _set(String key, Object value) =>
      _write((values) => values[key] = value);

  Future<T?> _get<T>(String key) => Future.value(_read()[key] as T?);

  Map<String, Object> _filtered(PreferencesFilters filter) {
    final allow = filter.allowList;
    return {
      for (final e in _read().entries)
        if (allow == null || allow.contains(e.key)) e.key: e.value,
    };
  }

  @override
  Future<void> setString(
    String key,
    String value,
    SharedPreferencesOptions _,
  ) => _set(key, value);

  @override
  Future<void> setBool(String key, bool value, SharedPreferencesOptions _) =>
      _set(key, value);

  @override
  Future<void> setDouble(
    String key,
    double value,
    SharedPreferencesOptions _,
  ) => _set(key, value);

  @override
  Future<void> setInt(String key, int value, SharedPreferencesOptions _) =>
      _set(key, value);

  @override
  Future<void> setStringList(
    String key,
    List<String> value,
    SharedPreferencesOptions _,
  ) => _set(key, value);

  @override
  Future<String?> getString(String key, SharedPreferencesOptions _) =>
      _get(key);

  @override
  Future<bool?> getBool(String key, SharedPreferencesOptions _) => _get(key);

  @override
  Future<double?> getDouble(String key, SharedPreferencesOptions _) =>
      _get(key);

  @override
  Future<int?> getInt(String key, SharedPreferencesOptions _) => _get(key);

  @override
  Future<List<String>?> getStringList(String key, SharedPreferencesOptions _) =>
      _get(key);

  @override
  Future<void> clear(
    ClearPreferencesParameters parameters,
    SharedPreferencesOptions _,
  ) => _write((values) {
    final allow = parameters.filter.allowList;
    values.removeWhere((key, _) => allow == null || allow.contains(key));
  });

  @override
  Future<Map<String, Object>> getPreferences(
    GetPreferencesParameters parameters,
    SharedPreferencesOptions _,
  ) => Future.value(_filtered(parameters.filter));

  @override
  Future<Set<String>> getKeys(
    GetPreferencesParameters parameters,
    SharedPreferencesOptions _,
  ) => Future.value(_filtered(parameters.filter).keys.toSet());
}

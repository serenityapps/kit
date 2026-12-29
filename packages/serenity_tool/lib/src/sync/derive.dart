import 'dart:io';

import '../files.dart';
import '../lockfile.dart';
import 'app_config.dart';

/// The kit's sync tables, `templates/app/sync.yaml` (PLATFORM §6): which
/// whole files sync writes, the kit components a key derives, the privacy
/// manifest table and the iOS compile switches.
class SyncTable {
  SyncTable._({
    required this.dir,
    required this.files,
    required this.components,
    required this.privacy,
    required this.iosSwitches,
    required this.devDependencies,
  });

  /// Reads the table of the kit at [kitDir].
  factory SyncTable.load(String kitDir) {
    final dir = join(kitDir, 'templates/app');
    final path = join(dir, 'sync.yaml');
    final y = readYamlMap(path);
    final components = mapAt(y, 'components', path);
    final privacy = mapAt(y, 'privacy', path);
    return SyncTable._(
      dir: dir,
      files: {
        for (final e in mapAt(y, 'files', path).entries)
          e.key: e.value.toString(),
      },
      components: {
        for (final e in components.entries)
          e.key: [
            for (final (i, c) in _list(
              e.value,
              '$path: components.${e.key}',
            ).indexed)
              AndroidComponent.parse(c, '$path: components.${e.key}[$i]'),
          ],
      },
      privacy: {
        for (final e in privacy.entries)
          e.key: [
            for (final row in _list(e.value, '$path: privacy.${e.key}'))
              _privacyRow(row, '$path: privacy.${e.key}'),
          ],
      },
      iosSwitches: [
        for (final s in listAt(y, 'ios_switches', path))
          _switch(s, '$path: ios_switches'),
      ],
      devDependencies: [
        for (final d in listAt(y, 'dev_dependencies', path)) '$d',
      ],
    );
  }

  /// Whether the kit at [kitDir] has sync templates.
  static bool exists(String kitDir) =>
      File(join(kitDir, 'templates/app/sync.yaml')).existsSync();

  /// `templates/app` of the kit.
  final String dir;

  /// App path → template path under [dir].
  final Map<String, String> files;

  /// Key (`notify.system_changes`, `audio.background`, `homewidget`) → the
  /// kit components it adds.
  final Map<String, List<AndroidComponent>> components;

  /// Capability (`core` always applies) → required-reason API rows.
  final Map<String, List<({String type, List<String> reasons})>> privacy;
  final List<IosSwitch> iosSwitches;

  /// Packages the managed files need in every app's `dev_dependencies`
  /// (`very_good_analysis` for `analysis_options.yaml`); sync adds a missing
  /// one at the kit lock's version, `check` fails while one is missing.
  final List<String> devDependencies;

  /// Reads template [name] under [dir].
  String template(String name) {
    final f = File(join(dir, name));
    if (!f.existsSync()) throw ToolException('missing template ${f.path}');
    return f.readAsStringSync();
  }
}

/// A per-plugin compile switch: when [package] is in the app lock and the app
/// doesn't declare [unlessUsage], [define] goes to the [pod] target.
class IosSwitch {
  const IosSwitch(this.package, this.pod, this.unlessUsage, this.define);

  final String package;
  final String pod;
  final String unlessUsage;
  final String define;
}

List<Object?> _list(Object? v, String where) {
  if (v is List<Object?>) return v;
  throw ToolException('$where is not a list');
}

({String type, List<String> reasons}) _privacyRow(Object? row, String where) {
  if (row is! Map<String, Object?>) {
    throw ToolException('$where: every row must be a map');
  }
  return (
    type: stringAt(row, 'type', where),
    reasons: [for (final r in listAt(row, 'reasons', where)) r.toString()],
  );
}

IosSwitch _switch(Object? s, String where) {
  if (s is! Map<String, Object?>) {
    throw ToolException('$where: every entry must be a map');
  }
  return IosSwitch(
    stringAt(s, 'package', where),
    stringAt(s, 'pod', where),
    stringAt(s, 'unless_usage', where),
    stringAt(s, 'define', where),
  );
}

typedef _Row = ({String type, List<String> reasons});

/// What an app's keys derive (PLATFORM §6, ARC-12, SEC-06, SEC-08, ARC-13).
class Derived {
  Derived._(
    this.permissions,
    this.components,
    this.queries,
    this.desugaring,
    this.backgroundModes,
    this.usageKeys,
    this.mainActivity,
    this.privacy,
    this.switches,
  );

  /// Derives everything for [config]; [lock] is the app lock (for switches).
  factory Derived.of(
    AppConfig config,
    SyncTable table,
    Map<String, LockedPackage> lock,
  ) {
    final permissions = <String, AndroidPermission>{};
    void add(AndroidPermission p) {
      final old = permissions[p.fullName];
      // An uncapped declaration wins over a capped one.
      if (old == null || (old.maxSdk != null && p.maxSdk == null)) {
        permissions[p.fullName] = p;
      } else if (old.maxSdk != null && p.maxSdk! > old.maxSdk!) {
        permissions[p.fullName] = p;
      }
    }

    derivedPermissions(config, billing: sellsThroughStores(lock)).forEach(add);
    config.androidPermissions.forEach(add);
    final components = [
      if (config.audioBackground) ...?table.components['audio.background'],
      if (config.notifySystemChanges)
        ...?table.components['notify.system_changes'],
      if (config.homewidget) ...?table.components['homewidget'],
      ...config.components,
    ];
    final usage = {...config.iosPermissions}.toList()..sort();
    final privacy = <String, Set<String>>{};
    for (final cap in ['core', ...config.capabilities]) {
      for (final row in table.privacy[cap] ?? const <_Row>[]) {
        privacy.putIfAbsent(row.type, () => {}).addAll(row.reasons);
      }
    }
    final switches = <String, List<String>>{};
    for (final s in table.iosSwitches) {
      if (lock.containsKey(s.package) && !usage.contains(s.unlessUsage)) {
        switches.putIfAbsent(s.pod, () => []).add(s.define);
      }
    }
    return Derived._(
      permissions.values.toList()
        ..sort((a, b) => a.fullName.compareTo(b.fullName)),
      components,
      [if (config.audioSpeech) 'android.intent.action.TTS_SERVICE'],
      config.capabilities.contains('notify'),
      {
        if (config.audioBackground) 'audio',
        ...config.iosBackgroundModes,
      }.toList(),
      usage,
      // AudioServiceFragmentActivity (audio_service 0.18.19 has it, verified
      // in PLT-31b) joins when app_lock lands in sync (PLT-14d).
      config.audioBackground
          ? (
              'AudioServiceActivity',
              'com.ryanheise.audioservice.AudioServiceActivity',
            )
          : ('FlutterActivity', 'io.flutter.embedding.android.FlutterActivity'),
      privacy,
      switches,
    );
  }

  /// The effective Android permission set, sorted by full name.
  final List<AndroidPermission> permissions;

  /// Kit components, then app-owned ones; all written `exported="false"`.
  final List<AndroidComponent> components;

  /// `<queries>` intent actions.
  final List<String> queries;

  /// Core library desugaring in the managed SDK block (SE-116).
  final bool desugaring;

  /// `UIBackgroundModes`.
  final List<String> backgroundModes;

  /// iOS usage-string keys, sorted.
  final List<String> usageKeys;

  /// MainActivity base class: (simple name, import).
  final (String, String) mainActivity;

  /// Required-reason API type → reasons.
  final Map<String, Set<String>> privacy;

  /// Pod target → preprocessor definitions.
  final Map<String, List<String>> switches;
}

/// The kit package an app depends on to sell the supporter purchase through
/// the stores (kit ADR 0008). Its entry in the app's `pubspec.lock` is the one
/// opt-in signal: sync derives the billing permissions from it, `store` picks
/// the reworded data line, and `build-android` applies `policy.yaml
/// forbidden_native.allowed_via` only then.
const billingPackage = 'serenity_billing';

/// The Maven module whose subtree `forbidden_native.allowed_via` may except.
const billingParent = 'com.android.billingclient:billing';

/// Whether the app lock [lock] opts in to store billing ([billingPackage]).
bool sellsThroughStores(Map<String, LockedPackage> lock) =>
    lock.containsKey(billingPackage);

/// What Google Play Billing Library 9.1.0 (from `in_app_purchase_android`
/// 0.5.5) adds to the merged manifest; the maintainer kept billing on
/// 2026-12-27 ("Keep billing, reword text", kit ADR 0008).
const billingPermissions = [
  AndroidPermission('com.android.vending.BILLING'),
  AndroidPermission('INTERNET'),
  AndroidPermission('ACCESS_NETWORK_STATE'),
];

/// The Android permissions [config]'s keys derive, before the app's own list
/// (PLATFORM §6 table); [billing] adds [billingPermissions].
List<AndroidPermission> derivedPermissions(
  AppConfig config, {
  bool billing = false,
}) => [
  if (billing) ...billingPermissions,
  if (config.audioBackground) ...const [
    AndroidPermission('FOREGROUND_SERVICE'),
    AndroidPermission('FOREGROUND_SERVICE_MEDIA_PLAYBACK'),
    AndroidPermission('WAKE_LOCK'),
  ],
  for (final s in config.foregroundServices) ...[
    const AndroidPermission('FOREGROUND_SERVICE'),
    AndroidPermission('FOREGROUND_SERVICE_${foregroundServiceTypes[s]}'),
  ],
  if (config.notifySystemChanges)
    const AndroidPermission('RECEIVE_BOOT_COMPLETED'),
  if (config.exactAlarm == 'use') ...const [
    AndroidPermission('USE_EXACT_ALARM'),
    AndroidPermission('SCHEDULE_EXACT_ALARM', maxSdk: 32),
  ],
  if (config.exactAlarm == 'schedule')
    const AndroidPermission('SCHEDULE_EXACT_ALARM'),
  if (config.capabilities.contains('notify')) ...const [
    AndroidPermission('POST_NOTIFICATIONS'),
    AndroidPermission('VIBRATE'),
  ],
  for (final c in config.components)
    if (c.kind == 'receiver' &&
        c.actions
            .map(intentAction)
            .contains('android.intent.action.BOOT_COMPLETED'))
      const AndroidPermission('RECEIVE_BOOT_COMPLETED'),
];

/// Full intent action name: short names get `android.intent.action.`.
String intentAction(String a) =>
    a.contains('.') ? a : 'android.intent.action.$a';

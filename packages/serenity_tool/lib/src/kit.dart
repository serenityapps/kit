import 'dart:io';

import 'files.dart';
import 'lockfile.dart';

/// The kit's rules at one commit: `platform.yaml`, `policy.yaml` and
/// `pubspec.lock` from a kit checkout (PLATFORM §3.1).
class KitRules {
  KitRules._({
    required this.dir,
    required this.policyDir,
    required this.platformVersion,
    required this.flutter,
    required this.dartSdk,
    required this.workflowsSha,
    required this.networkApps,
    required this.appDirectDependencies,
    required this.appDirectDevDependencies,
    required this.overrideExceptions,
    required this.networkDependencyExceptions,
    required this.bannedEntryPoints,
    required this.foundationAllowlist,
    required this.forbiddenNativeAndroid,
    required this.allowedVia,
    required this.lock,
  });

  /// Reads the rules from the kit checkout at [dir].
  ///
  /// With [versionsDir] (the dual-SHA base run), the version set comes from
  /// that kit instead: `platform.yaml`, `pubspec.lock`, `policy.yaml`
  /// `workflows_sha` and the sync templates. Those legitimately move in a kit
  /// bump, while every rule about what may ship stays [dir]'s.
  factory KitRules.load(String dir, {String? versionsDir}) {
    final versions = versionsDir ?? dir;
    final platformPath = join(versions, 'platform.yaml');
    final policyPath = join(dir, 'policy.yaml');
    final versionsPolicyPath = join(versions, 'policy.yaml');
    final platform = readYamlMap(platformPath);
    final policy = readYamlMap(policyPath);
    final forbiddenNative = mapAt(policy, 'forbidden_native', policyPath);
    return KitRules._(
      dir: versions,
      policyDir: dir,
      platformVersion: stringAt(platform, 'platform', platformPath),
      flutter: stringAt(platform, 'flutter', platformPath),
      dartSdk: stringAt(platform, 'dart_sdk', platformPath),
      workflowsSha: stringAt(
        versions == dir ? policy : readYamlMap(versionsPolicyPath),
        'workflows_sha',
        versionsPolicyPath,
      ),
      networkApps: _entries(policy, 'network_apps', policyPath),
      appDirectDependencies: mapAt(
        policy,
        'app_direct_dependencies',
        policyPath,
      ),
      appDirectDevDependencies: mapAt(
        policy,
        'app_direct_dev_dependencies',
        policyPath,
      ),
      overrideExceptions: _entries(policy, 'override_exceptions', policyPath),
      networkDependencyExceptions: _entries(
        policy,
        'network_dependency_exceptions',
        policyPath,
      ),
      bannedEntryPoints: {
        for (final e in mapAt(
          policy,
          'banned_entry_points',
          policyPath,
        ).entries)
          e.key: [
            for (final v in e.value is List ? e.value! as List : const [])
              v.toString(),
          ],
      },
      foundationAllowlist: {
        for (final v in listAt(policy, 'foundation_allowlist', policyPath))
          v.toString(),
      },
      forbiddenNativeAndroid: [
        for (final v in listAt(forbiddenNative, 'android', policyPath))
          v.toString(),
      ],
      allowedVia: _entries(
        forbiddenNative,
        'allowed_via',
        '$policyPath forbidden_native',
      ),
      lock: readLock(join(versions, 'pubspec.lock')),
    );
  }

  /// Kit checkout of the version set (platform, lock, templates).
  final String dir;

  /// Kit checkout whose `policy.yaml` rules apply.
  final String policyDir;
  final String platformVersion;
  final String flutter;
  final String dartSdk;
  final String workflowsSha;
  final List<Map<String, Object?>> networkApps;
  final Map<String, Object?> appDirectDependencies;
  final Map<String, Object?> appDirectDevDependencies;
  final List<Map<String, Object?>> overrideExceptions;
  final List<Map<String, Object?>> networkDependencyExceptions;

  /// Package → names never called anywhere (`name` or `Type.member`).
  final Map<String, List<String>> bannedEntryPoints;

  /// The only packages `serenity_time`/`serenity_text` may depend on.
  final Set<String> foundationAllowlist;

  /// `forbidden_native.android`: Maven groups (or `group:artifact` prefixes)
  /// `build-android` fails on (PLATFORM §3.3).
  final List<String> forbiddenNativeAndroid;

  /// `forbidden_native.allowed_via`: narrow exceptions to
  /// [forbiddenNativeAndroid] (`{parent, requires, android, decision}`), which
  /// `build-android` honours only under `parent` in apps whose lock has
  /// `requires`, and only when the base and head kit both list them.
  final List<Map<String, Object?>> allowedVia;
  final Map<String, LockedPackage> lock;

  /// Whether [allowlist] (`all` or a list of app ids per package) lets [app]
  /// list [package] itself.
  static bool allows(
    Map<String, Object?> allowlist,
    String package,
    String app,
  ) {
    final v = allowlist[package];
    return v == 'all' || (v is List && v.contains(app));
  }
}

List<Map<String, Object?>> _entries(
  Map<String, Object?> m,
  String key,
  String where,
) {
  final list = listAt(m, key, where);
  for (final e in list) {
    if (e is! Map<String, Object?>) {
      throw ToolException('$where: every `$key` entry must be a map');
    }
  }
  return list.cast<Map<String, Object?>>();
}

/// Whether [dir] is a kit checkout (holds `platform.yaml` and `policy.yaml`).
bool isKitDir(String dir) =>
    File(join(dir, 'platform.yaml')).existsSync() &&
    File(join(dir, 'policy.yaml')).existsSync();

/// Finds the kit checkout pub fetched for the project at [projectDir], through
/// its `.dart_tool/package_config.json` (PLATFORM §3.2): the checkout holding
/// the first `serenity_*` package.
String locateKit(String projectDir) {
  final roots = readPackageRoots(
    join(projectDir, '.dart_tool/package_config.json'),
  );
  for (final e in roots.entries) {
    if (!e.key.startsWith('serenity_')) continue;
    final candidate = Directory(e.value).parent.parent.path;
    if (isKitDir(candidate)) return candidate;
  }
  throw ToolException(
    'no kit checkout found through $projectDir/.dart_tool/package_config.json '
    '(no serenity_* package inside a directory with platform.yaml and '
    'policy.yaml); pass --kit <dir>',
  );
}

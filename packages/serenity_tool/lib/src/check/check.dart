import 'dart:io';

import '../assets/assets.dart';
import '../files.dart';
import '../finding.dart';
import '../kit.dart';
import '../licence.dart';
import '../lockfile.dart';
import '../store/store.dart';
import '../sync/audio_background.dart';
import '../sync/check_managed.dart';
import '../sync/derive.dart' show billingPackage, billingParent;
import '../sync/pubspec_edit.dart' show hasNoXiph, soloudPackage;

/// The repo `serenity_tool check` judges: an app, or the kit itself.
class Project {
  Project(this.dir) : pubspec = readYamlMap(join(dir, 'pubspec.yaml'));

  final String dir;
  final Map<String, Object?> pubspec;

  /// The kit workspace root: it holds the kit files and lists members.
  bool get isKit => isKitDir(dir) && pubspec.containsKey('workspace');

  /// App id as `policy.yaml` names apps: the repo name, which is the pubspec
  /// name with `_` written as `-` (`voice_recorder` → `voice-recorder`).
  String get appId => isKit
      ? 'kit'
      : stringAt(
          pubspec,
          'name',
          join(dir, 'pubspec.yaml'),
        ).replaceAll('_', '-');

  late final Map<String, LockedPackage> lock = readLock(
    join(dir, 'pubspec.lock'),
  );

  late final Map<String, String> packageRoots = readPackageRoots(
    join(dir, '.dart_tool/package_config.json'),
  );
}

/// The platform part of `serenity_tool check` (PLATFORM §3.2) for [project]
/// judged by one kit's [rules]. [today] decides whether an override exception
/// has expired.
List<Finding> checkPlatform(
  Project project,
  KitRules rules, {
  String? app,
  required DateTime today,
}) {
  final id = app ?? project.appId;
  final where = join(project.dir, 'pubspec.yaml');
  final findings = <Finding>[];
  if (project.isKit) {
    findings
      ..addAll(environment(project.pubspec, rules, where, needsFlutter: true))
      ..addAll(kitMembers(project, rules));
  } else {
    findings
      ..addAll(environment(project.pubspec, rules, where, needsFlutter: true))
      ..addAll(kitRefs(project.pubspec, project.lock))
      ..addAll(lockMatchesKit(project.lock, rules.lock))
      ..addAll(directDependencies(project.pubspec, rules, id))
      ..addAll(networkFlag(project.dir, rules, id))
      ..addAll(networkDependencies(project.lock, rules, id))
      ..addAll(derivedDuplicates(project.dir, project.lock))
      ..addAll(audioBackground(project))
      ..addAll(managedFiles(project, rules, id))
      ..addAll(storeListing(project, rules, id));
  }
  findings
    ..addAll(soloudHooks(project))
    ..addAll(allowedVia(rules))
    ..addAll(workflowRefs(project.dir, rules.workflowsSha))
    ..addAll(overrides(project, rules, id, today))
    ..addAll(forbiddenPackages(project.lock))
    ..addAll(licences(project))
    ..addAll(checkAssets(project.dir, kit: project.isKit));
  return findings;
}

/// `environment.flutter` equals `platform.yaml flutter` (when [needsFlutter]
/// or when set) and `environment.sdk` equals `dart_sdk`.
List<Finding> environment(
  Map<String, Object?> pubspec,
  KitRules rules,
  String where, {
  required bool needsFlutter,
}) {
  final env = mapAt(pubspec, 'environment', where);
  final sdk = env['sdk']?.toString();
  final flutter = env['flutter']?.toString();
  return [
    if (sdk != rules.dartSdk)
      Finding(
        'environment',
        '$where: environment.sdk is "$sdk", platform.yaml dart_sdk is '
            '"${rules.dartSdk}"',
      ),
    if ((needsFlutter || flutter != null) && flutter != rules.flutter)
      Finding(
        'environment',
        '$where: environment.flutter is "$flutter", platform.yaml flutter is '
            '"${rules.flutter}"',
      ),
  ];
}

/// Kit mode: every workspace member has the platform version and environment.
List<Finding> kitMembers(Project kit, KitRules rules) {
  final findings = <Finding>[];
  for (final member in listAt(kit.pubspec, 'workspace', kit.dir)) {
    final where = join(join(kit.dir, member.toString()), 'pubspec.yaml');
    final pubspec = readYamlMap(where);
    findings.addAll(environment(pubspec, rules, where, needsFlutter: false));
    final version = pubspec['version']?.toString();
    if (version != rules.platformVersion) {
      findings.add(
        Finding(
          'version',
          '$where: version is "$version", platform.yaml platform is '
              '"${rules.platformVersion}"',
        ),
      );
    }
  }
  return findings;
}

const kitUrl = 'https://github.com/serenityapps/kit';
final _sha = RegExp(r'^[0-9a-f]{40}$');

/// Every `serenity_*` dependency is a git dependency on the kit repo at one
/// identical full SHA, and the lock resolved that SHA.
List<Finding> kitRefs(
  Map<String, Object?> pubspec,
  Map<String, LockedPackage> lock,
) {
  final findings = <Finding>[];
  final refs = <String, String>{};
  for (final section in ['dependencies', 'dev_dependencies']) {
    for (final e in mapAt(pubspec, section, 'pubspec.yaml').entries) {
      if (!e.key.startsWith('serenity_')) continue;
      final spec = e.value;
      final git = spec is Map<String, Object?> ? spec['git'] : null;
      final gitMap = git is Map<String, Object?>
          ? git
          : <String, Object?>{'url': git};
      final url = gitMap['url']?.toString();
      final ref = gitMap['ref']?.toString();
      if (url != kitUrl && url != '$kitUrl.git') {
        findings.add(
          Finding(
            'kit-ref',
            '${e.key}: not a git dependency on $kitUrl (url: $url)',
          ),
        );
      }
      if (ref == null || !_sha.hasMatch(ref)) {
        findings.add(
          Finding(
            'kit-ref',
            '${e.key}: ref "$ref" is not a full 40-character lowercase SHA',
          ),
        );
      }
      refs[e.key] = '$ref';
    }
  }
  final distinct = refs.values.toSet();
  if (distinct.length > 1) {
    findings.add(
      Finding(
        'kit-ref',
        'serenity_* refs differ: '
            '${[for (final e in refs.entries) '${e.key} @ ${e.value}'].join(', ')}',
      ),
    );
  }
  for (final p in lock.values) {
    if (!p.name.startsWith('serenity_')) continue;
    if (p.source != 'git' || !refs.values.contains(p.resolvedRef)) {
      findings.add(
        Finding(
          'kit-ref',
          '${p.name}: pubspec.lock has ${p.pin}, not the pubspec ref',
        ),
      );
    }
  }
  return findings;
}

/// Every package in the app lock has the kit lock's version and source; a
/// third-party package the kit lock lacks fails. SDK packages the kit lock
/// lacks are pinned by the Flutter version; `serenity_*` by [kitRefs].
List<Finding> lockMatchesKit(
  Map<String, LockedPackage> app,
  Map<String, LockedPackage> kit,
) {
  final findings = <Finding>[];
  for (final p in app.values) {
    if (p.name.startsWith('serenity_')) continue;
    final k = kit[p.name];
    if (k == null) {
      if (p.source == 'sdk') continue;
      findings.add(
        Finding(
          'lock-missing',
          '${p.name} ${p.pin} is not in the kit lock: add it to '
              'serenity_versions first',
        ),
      );
    } else if (p.pin != k.pin || p.url != k.url) {
      findings.add(
        Finding(
          'lock-version',
          '${p.name}: app lock has ${p.pin}, kit lock has ${k.pin}',
        ),
      );
    }
  }
  return findings;
}

/// Direct and dev dependencies are the Flutter SDK, `serenity_*` or in the
/// `policy.yaml` allowlists for this app.
List<Finding> directDependencies(
  Map<String, Object?> pubspec,
  KitRules rules,
  String app,
) {
  final findings = <Finding>[];
  for (final (section, allowlist, rule, key) in [
    (
      'dependencies',
      rules.appDirectDependencies,
      'direct-dependency',
      'app_direct_dependencies',
    ),
    (
      'dev_dependencies',
      rules.appDirectDevDependencies,
      'dev-dependency',
      'app_direct_dev_dependencies',
    ),
  ]) {
    for (final e in mapAt(pubspec, section, 'pubspec.yaml').entries) {
      final spec = e.value;
      if (spec is Map && spec['sdk'] == 'flutter') continue;
      if (e.key.startsWith('serenity_')) continue;
      if (KitRules.allows(allowlist, e.key, app)) continue;
      findings.add(
        Finding(
          rule,
          '$section: ${e.key} is not allowed for $app (policy.yaml $key); '
          'use it through a kit package',
        ),
      );
    }
  }
  return findings;
}

final _uses = RegExp(
  r'''uses:\s*['"]?serenityapps/workflows/([^@\s'"]+)@([^\s'"#]+)''',
);

/// Every `uses: serenityapps/workflows/...@<ref>` equals `workflows_sha`.
List<Finding> workflowRefs(String projectDir, String workflowsSha) {
  final dir = Directory(join(projectDir, '.github/workflows'));
  if (!dir.existsSync()) return const [];
  final files =
      dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.yml') || f.path.endsWith('.yaml'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  final findings = <Finding>[];
  for (final f in files) {
    final lines = f.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      final m = _uses.firstMatch(lines[i]);
      if (m == null || m.group(2) == workflowsSha) continue;
      findings.add(
        Finding(
          'workflow-sha',
          '${f.path}:${i + 1}: ${m.group(1)} @ ${m.group(2)}, policy.yaml '
              'workflows_sha is $workflowsSha',
        ),
      );
    }
  }
  return findings;
}

/// `dependency_overrides` (in the pubspec or `pubspec_overrides.yaml`) only
/// with a live `override_exceptions` entry for this app and package.
List<Finding> overrides(
  Project project,
  KitRules rules,
  String app,
  DateTime today,
) {
  final names = {
    ...mapAt(project.pubspec, 'dependency_overrides', 'pubspec.yaml').keys,
  };
  final extra = join(project.dir, 'pubspec_overrides.yaml');
  if (File(extra).existsSync()) {
    names.addAll(mapAt(readYamlMap(extra), 'dependency_overrides', extra).keys);
  }
  final day = DateTime(today.year, today.month, today.day);
  final findings = <Finding>[];
  for (final name in names) {
    final entries = rules.overrideExceptions.where(
      (e) => e['app']?.toString() == app && e['package']?.toString() == name,
    );
    if (entries.isEmpty) {
      findings.add(
        Finding(
          'override',
          'dependency_overrides.$name has no policy.yaml override_exceptions '
              'entry for $app',
        ),
      );
      continue;
    }
    final live = entries.any((e) {
      final expires = DateTime.tryParse('${e['expires']}');
      return expires != null && !day.isAfter(expires);
    });
    if (!live) {
      findings.add(
        Finding(
          'override',
          'dependency_overrides.$name: the override_exceptions entry has '
              'expired or has no valid `expires` (YYYY-MM-DD)',
        ),
      );
    }
  }
  return findings;
}

/// `serenity.yaml network: true` needs a `policy.yaml network_apps` entry for
/// the app (SEC-33).
List<Finding> networkFlag(String projectDir, KitRules rules, String app) {
  final path = join(projectDir, 'serenity.yaml');
  if (!File(path).existsSync()) {
    return const [Finding('serenity-yaml', 'serenity.yaml is missing')];
  }
  final network = readYamlMap(path)['network'] == true;
  if (!network || rules.networkApps.any((e) => e['app']?.toString() == app)) {
    return const [];
  }
  return [
    Finding(
      'network-app',
      'serenity.yaml has network: true but policy.yaml network_apps has no '
          'entry for $app (SEC-33)',
    ),
  ];
}

/// A project whose lock has `flutter_soloud` (through serenity_audio) builds
/// it without the Xiph codecs: its root pubspec sets
/// `hooks.user_defines.flutter_soloud.no_xiph_libs: true` (kit ADR 0010).
/// Without it the build hook downloads prebuilt Xiph libraries at build time
/// and links codecs whose notices the app doesn't carry.
List<Finding> soloudHooks(Project project) {
  if (!project.lock.containsKey(soloudPackage)) return const [];
  try {
    if (hasNoXiph(project.pubspec)) return const [];
  } on ToolException catch (e) {
    return [Finding('soloud-hooks', e.message)];
  }
  return [
    Finding(
      'soloud-hooks',
      'pubspec.yaml: the lock has $soloudPackage but hooks.user_defines.'
          '$soloudPackage.no_xiph_libs is not true'
          '${project.isKit ? '' : ' (run `serenity_tool sync`, which adds it)'}',
    ),
  ];
}

/// A `network_dependency_exceptions` package may only be in the locks of the
/// apps its entry lists.
List<Finding> networkDependencies(
  Map<String, LockedPackage> lock,
  KitRules rules,
  String app,
) => [
  for (final e in rules.networkDependencyExceptions)
    if (lock.containsKey('${e['package']}') &&
        !(e['apps'] is List && (e['apps']! as List).contains(app)))
      Finding(
        'network-dependency',
        '${e['package']} is in the lock but policy.yaml '
            'network_dependency_exceptions does not list $app for it',
      ),
];

/// ENGINEERING §13.4 forbidden packages, as globs over package names.
const forbiddenPackagePatterns = [
  'firebase_*',
  'google_mobile_ads',
  'sentry*',
  '*crashlytics*',
  'amplitude*',
  'mixpanel*',
  'appsflyer*',
  'adjust*',
  'facebook*',
  'onesignal*',
  'google_mlkit*',
  'posthog*',
  'datadog*',
  'bugsnag*',
  'instabug*',
  'in_app_review',
];

final _forbidden = [
  for (final glob in forbiddenPackagePatterns)
    (glob, RegExp('^${glob.replaceAll('*', '.*')}\$')),
];

/// No package in the lock, transitives included, is a forbidden package.
List<Finding> forbiddenPackages(Map<String, LockedPackage> lock) => [
  for (final name in lock.keys)
    for (final (glob, re) in _forbidden)
      if (re.hasMatch(name))
        Finding('forbidden-package', '$name matches forbidden "$glob"'),
];

/// Every package in the lock, transitives included, has an allowed licence,
/// read offline from the package pub fetched. SDK packages (Flutter, BSD-3)
/// and kit packages (Apache-2.0) are ours.
List<Finding> licences(Project project) {
  final findings = <Finding>[];
  for (final p in project.lock.values) {
    if (p.source == 'sdk' || p.name.startsWith('serenity_')) continue;
    final root = project.packageRoots[p.name];
    if (root == null) {
      findings.add(
        Finding(
          'licence',
          '${p.name} is not in .dart_tool/package_config.json; run '
              '`flutter pub get`',
        ),
      );
      continue;
    }
    final verdict = classifyLicence(root);
    if (!verdict.allowed) {
      findings.add(
        Finding(
          'licence',
          '${p.name} ${p.version}: ${verdict.name} (ENGINEERING §13.3)',
        ),
      );
    }
  }
  return findings;
}

final _module = RegExp(r'^[A-Za-z0-9_.-]+:[A-Za-z0-9_.-]+$');

/// `policy.yaml forbidden_native.allowed_via` stays the one narrow exception
/// PLATFORM §3.3 allows (maintainer 2026-12-27, "Keep billing, reword text";
/// kit ADR 0008): parent [billingParent], opt-in [billingPackage], a recorded
/// decision, and named `group:artifact` modules that a `forbidden_native.android`
/// entry covers. Never a whole group, so no forbidden group is dropped.
List<Finding> allowedVia(KitRules rules) {
  final findings = <Finding>[];
  void add(int i, String message) => findings.add(
    Finding(
      'allowed-via',
      'policy.yaml forbidden_native.allowed_via[$i]: $message',
    ),
  );
  for (final (i, e) in rules.allowedVia.indexed) {
    if (e['parent']?.toString() != billingParent) {
      add(i, 'parent must be $billingParent, not "${e['parent']}"');
    }
    if (e['requires']?.toString() != billingPackage) {
      add(i, 'requires must be $billingPackage, not "${e['requires']}"');
    }
    final decision = e['decision']?.toString();
    if (decision == null ||
        !File(join(rules.policyDir, decision)).existsSync()) {
      add(i, 'decision must name a file in the kit (the ADR), not "$decision"');
    }
    final modules = e['android'];
    if (modules is! List || modules.isEmpty) {
      add(i, 'android must list the excepted group:artifact modules');
      continue;
    }
    for (final m in modules.map((m) => '$m')) {
      if (!_module.hasMatch(m)) {
        add(
          i,
          '"$m" is not one group:artifact; exceptions name modules, never '
          'a whole group',
        );
      } else if (!rules.forbiddenNativeAndroid.any((f) => _covers(f, m))) {
        add(
          i,
          '$m is in no forbidden_native.android group, so it needs no '
          'exception',
        );
      }
    }
  }
  return findings;
}

/// Whether forbidden entry [f] (a group, or a `group:artifact` prefix) covers
/// module [m], as `build-android` matches them.
bool _covers(String f, String m) {
  if (f.contains(':')) return m.startsWith(f);
  final group = m.split(':').first;
  return group == f || group.startsWith('$f.');
}

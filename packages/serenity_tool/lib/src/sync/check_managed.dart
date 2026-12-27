import 'dart:io';

import '../check/check.dart';
import '../files.dart';
import '../finding.dart';
import '../kit.dart';
import '../lockfile.dart';
import 'app_config.dart';
import 'derive.dart';
import 'plan.dart';

/// `check`: managed files differ from what `sync` would write (PLATFORM
/// §3.2). Skipped for a kit that has no sync templates yet.
List<Finding> managedFiles(Project project, KitRules rules, String app) {
  if (!SyncTable.exists(rules.dir)) return const [];
  try {
    return [
      for (final e in missingDevDependencies(project.pubspec, rules).entries)
        Finding(
          'managed-dev-dependency',
          'dev_dependencies: ${e.key} is missing; the managed files need it '
              '(run `serenity_tool sync`, which adds ${e.key}: ${e.value})',
        ),
      for (final path in differing(
        project.dir,
        planManaged(project, rules, appId: app),
      ))
        Finding(
          'managed-file',
          '$path differs from what `serenity_tool sync` writes; run it '
              '(edits go to the kit templates)',
        ),
    ];
  } on ToolException catch (e) {
    return [Finding('managed-file', e.message)];
  }
}

/// `check`: a permission `serenity.yaml` lists that another key (or, for a
/// billing app, [billingPackage] in [lock]) already derives, or
/// `ios.background_modes` repeating `audio.background` (ARC-12).
List<Finding> derivedDuplicates(
  String projectDir,
  Map<String, LockedPackage> lock,
) {
  if (!File(join(projectDir, 'serenity.yaml')).existsSync()) return const [];
  final AppConfig config;
  try {
    config = AppConfig.read(projectDir);
  } on ToolException catch (e) {
    return [Finding('serenity-yaml', e.message)];
  }
  final derived = {
    for (final p in derivedPermissions(
      config,
      billing: sellsThroughStores(lock),
    ))
      p.fullName,
  };
  return [
    for (final p in config.androidPermissions)
      if (derived.contains(p.fullName))
        Finding(
          'derived-permission',
          'serenity.yaml permissions.android lists ${p.name}, which another '
              'key already derives; remove it',
        ),
    if (config.audioBackground && config.iosBackgroundModes.contains('audio'))
      const Finding(
        'derived-permission',
        'serenity.yaml ios.background_modes lists audio, which '
            'audio.background already derives; remove it',
      ),
  ];
}

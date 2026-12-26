import 'dart:io';

import 'args.dart';
import 'assets/assets.dart';
import 'check/check.dart';
import 'each.dart';
import 'files.dart';
import 'finding.dart';
import 'kit.dart';
import 'policy/policy.dart';
import 'store/store.dart';
import 'sync/sync_command.dart';

const usage = '''
Usage: serenity_tool <command> [options]

Commands:
  check   Platform check (PLATFORM §3.2) of the app or kit in --project.
          --project <dir>   repo to check (default: current directory)
          --kit <dir>       kit checkout whose rules judge it (default: found
                            through .dart_tool/package_config.json; the kit
                            itself when --project is the kit)
          --base-kit <dir>  also judge by this kit's rules (dual-SHA: the base
                            branch's kit); both runs must pass
          --versions-from <dir>  take the version set (platform.yaml,
                            pubspec.lock, workflows_sha, sync templates) from
                            this kit and only the policy.yaml rules from --kit;
                            the --base-kit run always does this with the head
          --app <id>        app id in policy.yaml (default: pubspec name with
                            "_" as "-")
  policy  Source rules (ENGINEERING §13.4, PLATFORM §1, §2, §2.3) over lib/ of
          the app, or of every kit member at the kit root: layers, name
          clashes, network APIs and banned entry points, time sources, pref
          keys, native ports. Takes --project, --kit, --base-kit and
          --versions-from as above.
  each    Runs a command in every kit workspace member, in workspace order;
          exits 1 if any run fails. SERENITY_MEMBER and SERENITY_MEMBER_DIR
          name the member.
          serenity_tool each [--changed [--base <ref>]] [--list] [--] <cmd>…
          --changed     only members whose files changed since the merge base
                        with --base (default origin/main; uncommitted and
                        untracked files count), or that depend on one through
                        path: dependencies; root pubspec.yaml, pubspec.lock or
                        platform.yaml changes select every member
          --list        print the selected members' paths instead of running
          --project     kit root (default: current directory)
  assets  Third-party files (PLATFORM §6): every file under assets/ and
          testing/fixtures/ (of the app, or of each kit member) has an
          assets/ASSETS.yaml entry with an allowed licence and the right
          sha256, and NOTICE carries the block generated from them.
          serenity_tool assets [--project <dir>] [--write]
          --write       rewrite the NOTICE block first
  sync    Writes the app's managed files from the kit (PLATFORM §3.3, §6):
          templates/app files, the build.gradle.kts SDK block, the manifest
          permission and component blocks (derived permissions, exported
          components), the MainActivity base class, the Info.plist block,
          PrivacyInfo.xcprivacy, the Podfile, background_entrypoints.dart;
          environment from platform.yaml; seeds pubspec.lock from the kit
          lock (then run `flutter pub get`). Idempotent.
          --kit <sha>       move to this kit commit: it must be on kit main
                            and not older than the app's ref (needs network)
          --kit-dir <dir>   use this kit checkout (default: found through
                            .dart_tool/package_config.json); refs unchanged
          --kit-repo <url>  kit repo to clone (default: the public kit)
          --project, --app  as for check
  kit-ancestry
          The local twin of the CI kit ancestry step: the app's one kit SHA
          (pubspec refs and lock resolved-refs) must be on kit main.
          Takes --project and --kit-repo.
  store   Checks store/listing.yaml (PLATFORM §7.6): Play title 30, short 80,
          full 4000; App Store name 2-30, subtitle 30, description 4000,
          keywords 100 bytes, each longer than 2 characters; no promotional
          words in titles. Appends the kit's org block to the full text and
          writes fastlane/metadata/{android,ios}/<locale>/ and, for App Store
          apps, store/review-note.md. Writes nothing when a check fails.
          Takes --project, --kit-dir and --app as for sync.
''';

/// Runs the tool; returns the process exit code (0 ok, 1 problems found,
/// 64 usage error). [now] is the wall clock, read by the caller.
Future<int> runTool(
  List<String> args, {
  required StringSink out,
  required StringSink err,
  required String cwd,
  required DateTime now,
}) async {
  try {
    if (args.isEmpty || args.first == 'help' || args.first == '--help') {
      out.write(usage);
      return args.isEmpty ? 64 : 0;
    }
    final rest = args.sublist(1);
    switch (args.first) {
      case 'check':
        return _run('check', rest, out, cwd, now);
      case 'policy':
        return _run('policy', rest, out, cwd, now);
      case 'each':
        return await _each(rest, out, err, cwd);
      case 'assets':
        return runAssets(rest, out, cwd);
      case 'sync':
        return await runSync(rest, out, cwd);
      case 'kit-ancestry':
        return await runKitAncestry(rest, out, cwd);
      case 'store':
        return runStore(rest, out, cwd);
      default:
        throw UsageException('unknown command "${args.first}"');
    }
  } on UsageException catch (e) {
    err
      ..writeln('serenity_tool: $e')
      ..write(usage);
    return 64;
  } on ToolException catch (e) {
    err.writeln('serenity_tool: $e');
    return 1;
  }
}

int _run(
  String command,
  List<String> raw,
  StringSink out,
  String cwd,
  DateTime now,
) {
  final a = Args.parse(
    raw,
    options: {
      'project',
      'kit',
      'base-kit',
      'versions-from',
      if (command == 'check') 'app',
    },
  );
  if (a.rest.isNotEmpty) throw UsageException('unexpected "${a.rest.first}"');
  final project = Project(_abs(a.options['project'] ?? cwd, cwd));
  final head =
      a.options['kit'] ??
      (project.isKit ? project.dir : locateKit(project.dir));
  final headDir = _abs(head, cwd);
  final versionsOption = a.options['versions-from'];
  final versions = versionsOption == null ? null : _abs(versionsOption, cwd);
  final runs = [
    (versions == null ? 'head kit' : 'kit', headDir, versions),
    if (a.options['base-kit'] case final base?)
      ('base kit', _abs(base, cwd), versions ?? headDir),
  ];
  var problems = 0;
  for (final (label, dir, versionsDir) in runs) {
    final rules = KitRules.load(dir, versionsDir: versionsDir);
    final findings = command == 'check'
        ? checkPlatform(project, rules, app: a.options['app'], today: now)
        : checkPolicy(project, rules);
    problems += _report(command, label, dir, findings, out);
  }
  out.writeln(
    problems == 0
        ? 'serenity_tool $command: passed'
        : 'serenity_tool $command: $problems problem(s)',
  );
  return problems == 0 ? 0 : 1;
}

Future<int> _each(
  List<String> raw,
  StringSink out,
  StringSink err,
  String cwd,
) async {
  final a = Args.parse(
    raw,
    options: {'project', 'base'},
    flags: {'changed', 'list'},
  );
  final changed = a.flags.contains('changed');
  final list = a.flags.contains('list');
  if (list == a.rest.isNotEmpty) {
    throw UsageException('each takes a command or --list, not both');
  }
  if (a.options.containsKey('base') && !changed) {
    throw UsageException('--base needs --changed');
  }
  final dir = _abs(a.options['project'] ?? cwd, cwd);
  if (!isKitDir(dir)) {
    throw ToolException('each runs at the kit root; $dir is not one');
  }
  final members = workspaceMembers(dir);
  final base = a.options['base'] ?? 'origin/main';
  final selected = changed
      ? changedMembers(members, await changedFiles(dir, base))
      : members;
  if (list) {
    for (final m in selected) {
      out.writeln(m.path);
    }
    return 0;
  }
  if (selected.isEmpty) {
    out.writeln('serenity_tool each: no member changed since $base');
    return 0;
  }
  final failed = <String>[];
  for (final m in selected) {
    out.writeln('== ${m.name} (${m.path}): ${a.rest.join(' ')}');
    final code = await runProcess(
      a.rest,
      m.dir,
      {'SERENITY_MEMBER': m.name, 'SERENITY_MEMBER_DIR': m.path},
      out,
      err,
    );
    if (code != 0) {
      failed.add(m.name);
      out.writeln('== ${m.name}: exit $code');
    }
  }
  out.writeln(
    failed.isEmpty
        ? 'serenity_tool each: ${selected.length} member(s) passed'
        : 'serenity_tool each: ${failed.length} of ${selected.length} failed: '
              '${failed.join(', ')}',
  );
  return failed.isEmpty ? 0 : 1;
}

int _report(
  String command,
  String label,
  String dir,
  List<Finding> findings,
  StringSink out,
) {
  out.writeln('$command with the rules of the $label ($dir):');
  for (final f in findings) {
    out.writeln('  FAIL $f');
  }
  if (findings.isEmpty) out.writeln('  ok');
  return findings.length;
}

String _abs(String path, String cwd) {
  final p = path.startsWith('/') ? path : join(cwd, path);
  return Directory(p).absolute.uri
      .normalizePath()
      .toFilePath()
      .replaceFirst(RegExp(r'/$'), '');
}

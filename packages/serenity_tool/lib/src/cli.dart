import 'dart:io';

import 'args.dart';
import 'check/check.dart';
import 'files.dart';
import 'finding.dart';
import 'kit.dart';
import 'policy/policy.dart';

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
          --app <id>        app id in policy.yaml (default: pubspec name with
                            "_" as "-")
  policy  Source rules (ENGINEERING §13.4, PLATFORM §1, §2, §2.3) over lib/ of
          the app, or of every kit member at the kit root: layers, name
          clashes, network APIs and banned entry points, time sources, pref
          keys, native ports. Takes --project, --kit and --base-kit as above.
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
    options: {'project', 'kit', 'base-kit', if (command == 'check') 'app'},
  );
  if (a.rest.isNotEmpty) throw UsageException('unexpected "${a.rest.first}"');
  final project = Project(_abs(a.options['project'] ?? cwd, cwd));
  final head =
      a.options['kit'] ??
      (project.isKit ? project.dir : locateKit(project.dir));
  final runs = [
    ('head kit', _abs(head, cwd)),
    if (a.options['base-kit'] case final base?) ('base kit', _abs(base, cwd)),
  ];
  var problems = 0;
  for (final (label, dir) in runs) {
    final rules = KitRules.load(dir);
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

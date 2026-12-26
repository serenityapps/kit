import 'dart:io';

import 'package:serenity_tool/serenity_tool.dart';

Future<void> main(List<String> args) async {
  exitCode = await runTool(
    args,
    out: stdout,
    err: stderr,
    cwd: Directory.current.path,
    now: DateTime.now(),
  );
}

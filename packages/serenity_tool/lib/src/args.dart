import 'files.dart';

/// Parsed command line: `--name value`, `--name=value`, `--flag`, and the rest
/// after `--` (or the first word that isn't an option).
class Args {
  Args._(this.options, this.flags, this.rest);

  /// Parses [args] against the allowed [options] (take a value) and [flags].
  factory Args.parse(
    List<String> args, {
    Set<String> options = const {},
    Set<String> flags = const {},
  }) {
    final values = <String, String>{};
    final set = <String>{};
    var i = 0;
    for (; i < args.length; i++) {
      final a = args[i];
      if (a == '--') {
        i++;
        break;
      }
      if (!a.startsWith('--')) break;
      final eq = a.indexOf('=');
      final name = a.substring(2, eq < 0 ? a.length : eq);
      if (flags.contains(name) && eq < 0) {
        set.add(name);
      } else if (options.contains(name)) {
        if (eq >= 0) {
          values[name] = a.substring(eq + 1);
        } else if (i + 1 < args.length) {
          values[name] = args[++i];
        } else {
          throw UsageException('--$name needs a value');
        }
      } else {
        throw UsageException('unknown option $a');
      }
    }
    return Args._(values, set, args.sublist(i));
  }

  final Map<String, String> options;
  final Set<String> flags;
  final List<String> rest;
}

/// A command line the tool doesn't understand.
class UsageException extends ToolException {
  UsageException(super.message);
}

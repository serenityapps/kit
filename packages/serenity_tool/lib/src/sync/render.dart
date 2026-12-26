import '../files.dart';

final _placeholder = RegExp(r'%%([a-z][a-z0-9_.]*)%%');
final _section = RegExp(r'^\s*%%([#/])([a-z][a-z0-9_.]*)%%\s*$');

/// Renders a kit template: lines `%%#flag%%` … `%%/flag%%` keep what they
/// enclose only when [flags] has `flag` true; `%%name%%` is replaced by
/// [values]. An unknown name or flag, or an unclosed section, fails.
String render(
  String template,
  Map<String, String> values,
  String where, {
  Map<String, bool> flags = const {},
}) {
  final out = StringBuffer();
  final open = <(String, bool)>[];
  final lines = template.split('\n');
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final m = _section.firstMatch(line);
    if (m != null) {
      final name = m.group(2)!;
      if (m.group(1) == '#') {
        final on = flags[name];
        if (on == null) throw ToolException('$where: unknown flag "$name"');
        open.add((name, on));
      } else {
        if (open.isEmpty || open.last.$1 != name) {
          throw ToolException('$where:${i + 1}: unexpected %%/$name%%');
        }
        open.removeLast();
      }
      continue;
    }
    if (open.any((s) => !s.$2)) continue;
    out.write(
      line.replaceAllMapped(_placeholder, (p) {
        final v = values[p.group(1)];
        if (v == null) {
          throw ToolException('$where:${i + 1}: unknown value "${p.group(1)}"');
        }
        return v;
      }),
    );
    if (i < lines.length - 1) out.write('\n');
  }
  if (open.isNotEmpty) {
    throw ToolException('$where: %%#${open.last.$1}%% is never closed');
  }
  return out.toString();
}

/// Comment styles for managed block markers.
enum CommentStyle {
  /// `// …`
  slashes,

  /// `<!-- … -->`
  xml;

  String wrap(String text) => this == slashes ? '// $text' : '<!-- $text -->';
}

/// Marker text that opens a managed block named [name].
String beginMarker(String name) =>
    'BEGIN serenity managed: $name (serenity_tool sync; edit the kit '
    'templates instead)';

/// Marker text that closes a managed block named [name].
String endMarker(String name) => 'END serenity managed: $name';

/// Line range `[begin, end]` (marker lines included) of block [name] in
/// [lines], or null when the file has none.
(int, int)? findBlock(List<String> lines, String name, String where) {
  final begin = lines.indexWhere(
    (l) => l.contains('BEGIN serenity managed: $name '),
  );
  if (begin < 0) return null;
  final end = lines.indexWhere((l) => l.contains(endMarker(name)), begin + 1);
  if (end < 0) {
    throw ToolException('$where: managed block "$name" has no end marker');
  }
  return (begin, end);
}

/// Replaces the content of managed block [name] in [text] with [content]
/// lines, each indented by [indent]; when the file has no block yet, inserts
/// it before (or, with [after], after) the first (or, with [last], the last)
/// line matching [anchor].
String replaceBlock(
  String text,
  String name,
  List<String> content,
  String where, {
  required CommentStyle style,
  required String indent,
  required Pattern anchor,
  bool after = false,
  bool last = false,
}) {
  final lines = text.split('\n');
  final block = [
    '$indent${style.wrap(beginMarker(name))}',
    for (final c in content) c.isEmpty ? '' : '$indent$c',
    '$indent${style.wrap(endMarker(name))}',
  ];
  final range = findBlock(lines, name, where);
  if (range != null) {
    lines.replaceRange(range.$1, range.$2 + 1, block);
  } else {
    bool hit(String l) => l.contains(anchor);
    final at = last ? lines.lastIndexWhere(hit) : lines.indexWhere(hit);
    if (at < 0) {
      throw ToolException(
        '$where: no place for managed block "$name" (looked for $anchor)',
      );
    }
    lines.insertAll(after ? at + 1 : at, block);
  }
  return lines.join('\n');
}

/// Escapes text for XML content and attribute values.
String xmlEscape(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

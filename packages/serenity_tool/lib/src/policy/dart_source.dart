/// A small Dart tokenizer: enough to read directives, top-level type names and
/// call shapes without depending on `package:analyzer` (whose AST API changes
/// with every major release). Comments and string contents never look like
/// code, and code inside string interpolations is tokenized like any other.
library;

enum Kind { ident, string, number, punct }

class Token {
  Token(this.kind, this.text, this.line, {this.value});

  final Kind kind;

  /// Source text (for strings, the whole literal).
  final String text;
  final int line;

  /// For a string literal without interpolation, its value; else `null`.
  final String? value;

  bool isPunct(String p) => kind == Kind.punct && text == p;
  bool isIdent([String? name]) =>
      kind == Kind.ident && (name == null || text == name);

  @override
  String toString() => text;
}

class Comment {
  Comment(this.text, this.line);

  final String text;
  final int line;
}

/// One `import`, `export` or `part` directive.
class Directive {
  Directive(this.keyword, this.uri, this.line, this.show, this.hide);

  final String keyword;
  final String uri;
  final int line;
  final Set<String>? show;
  final Set<String> hide;
}

/// The tokens and comments of one Dart file.
class DartSource {
  DartSource(this.text) {
    _Lexer(text, tokens, comments).run();
  }

  final String text;
  final List<Token> tokens = [];
  final List<Comment> comments = [];

  /// Top-level `import`/`export`/`part` directives (`part of` excluded).
  late final List<Directive> directives = _directives();

  /// Public type names declared at the top level: classes, mixins, enums,
  /// typedefs and extension types.
  late final List<String> publicTypes = [
    for (final (name, _) in typeDeclarations)
      if (!name.startsWith('_')) name,
  ];

  /// Every top-level type declaration with its line.
  late final List<(String, int)> typeDeclarations = _types();

  /// Index of the `)`, `]`, `}` or `>` closing the bracket at [open], or the
  /// last index when unbalanced.
  int closing(int open) {
    final pairs = {'(': ')', '[': ']', '{': '}', '<': '>'};
    final o = tokens[open].text;
    final c = pairs[o]!;
    var depth = 0;
    for (var i = open; i < tokens.length; i++) {
      if (tokens[i].isPunct(o)) depth++;
      if (tokens[i].isPunct(c) && --depth == 0) return i;
    }
    return tokens.length - 1;
  }

  List<Directive> _directives() {
    final out = <Directive>[];
    var depth = 0;
    for (var i = 0; i < tokens.length; i++) {
      final t = tokens[i];
      if (t.isPunct('{')) depth++;
      if (t.isPunct('}')) depth--;
      if (depth != 0 ||
          !(t.isIdent('import') || t.isIdent('export') || t.isIdent('part')) ||
          i + 1 >= tokens.length ||
          tokens[i + 1].kind != Kind.string) {
        continue;
      }
      Set<String>? show;
      final hide = <String>{};
      var j = i + 2;
      Set<String>? current;
      for (; j < tokens.length && !tokens[j].isPunct(';'); j++) {
        final w = tokens[j];
        if (w.isIdent('show')) {
          current = show ??= {};
        } else if (w.isIdent('hide')) {
          current = hide;
        } else if (w.isIdent('if') || w.isIdent('as')) {
          current = null;
        } else if (w.kind == Kind.ident && current != null) {
          current.add(w.text);
        }
      }
      out.add(Directive(t.text, tokens[i + 1].value ?? '', t.line, show, hide));
      i = j;
    }
    return out;
  }

  List<(String, int)> _types() {
    final out = <(String, int)>[];
    var depth = 0;
    for (var i = 0; i < tokens.length - 1; i++) {
      final t = tokens[i];
      if (t.isPunct('{')) depth++;
      if (t.isPunct('}')) depth--;
      if (depth != 0 || t.kind != Kind.ident) continue;
      final next = tokens[i + 1];
      String? name;
      if (t.text == 'class' || t.text == 'enum') {
        name = next.text;
      } else if (t.text == 'mixin' && !next.isIdent('class')) {
        name = next.text;
      } else if (t.text == 'extension' && next.isIdent('type')) {
        var k = i + 2;
        if (tokens[k].isIdent('const')) k++;
        name = tokens[k].text;
      } else if (t.text == 'typedef') {
        name = _typedefName(i + 1);
      }
      if (name != null && next.kind == Kind.ident) out.add((name, t.line));
    }
    return out;
  }

  // `typedef Name<T> = …;` or the old `typedef void Name(…);`.
  String _typedefName(int start) {
    var last = tokens[start].text;
    for (var k = start; k < tokens.length; k++) {
      final w = tokens[k];
      if (w.isPunct('=')) return tokens[start].text;
      if (w.isPunct('(') || w.isPunct('<')) return last;
      if (w.kind == Kind.ident) last = w.text;
    }
    return last;
  }
}

const _ops = ['?..', '...', '??=', '?.', '??', '&&', '||', '=>', '..'];

class _Lexer {
  _Lexer(this.s, this.tokens, this.comments);

  final String s;
  final List<Token> tokens;
  final List<Comment> comments;
  int pos = 0;
  int line = 1;

  void run() => _code(stopAtBrace: false);

  String get _c => s[pos];
  bool _at(String p) => s.startsWith(p, pos);

  void _advance(int n) {
    for (var k = 0; k < n && pos < s.length; k++) {
      if (s[pos] == '\n') line++;
      pos++;
    }
  }

  // Lexes code; with [stopAtBrace] returns at the `}` that closes an
  // interpolation (leaving it unconsumed).
  void _code({required bool stopAtBrace}) {
    var depth = 0;
    while (pos < s.length) {
      final c = _c;
      if (c == ' ' || c == '\t' || c == '\n' || c == '\r') {
        _advance(1);
      } else if (_at('//')) {
        final end = s.indexOf('\n', pos);
        final stop = end < 0 ? s.length : end;
        comments.add(Comment(s.substring(pos, stop), line));
        _advance(stop - pos);
      } else if (_at('/*')) {
        _blockComment();
      } else if (_isIdentStart(c)) {
        _identOrString();
      } else if (c == '"' || c == "'") {
        _string(raw: false);
      } else if (_isDigit(c)) {
        _number();
      } else {
        if (c == '{') depth++;
        if (c == '}') {
          if (stopAtBrace && depth == 0) return;
          depth--;
        }
        final op = _ops.firstWhere(_at, orElse: () => c);
        tokens.add(Token(Kind.punct, op, line));
        _advance(op.length);
      }
    }
  }

  void _blockComment() {
    final start = pos;
    final startLine = line;
    var depth = 0;
    while (pos < s.length) {
      if (_at('/*')) {
        depth++;
        _advance(2);
      } else if (_at('*/')) {
        _advance(2);
        if (--depth == 0) break;
      } else {
        _advance(1);
      }
    }
    comments.add(Comment(s.substring(start, pos), startLine));
  }

  void _identOrString() {
    if (_c == 'r' &&
        pos + 1 < s.length &&
        (s[pos + 1] == '"' || s[pos + 1] == "'")) {
      _advance(1);
      _string(raw: true, start: pos - 1);
      return;
    }
    final start = pos;
    while (pos < s.length && (_isIdentStart(_c) || _isDigit(_c))) {
      pos++;
    }
    tokens.add(Token(Kind.ident, s.substring(start, pos), line));
  }

  void _number() {
    final start = pos;
    while (pos < s.length &&
        (_isDigit(_c) || RegExp(r'[A-Za-z_.]').hasMatch(_c))) {
      if (_c == '.' && !(pos + 1 < s.length && _isDigit(s[pos + 1]))) break;
      pos++;
    }
    tokens.add(Token(Kind.number, s.substring(start, pos), line));
  }

  void _string({required bool raw, int? start}) {
    final begin = start ?? pos;
    final startLine = line;
    final q = _c;
    final triple = _at('$q$q$q');
    final close = triple ? '$q$q$q' : q;
    _advance(close.length);
    final value = StringBuffer();
    var simple = true;
    final inner = <Token>[];
    while (pos < s.length && !_at(close)) {
      final c = _c;
      if (!raw && c == r'\') {
        value.write(pos + 1 < s.length ? s[pos + 1] : '');
        _advance(2);
      } else if (!raw && _at(r'${')) {
        simple = false;
        _advance(2);
        final saved = tokens.length;
        _code(stopAtBrace: true);
        inner.addAll(tokens.sublist(saved));
        tokens.removeRange(saved, tokens.length);
        _advance(1);
      } else if (!raw &&
          c == r'$' &&
          pos + 1 < s.length &&
          RegExp('[A-Za-z_]').hasMatch(s[pos + 1])) {
        simple = false;
        _advance(1);
        final from = pos;
        while (pos < s.length && RegExp('[A-Za-z0-9_]').hasMatch(_c)) {
          pos++;
        }
        inner.add(Token(Kind.ident, s.substring(from, pos), line));
      } else if (!triple && c == '\n') {
        break;
      } else {
        value.write(c);
        _advance(1);
      }
    }
    _advance(close.length);
    tokens
      ..add(
        Token(
          Kind.string,
          s.substring(begin, pos),
          startLine,
          value: simple ? value.toString() : null,
        ),
      )
      ..addAll(inner);
  }

  static bool _isIdentStart(String c) => RegExp(r'[A-Za-z_$]').hasMatch(c);
  static bool _isDigit(String c) => RegExp('[0-9]').hasMatch(c);
}

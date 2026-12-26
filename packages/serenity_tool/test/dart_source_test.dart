import 'package:serenity_tool/src/policy/dart_source.dart';
import 'package:serenity_tool/src/policy/policy.dart';
import 'package:test/test.dart';

List<String> texts(String code) => [
  for (final t in DartSource(code).tokens) t.toString(),
];

void main() {
  group('tokenizer', () {
    test('comments are not code, nested block comments end right', () {
      final s = DartSource('a /* x /* y */ DateTime.now() */ b // c\nd');
      expect(texts(s.text), ['a', 'b', 'd']);
      expect(s.comments.map((c) => c.line), [1, 1]);
      expect(DartSource('/* open').comments.single.text, '/* open');
    });

    test('strings: raw, triple, escapes, interpolation', () {
      final s = DartSource(
        "r'\\\$x' \"a\\\"b\" '''l1\nl2''' 'v=\$value \${f({1: 2})}' 'open\nx",
      );
      final strings = [
        for (final t in s.tokens)
          if (t.kind == Kind.string) t,
      ];
      expect(strings[0].value, r'\$x');
      expect(strings[1].value, 'a"b');
      expect(strings[2].value, 'l1\nl2');
      expect(strings[3].value, isNull);
      expect(strings[4].value, 'open');
      expect(texts(s.text), containsAllInOrder(['value', 'f', '(', '{', '1']));
      expect(s.tokens.last.line, 3);
      expect(DartSource(r"'\").tokens.single.value, '');
    });

    test('numbers, operators and identifiers', () {
      expect(texts('x = 1.5e3 + 0xFF; y?.z ?? w; 1.toString()'), [
        'x',
        '=',
        '1.5e3',
        '+',
        '0xFF',
        ';',
        'y',
        '?.',
        'z',
        '??',
        'w',
        ';',
        '1',
        '.',
        'toString',
        '(',
        ')',
      ]);
      final t = DartSource('a').tokens.single;
      expect(t.isIdent('a') && t.isIdent() && !t.isPunct('a'), isTrue);
    });

    test('closing brackets, also unbalanced', () {
      final s = DartSource('f(a, (b)) g(');
      expect(s.closing(1), 7);
      expect(s.closing(9), 9);
    });
  });

  group('declarations and directives', () {
    test('type names', () {
      final s = DartSource('''
class A {}
abstract base class B<T> {}
mixin C on A {}
mixin class D {}
enum E { x }
typedef F = void Function();
typedef void G(int x);
typedef H<T> = List<T>;
extension type I(int v) {}
extension type const J(int v) {}
extension K on A {}
class _Private {}
void f() { class_like(); }
typedef
''');
      expect(s.publicTypes, ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J']);
    });

    test('directives with configurations, prefixes and combinators', () {
      final s = DartSource('''
import 'a.dart' if (dart.library.io) 'b.dart' as p show X, Y hide Z;
export 'c.dart';
part 'd.dart';
part of 'e.dart';
void f() { import(); }
''');
      expect(
        [for (final d in s.directives) d.uri],
        ['a.dart', 'c.dart', 'd.dart'],
      );
      expect(s.directives.first.show, {'X', 'Y'});
      expect(s.directives.first.hide, {'Z'});
      expect(s.directives[1].show, isNull);
    });
  });

  test('layer table (PLATFORM §1)', () {
    const all = [
      'serenity_time',
      'serenity_text',
      'serenity_ui',
      'serenity_core',
      'serenity_permissions',
      'serenity_camera',
      'serenity_barcode',
      'serenity_test',
      'serenity_tool',
      'serenity_versions',
    ];
    Set<String> allowed(String p) => {
      for (final o in all)
        if (o != p && mayUse(p, o)) o,
    };
    expect(allowed('serenity_time'), isEmpty);
    expect(allowed('serenity_tool'), isEmpty);
    expect(allowed('serenity_ui'), {'serenity_time', 'serenity_text'});
    expect(allowed('serenity_core'), {
      'serenity_time',
      'serenity_text',
      'serenity_ui',
    });
    expect(allowed('serenity_permissions'), {
      'serenity_time',
      'serenity_text',
      'serenity_ui',
      'serenity_core',
    });
    expect(allowed('serenity_camera'), {
      'serenity_time',
      'serenity_text',
      'serenity_ui',
      'serenity_core',
      'serenity_permissions',
    });
    expect(allowed('serenity_test'), {
      'serenity_time',
      'serenity_text',
      'serenity_ui',
      'serenity_core',
      'serenity_permissions',
      'serenity_camera',
      'serenity_barcode',
    });
    expect(allowed('serenity_versions'), hasLength(all.length - 1));
  });
}

import 'package:serenity_time/serenity_time.dart';
import 'package:test/test.dart';

void main() {
  test('ok carries its value', () {
    const Result<int> r = Result.ok(3);
    expect((r as Ok<int>).value, 3);
    expect(r.toString(), 'Result<int>.ok(3)');
  });

  test('error carries its exception and stack trace', () {
    final trace = StackTrace.current;
    final Result<int> r = Result.error(const FormatException('bad'), trace);
    switch (r) {
      case Ok():
        fail('expected an error');
      case Error(:final error, :final stackTrace):
        expect(error, isA<FormatException>());
        expect(stackTrace, same(trace));
    }
    expect(r.toString(), startsWith('Result<int>.error('));
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_core/serenity_core.dart';

void main() {
  const a = PickedFile(
    path: '/tmp/work/1/a.jpg',
    name: 'Holiday.jpg',
    mime: 'image/jpeg',
    length: 1200,
  );

  test('value equality', () {
    // Built from a's fields at run time, so the constructor runs under coverage.
    final same = PickedFile(
      path: a.path,
      name: a.name,
      mime: a.mime,
      length: a.length,
    );
    expect(a, same);
    expect(a.hashCode, same.hashCode);
    for (final other in const [
      PickedFile(
        path: '/x',
        name: 'Holiday.jpg',
        mime: 'image/jpeg',
        length: 1200,
      ),
      PickedFile(
        path: '/tmp/work/1/a.jpg',
        name: 'b',
        mime: 'image/jpeg',
        length: 1200,
      ),
      PickedFile(
        path: '/tmp/work/1/a.jpg',
        name: 'Holiday.jpg',
        mime: 'image/png',
        length: 1200,
      ),
      PickedFile(
        path: '/tmp/work/1/a.jpg',
        name: 'Holiday.jpg',
        mime: 'image/jpeg',
        length: 1,
      ),
    ]) {
      expect(a, isNot(other));
    }
  });

  test('toString keeps the name and path out of logs', () {
    expect(a.toString(), 'PickedFile(image/jpeg, 1200 bytes)');
  });
}

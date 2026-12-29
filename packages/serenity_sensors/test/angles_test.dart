import 'package:flutter_test/flutter_test.dart';
import 'package:serenity_sensors/src/angles.dart';

void main() {
  test('wrap360 lands in [0, 360), never on 360 or -0.0', () {
    expect(wrap360(0), 0);
    expect(wrap360(360), 0);
    expect(wrap360(-1), 359);
    expect(wrap360(721.5), 1.5);
    expect(wrap360(-1e-15), 0);
    expect(wrap360(-0.0).isNegative, isFalse);
  });

  test('shortestTurn takes the short way round', () {
    expect(shortestTurn(359, 1), 2);
    expect(shortestTurn(1, 359), -2);
    expect(shortestTurn(0, 180), -180);
    expect(shortestTurn(90, 90), 0);
  });
}

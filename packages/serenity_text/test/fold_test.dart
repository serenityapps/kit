import 'package:serenity_text/serenity_text.dart';
import 'package:test/test.dart';

void main() {
  final cases = <(String, String)>[
    ('', ''),
    ('Inch', 'inch'),
    ('Polegada', 'polegada'),
    ('Xícara', 'xicara'),
    ('AÇÃO', 'acao'),
    ('Pé cúbico', 'pe cubico'),
    ('Ñandú', 'nandu'),
    ('Kilómetro por hora', 'kilometro por hora'),
    ('Größe', 'grosse'),
    ('Æsir Œuvre', 'aesir oeuvre'),
    ('Þór', 'thor'),
    ('Ørsted', 'orsted'),
    ('Łódź', 'lodz'),
    ('Đà Nẵng', 'da nang'),
    ('Tiếng Việt', 'tieng viet'),
    ('Ðað', 'dad'),
    ('Ħal', 'hal'),
    ('ŧ', 't'),
    ('İstanbul', 'istanbul'),
    ('ıspanak', 'ispanak'),
    // Decomposed input: e + combining acute.
    ('Cafe\u0301', 'cafe'),
    ('  pound \t per\n square   inch  ', 'pound per square inch'),
    ('a\u00a0b\u2009c\u3000d', 'a b c d'),
    ('km/h', 'km/h'),
    ('Ωμέγα', 'ωμέγα'),
    ('日本', '日本'),
    ('😀 Smile', '😀 smile'),
  ];
  for (final (input, folded) in cases) {
    test('"$input" → "$folded"', () => expect(foldForSearch(input), folded));
  }

  test('folding is idempotent', () {
    for (final (input, _) in cases) {
      expect(foldForSearch(foldForSearch(input)), foldForSearch(input));
    }
  });
}

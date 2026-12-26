/// [s] ready for matching: lowercase, Latin diacritics removed, whitespace
/// trimmed and collapsed to single spaces.
///
/// Table-driven (no Unicode normalization library): precomposed Latin letters
/// in Latin-1, Latin Extended-A/B and Latin Extended Additional fold to their
/// base letter ("Ação" → "acao", "Ñandú" → "nandu", "Tiếng" → "tieng");
/// ß, æ, œ, þ, ø, đ, ð, ħ, ł, ı and ŧ fold to their usual ASCII spelling; and
/// combining marks (U+0300 to U+036F) are dropped, so decomposed input folds
/// the same way. Other scripts pass through lowercased.
String foldForSearch(String s) {
  final out = StringBuffer();
  var space = false;
  for (final c in s.toLowerCase().runes) {
    if (c >= 0x300 && c <= 0x36F) continue;
    if (_isSpace(c)) {
      space = out.isNotEmpty;
      continue;
    }
    if (space) {
      out.write(' ');
      space = false;
    }
    final at = c <= 0xFFFF ? _from.indexOf(String.fromCharCode(c)) : -1;
    if (at >= 0) {
      out.write(_to[at]);
    } else {
      out.write(_special[c] ?? String.fromCharCode(c));
    }
  }
  return out.toString();
}

bool _isSpace(int c) =>
    c == 0x20 ||
    (c >= 0x09 && c <= 0x0D) ||
    c == 0x85 ||
    c == 0xA0 ||
    c == 0x1680 ||
    (c >= 0x2000 && c <= 0x200A) ||
    c == 0x2028 ||
    c == 0x2029 ||
    c == 0x202F ||
    c == 0x205F ||
    c == 0x3000;

/// Lowercase precomposed Latin letters whose canonical decomposition starts
/// with an ASCII letter; [_to] holds that letter at the same index. Generated
/// from Unicode data (NFD) for U+00C0–U+024F and U+1E00–U+1EFF.
const _from =
    'àáâãäåçèéêëìíîïñòóôõöùúûüýÿāăąćĉċčďēĕėęěĝğġģĥĩīĭįĵķĺļľńņňōŏő'
    'ŕŗřśŝşšţťũūŭůűųŵŷźżžơưǎǐǒǔǖǘǚǜǟǡǧǩǫǭǰǵǹǻȁȃȅȇȉȋȍȏȑȓȕȗșțȟȧȩȫȭȯ'
    'ȱȳḁḃḅḇḉḋḍḏḑḓḕḗḙḛḝḟḡḣḥḧḩḫḭḯḱḳḵḷḹḻḽḿṁṃṅṇṉṋṍṏṑṓṕṗṙṛṝṟṡṣṥṧṩṫṭṯṱṳ'
    'ṵṷṹṻṽṿẁẃẅẇẉẋẍẏẑẓẕẖẗẘẙạảấầẩẫậắằẳẵặẹẻẽếềểễệỉịọỏốồổỗộớờởỡợụủứừử'
    'ữựỳỵỷỹ';

const _to =
    'aaaaaaceeeeiiiinooooouuuuyyaaaccccdeeeeegggghiiiijklllnnnooo'
    'rrrssssttuuuuuuwyzzzouaiouuuuuaagkoojgnaaaeeiioorruusthaeooo'
    'oyabbbcdddddeeeeefghhhhhiikkkllllmmmnnnnoooopprrrrsssssttttu'
    'uuuuvvwwwwwxxyzzzhtwyaaaaaaaaaaaaeeeeeeeeiioooooooooooouuuuu'
    'uuyyyy';

const _special = <int, String>{
  0xDF: 'ss', // ß
  0xE6: 'ae', // æ
  0x153: 'oe', // œ
  0xFE: 'th', // þ
  0xF8: 'o', // ø
  0x111: 'd', // đ
  0xF0: 'd', // ð
  0x127: 'h', // ħ
  0x142: 'l', // ł
  0x131: 'i', // ı
  0x167: 't', // ŧ
};

/// Longest name in characters.
const int maxNameLength = 120;

final _spaces = RegExp(r'\s+');

/// The form in which names are stored (F-06).
String normalizeName(String name) => name.trim().replaceAll(_spaces, ' ');

/// Whether a normalized [name] is short enough.
bool isNameTooLong(String name) => name.runes.length > maxNameLength;

/// Lower case Latin letters with accents or umlaut dots, by the letter without
/// them, as decomposed by Unicode.
const _accented = {
  'a': 'àáâãäåāăąǎǟǡǻȁȃȧḁạảấầẩẫậắằẳẵặ',
  'b': 'ḃḅḇ',
  'c': 'çćĉċčḉ',
  'd': 'ďḋḍḏḑḓ',
  'e': 'èéêëēĕėęěȅȇȩḕḗḙḛḝẹẻẽếềểễệ',
  'f': 'ḟ',
  'g': 'ĝğġģǧǵḡ',
  'h': 'ĥȟḣḥḧḩḫẖ',
  'i': 'ìíîïĩīĭįǐȉȋḭḯỉị',
  'j': 'ĵǰ',
  'k': 'ķǩḱḳḵ',
  'l': 'ĺļľḷḹḻḽ',
  'm': 'ḿṁṃ',
  'n': 'ñńņňǹṅṇṉṋ',
  'o': 'òóôõöōŏőơǒǫǭȍȏȫȭȯȱṍṏṑṓọỏốồổỗộớờởỡợ',
  'p': 'ṕṗ',
  'r': 'ŕŗřȑȓṙṛṝṟ',
  's': 'śŝşšșṡṣṥṧṩ',
  't': 'ţťțṫṭṯṱẗ',
  'u': 'ùúûüũūŭůűųưǔǖǘǚǜȕȗṳṵṷṹṻụủứừửữự',
  'v': 'ṽṿ',
  'w': 'ŵẁẃẅẇẉẘ',
  'x': 'ẋẍ',
  'y': 'ýÿŷȳẏẙỳỵỷỹ',
  'z': 'źżžẑẓẕ',
  'æ': 'ǣǽ',
  'ø': 'ǿ',
  'ſ': 'ẛ',
  'ʒ': 'ǯ',
};
final Map<String, String> _folded = {
  for (final MapEntry(key: letter, value: variants) in _accented.entries)
    for (final variant in variants.split('')) variant: letter,
  'ß': 'ss',
};
final _toFold = RegExp('[${_folded.keys.join()}]');

/// Accents that follow their letter as characters of their own.
final _combining = RegExp(r'(\p{Script=Latin})\p{Mn}+', unicode: true);

/// The form in which names are searched and sorted (B-30): lower case, Latin
/// letters without accents and umlaut dots. Stored values need a migration
/// when this changes.
String searchTextOf(String name) =>
    normalizeName(name)
        .toLowerCase()
        .replaceAllMapped(_toFold, (match) => _folded[match[0]]!)
        .replaceAllMapped(_combining, (match) => match[1]!);

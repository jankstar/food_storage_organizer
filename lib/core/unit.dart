/// Units of a quantity. Codes of newer versions are kept as text.
enum Unit {
  piece,
  l,
  ml,
  kg,
  g,
  bottle,
  can,
  jar,
  bag,
  net;

  /// Stored and transmitted.
  String get code => name;

  /// What a package of a new product holds unless changed, in thousandths of
  /// this unit (B-32). Null for no suggestion.
  int? get defaultPackageQuantity => switch (this) {
    piece || kg || bottle || can || jar || bag || net => 1000,
    l || ml || g => null,
  };

  /// Null if this version does not know [code].
  static Unit? tryParse(String? code) => values.asNameMap()[code];
}

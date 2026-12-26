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
  box,
  net;

  /// Stored and transmitted.
  String get code => name;

  /// What a package of a new product holds unless changed, in thousandths of
  /// this unit (B-32). Null for no suggestion.
  int? get defaultPackageQuantity => switch (this) {
    piece || kg || bottle || can || jar || bag || box || net => 1000,
    l || ml || g => null,
  };

  /// Null if this version does not know [code].
  static Unit? tryParse(String? code) => values.asNameMap()[code];
}

/// Base unit and factor of units that can be converted (F-20).
const _measures = {
  Unit.g: (Unit.g, 1),
  Unit.kg: (Unit.g, 1000),
  Unit.ml: (Unit.ml, 1),
  Unit.l: (Unit.ml, 1000),
};

/// Whether [code] is a weight or a volume and no package or piece.
bool isMeasure(String code) => _measures.containsKey(Unit.tryParse(code));

/// [quantity] in another unit, or null if the units do not fit together or the
/// result is no whole number of thousandths (F-02).
int? convertQuantity(int quantity, {required String from, required String to}) {
  if (from == to) return quantity;
  final source = _measures[Unit.tryParse(from)];
  final target = _measures[Unit.tryParse(to)];
  if (source == null || target == null || source.$1 != target.$1) return null;
  final amount = quantity * source.$2;
  return amount % target.$2 == 0 ? amount ~/ target.$2 : null;
}

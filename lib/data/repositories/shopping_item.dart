import 'package:drift/drift.dart';

import '../../core/names.dart';
import '../../core/unit.dart';
import '../db/app_database.dart';

/// Longest note in characters.
const int maxNoteLength = 500;

/// Bought entries are [done] for good and not shown any more (F-21).
enum ShoppingStatus {
  open('open'),
  inCart('in_cart'),
  done('done');

  const ShoppingStatus(this.code);

  /// Stored and transmitted.
  final String code;
}

/// Whether an entry is shown, either open or in the cart.
Expression<bool> isOnList($ShoppingItemsTable i) =>
    i.deleted.not() &
    i.status.isIn([ShoppingStatus.open.code, ShoppingStatus.inCart.code]);

/// An entry as shown on the shopping list. Name and category always come from
/// the product, if there is one (F-26).
class ShoppingEntry {
  ShoppingEntry(ShoppingItemRow item, ProductRow? product)
    : id = item.id,
      productId = item.productId,
      hasProduct = product != null,
      name = item.productId == null ? item.itemText ?? '' : product?.name,
      category = product?.category,
      imageUrl = product?.imageUrl,
      quantity = item.quantity,
      unit = item.unit,
      note = item.note,
      isInCart = item.status == ShoppingStatus.inCart.code,
      addedAt = item.addedAt,
      step = stepOf(item, product),
      package = _packageOf(item, product);

  final String id;

  /// Null for a simple entry.
  final String? productId;

  /// False for a simple entry, or if the product is not known on this device.
  final bool hasProduct;

  /// Null if the product is not known on this device.
  final String? name;

  /// Code, possibly unknown to this version.
  final String? category;
  final String? imageUrl;
  final int quantity;
  final String unit;
  final String? note;
  final bool isInCart;

  /// Milliseconds since 1970, UTC.
  final int addedAt;

  /// Change of the quantity by plus and minus (F-24).
  final int step;

  /// What one package holds, as set at the product. Null if there is nothing
  /// to add to the quantity (B-26).
  final ({int quantity, String unit})? package;

  late final String sortName = searchTextOf(name ?? '');
  late final String _searchNote = searchTextOf(note ?? '');

  /// Whether name or note contain [text], which comes from [searchTextOf]
  /// (B-27).
  bool matches(String text) =>
      sortName.contains(text) || _searchNote.contains(text);

  bool get canDecrease => quantity - step >= step;

  /// Quantity a product is added with (F-23), in its unit.
  static int defaultQuantityOf(ProductRow product) {
    if (product.unit != Unit.g.code && product.unit != Unit.ml.code) {
      return _simpleStep(product.unit);
    }
    final (quantity, unit) = (product.packageQuantity, product.packageUnit);
    final package = quantity == null || unit == null
        ? null
        : convertQuantity(quantity, from: unit, to: product.unit);
    return package != null && package > 0 ? package : _simpleStep(product.unit);
  }

  static int stepOf(ShoppingItemRow item, ProductRow? product) {
    if (product != null) {
      final step = convertQuantity(
        defaultQuantityOf(product),
        from: product.unit,
        to: item.unit,
      );
      if (step != null) return step;
    }
    return _simpleStep(item.unit);
  }

  static ({int quantity, String unit})? _packageOf(
    ShoppingItemRow item,
    ProductRow? product,
  ) {
    final (quantity, unit) = (product?.packageQuantity, product?.packageUnit);
    if (quantity == null ||
        quantity == 0 ||
        unit == null ||
        unit == item.unit ||
        item.unit != product?.unit ||
        isMeasure(item.unit)) {
      return null;
    }
    return (quantity: quantity, unit: unit);
  }

  static int _simpleStep(String unit) =>
      unit == Unit.g.code || unit == Unit.ml.code ? 100000 : 1000;
}

/// What can be edited in the details of an entry (B-16).
class ShoppingDraft {
  const ShoppingDraft({
    required this.quantity,
    required this.unit,
    this.text,
    this.note,
  });

  ShoppingDraft.of(ShoppingEntry entry)
    : text = entry.productId == null ? entry.name : null,
      quantity = entry.quantity,
      unit = entry.unit,
      note = entry.note;

  /// Null for an entry with a product.
  final String? text;
  final int quantity;
  final String unit;
  final String? note;
}

/// What was added, to take it back.
class ItemAddition {
  const ItemAddition({
    required this.itemId,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.isNew,
    required this.total,
    required this.totalUnit,
  });

  final String itemId;
  final String name;

  /// The added amount.
  final int quantity;
  final String unit;

  /// False if the quantity of an existing entry was increased (F-20).
  final bool isNew;

  /// Quantity of the entry after that.
  final int total;
  final String totalUnit;
}

/// Entries that were completed together, to take it back.
class ShoppingCompletion {
  const ShoppingCompletion(this.itemIds, this.completedAt);

  final List<String> itemIds;
  final int completedAt;
}

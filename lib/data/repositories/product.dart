import '../../core/unit.dart';

/// A product as shown in lists.
class ProductEntry {
  const ProductEntry({
    required this.id,
    required this.name,
    this.category,
    this.imageUrl,
    this.isDeleted = false,
  });

  final String id;
  final String name;

  /// Code, possibly unknown to this version.
  final String? category;

  /// Picture from Open Food Facts.
  final String? imageUrl;

  /// False for a deleted product that is still in use (F-14).
  final bool isDeleted;
}

/// Everything about a product that can be edited.
class ProductDraft {
  const ProductDraft({
    this.name = '',
    this.category,
    this.unit = 'piece',
    this.packageQuantity,
    this.packageUnit,
    this.imageUrl,
    this.minStock,
    this.maxStock,
    this.isStocked = true,
    this.defaultLocationId,
    this.eans = const {},
  });

  final String name;

  /// Codes, possibly unknown to this version. See [Unit].
  final String? category;
  final String unit;

  /// Quantities in thousandths. A package quantity needs a unit, but the
  /// unit may stand alone.
  final int? packageQuantity;
  final String? packageUnit;

  /// Picture from Open Food Facts, not edited by hand (B-32).
  final String? imageUrl;
  final int? minStock;
  final int? maxStock;

  /// Whether the product is put into storage at all.
  final bool isStocked;
  final String? defaultLocationId;

  /// In the form of `parseEan`.
  final Set<String> eans;
}

/// What the list of products shows.
class ProductFilter {
  const ProductFilter({this.text = '', this.category, this.isDeleted = false});

  /// Stands for all categories this version does not know.
  static const unknownCategories = '?';

  /// Stands for products without a category.
  static const noCategory = '-';

  /// Part of the name or of an EAN.
  final String text;

  /// Code, [unknownCategories], [noCategory] or null for all products.
  final String? category;
  final bool isDeleted;
}

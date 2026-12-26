import '../../core/category.dart';
import '../../core/shopping_sort.dart';
import '../../data/repositories/shopping_item.dart';

enum SectionKind {
  category,

  /// Categories this version does not know.
  unknownCategory,

  /// Simple entries and products without category.
  noCategory,

  /// Open entries without heading.
  plain,
  cart,
}

class ShoppingSection {
  const ShoppingSection(this.kind, this.entries, {this.category});

  final SectionKind kind;
  final List<ShoppingEntry> entries;

  /// Only for [SectionKind.category].
  final ProductCategory? category;
}

/// Sections of the shopping list from top to bottom, none of them empty
/// (B-11, B-12).
List<ShoppingSection> sectionsOf(
  List<ShoppingEntry> entries,
  ShoppingSort sort,
) {
  final open = [
    for (final entry in entries)
      if (!entry.isInCart) entry,
  ]..sort(sort == ShoppingSort.recent ? _byTime : _byName);
  final cart = [
    for (final entry in entries)
      if (entry.isInCart) entry,
  ]..sort(_byName);
  return [
    if (sort == ShoppingSort.category)
      ..._byCategory(open)
    else if (open.isNotEmpty)
      ShoppingSection(SectionKind.plain, open),
    if (cart.isNotEmpty) ShoppingSection(SectionKind.cart, cart),
  ];
}

List<ShoppingSection> _byCategory(List<ShoppingEntry> open) {
  final known = <ProductCategory, List<ShoppingEntry>>{};
  final (other, none) = (<ShoppingEntry>[], <ShoppingEntry>[]);
  for (final entry in open) {
    if (entry.category == null) {
      none.add(entry);
    } else if (ProductCategory.tryParse(entry.category) case final category?) {
      (known[category] ??= []).add(entry);
    } else {
      other.add(entry);
    }
  }
  return [
    for (final category in ProductCategory.values)
      if (known[category] case final entries?)
        ShoppingSection(SectionKind.category, entries, category: category),
    if (other.isNotEmpty) ShoppingSection(SectionKind.unknownCategory, other),
    if (none.isNotEmpty) ShoppingSection(SectionKind.noCategory, none),
  ];
}

int _byName(ShoppingEntry a, ShoppingEntry b) {
  final result = a.sortName.compareTo(b.sortName);
  return result != 0 ? result : _byTime(b, a);
}

/// Latest first.
int _byTime(ShoppingEntry a, ShoppingEntry b) {
  final result = b.addedAt.compareTo(a.addedAt);
  return result != 0 ? result : b.id.compareTo(a.id);
}

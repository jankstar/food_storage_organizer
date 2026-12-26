import 'package:drift/drift.dart';
import 'package:food_storage_organizer/data/repositories/product_usage.dart';

/// Reports the products in [places] as used.
class FakeProductUsage implements ProductUsage {
  final Map<String, Set<ProductUsePlace>> places = {};

  @override
  Future<Set<ProductUsePlace>> placesOf(String productId) async =>
      places[productId] ?? const {};

  @override
  Expression<bool> isUsed(Expression<String> productId) =>
      productId.isIn(places.keys);
}

import 'package:drift/drift.dart';
import 'package:food_storage_organizer/data/repositories/product_usage.dart';

/// Reports the products in [places] as used, besides those of [_real].
class FakeProductUsage implements ProductUsage {
  FakeProductUsage([this._real]);

  final ProductUsage? _real;
  final Map<String, Set<ProductUsePlace>> places = {};

  @override
  Future<Set<ProductUsePlace>> placesOf(String productId) async => {
    ...?places[productId],
    ...?await _real?.placesOf(productId),
  };

  @override
  Expression<bool> isUsed(Expression<String> productId) {
    final isInPlaces = productId.isIn(places.keys);
    final real = _real?.isUsed(productId);
    return real == null ? isInPlaces : isInPlaces | real;
  }
}

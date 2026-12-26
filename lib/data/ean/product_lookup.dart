/// Looks up products on the internet. Only the EAN is transmitted (F-91).
abstract interface class ProductLookup {
  /// Never throws. The request ends early when [cancelled] completes.
  Future<LookupResult> byEan(String ean, {Future<void>? cancelled});
}

sealed class LookupResult {
  const LookupResult();
}

class LookupFound extends LookupResult {
  const LookupFound(this.suggestion);

  final ProductSuggestion suggestion;
}

/// The service said that it does not know the EAN (F-97).
class LookupUnknown extends LookupResult {
  const LookupUnknown();
}

/// No connection to the internet.
class LookupOffline extends LookupResult {
  const LookupOffline();
}

class LookupTimeout extends LookupResult {
  const LookupTimeout();
}

/// The service is overloaded (F-96).
class LookupBusy extends LookupResult {
  const LookupBusy();
}

/// Any other failure, such as an answer that makes no sense.
class LookupFailed extends LookupResult {
  const LookupFailed();
}

/// Data of volunteers, to be checked by the user (F-94).
class ProductSuggestion {
  const ProductSuggestion({
    this.name,
    this.packageQuantity,
    this.packageUnit,
    this.imageUrl,
    this.sourceUrl,
  });

  final String? name;

  /// In thousandths of [packageUnit]. Both are set, or none.
  final int? packageQuantity;
  final String? packageUnit;
  final String? imageUrl;

  /// Page of the product at the service (B-43).
  final Uri? sourceUrl;
}

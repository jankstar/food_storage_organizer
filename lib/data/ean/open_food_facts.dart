import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../core/ean.dart';
import '../../core/names.dart';
import '../../core/quantity.dart';
import '../../core/unit.dart';
import '../http/https_fetcher.dart';
import 'product_lookup.dart';

/// Domains of Open Food Facts and its sister databases, by product type.
const _domains = {
  'food': 'openfoodfacts.org',
  'beauty': 'openbeautyfacts.org',
  'product': 'openproductsfacts.org',
  'petfood': 'openpetfoodfacts.org',
};

bool _isOwnHost(String host) => _domains.values.any(
  (domain) => host == domain || host.endsWith('.$domain'),
);

/// Page of the product an image of Open Food Facts belongs to, or null for
/// other images. The path contains the EAN in groups of digits.
Uri? openFoodFactsPageOf(String? imageUrl) {
  final url = Uri.tryParse(imageUrl ?? '');
  if (url == null || !_isOwnHost(url.host)) return null;
  final domain = _domains.values.firstWhere(url.host.endsWith);
  final digits = url.pathSegments
      .where((segment) => RegExp(r'^\d+$').hasMatch(segment))
      .join();
  final ean = parseEan(digits).value;
  return Uri.https('world.$domain', ean == null ? '/' : '/product/$ean');
}

/// Version 3 of the interface of Open Food Facts (A-34).
class OpenFoodFactsLookup implements ProductLookup {
  const OpenFoodFactsLookup({this._fetcher = const HttpsFetcher()});

  static const _timeout = Duration(seconds: 5);

  /// A real answer has less than 1 KB.
  static const _maxBytes = 256 * 1024;

  static const _fields = [
    'code',
    'product_type',
    'product_name_de',
    'product_name',
    'generic_name_de',
    'generic_name',
    'brands',
    'product_quantity',
    'product_quantity_unit',
    'image_front_url',
  ];

  final HttpsFetcher _fetcher;

  @override
  Future<LookupResult> byEan(String ean, {Future<void>? cancelled}) async {
    if (parseEan(ean).value != ean) return const LookupFailed();
    // For a product of a sister database, the service redirects there.
    final url = Uri.https('world.openfoodfacts.org', '/api/v3/product/$ean', {
      'product_type': 'all',
      'fields': _fields.join(','),
    });
    try {
      final body = await _fetcher.get(
        url,
        maxBytes: _maxBytes,
        timeout: _timeout,
        accept: 'application/json',
        cancelled: cancelled,
        isAllowed: (url) => _isOwnHost(url.host),
      );
      return switch (body.statusCode) {
        HttpStatus.tooManyRequests ||
        HttpStatus.serviceUnavailable => const LookupBusy(),
        HttpStatus.ok ||
        HttpStatus.notFound => _read(ean, utf8.decode(body.bytes)),
        _ => const LookupFailed(),
      };
    } on TimeoutException {
      return const LookupTimeout();
    } on SocketException {
      return const LookupOffline();
    } catch (_) {
      return const LookupFailed();
    }
  }

  static LookupResult _read(String ean, String text) {
    final json = jsonDecode(text);
    if (json is! Map<String, Object?>) return const LookupFailed();
    final result = json['result'];
    final product = json['product'];
    return switch (result is Map ? result['id'] : null) {
      'product_not_found' => const LookupUnknown(),
      'product_found' when product is Map<String, Object?> => LookupFound(
        suggestionOf(ean, product),
      ),
      _ => const LookupFailed(),
    };
  }

  /// Reads what can be used and skips the rest (F-92).
  static ProductSuggestion suggestionOf(
    String ean,
    Map<String, Object?> product,
  ) {
    final package = _packageOf(
      product['product_quantity'],
      product['product_quantity_unit'],
    );
    final domain = _domains[product['product_type']] ?? _domains['food'];
    return ProductSuggestion(
      name: _nameOf(product),
      packageQuantity: package?.quantity,
      packageUnit: package?.unit.code,
      imageUrl: _imageUrlOf(product['image_front_url']),
      sourceUrl: Uri.https('world.$domain', '/product/$ean'),
    );
  }

  static String _text(Object? value) =>
      value is String ? normalizeName(value) : '';

  static String? _nameOf(Map<String, Object?> product) {
    final name = [
      for (final field in const [
        'product_name_de',
        'product_name',
        'generic_name_de',
        'generic_name',
      ])
        _text(product[field]),
    ].firstWhere((name) => name.isNotEmpty, orElse: () => '');
    // Often several spellings and the manufacturer, the brand itself first.
    final brands = [
      for (final brand in _text(product['brands']).split(','))
        if (brand.trim().isNotEmpty) brand.trim(),
    ];
    final words = _words(name);
    final isNamed = brands.any((brand) => words.contains(_words(brand)));
    final full = [
      if (brands.isNotEmpty && !isNamed) brands.first,
      if (name.isNotEmpty) name,
    ].join(' ');
    if (full.isEmpty) return null;
    return isNameTooLong(full)
        ? normalizeName(String.fromCharCodes(full.runes.take(maxNameLength)))
        : full;
  }

  /// Words between single spaces, so that only whole words match.
  static String _words(String text) {
    final words = searchTextOf(text)
        .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
        .trim();
    return ' $words ';
  }

  static ({int quantity, Unit unit})? _packageOf(Object? value, Object? unit) {
    if (value is! num && value is! String || unit is! String) return null;
    // Numbers have a dot.
    final quantity = parseQuantity('$value', 'en').value;
    if (quantity == null || quantity == 0) return null;
    return switch (unit.trim().toLowerCase()) {
      'g' => (quantity: quantity, unit: Unit.g),
      'kg' => (quantity: quantity, unit: Unit.kg),
      'ml' => (quantity: quantity, unit: Unit.ml),
      'l' => (quantity: quantity, unit: Unit.l),
      'cl' when quantity * 10 <= maxQuantity => (
        quantity: quantity * 10,
        unit: Unit.ml,
      ),
      _ => null,
    };
  }

  static String? _imageUrlOf(Object? value) {
    if (value is! String || value.length > 2000) return null;
    final url = Uri.tryParse(value);
    return url != null && url.isScheme('https') && url.host.isNotEmpty
        ? value
        : null;
  }
}

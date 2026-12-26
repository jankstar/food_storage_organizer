import 'package:drift/drift.dart';

import '../../core/category.dart';
import '../../core/ean.dart';
import '../../core/names.dart';
import '../../core/uuid.dart';
import '../db/app_database.dart';
import '../db/change_log.dart';
import '../db/raw_columns.dart';
import 'product.dart';
import 'product_usage.dart';

/// There already is a product with this name (F-12).
class ProductNameExistsException implements Exception {
  const ProductNameExistsException(this.existing);

  final ProductEntry existing;
}

/// Only a deleted product has this name (F-12).
class ProductNameDeletedException implements Exception {
  const ProductNameDeletedException(this.deleted);

  /// The one deleted last.
  final ProductEntry deleted;
}

/// The EAN belongs to another product (F-11).
class EanTakenException implements Exception {
  const EanTakenException(this.ean, this.owner);

  final String ean;
  final ProductEntry owner;
}

/// The product cannot be deleted (F-13).
class ProductInUseException implements Exception {
  const ProductInUseException(this.places);

  final Set<ProductUsePlace> places;
}

/// The user agreed to take [ean] away from the product [ownerId].
typedef EanMove = ({String ean, String ownerId});

/// Reads and writes products and their EANs.
class ProductRepository {
  ProductRepository(this._database, this._log, {required this._usage});

  static const _productType = 'product';
  static const _eanType = 'product_ean';

  final AppDatabase _database;
  final ChangeLog _log;
  final ProductUsage _usage;

  /// Products that match [filter], by name. With a [limit], names that start
  /// with the text come first.
  Stream<List<ProductEntry>> watch(ProductFilter filter, {int? limit}) {
    final products = _database.products;
    final text = searchTextOf(filter.text);
    final query = _database.select(products)
      ..where((p) => _isDeleted(p).equals(filter.isDeleted))
      ..orderBy([
        if (limit != null && text.isNotEmpty)
          (p) => OrderingTerm.desc(_position(p.searchText, text).equals(1)),
        (p) => OrderingTerm.asc(p.searchText),
        (p) => OrderingTerm.asc(p.name),
        (p) => OrderingTerm.asc(p.id),
      ]);
    switch (filter.category) {
      case null:
        break;
      case ProductFilter.unknownCategories:
        query.where(
          (p) =>
              p.category.isNotNull() &
              p.category.isNotIn([
                for (final category in ProductCategory.values) category.code,
              ]),
        );
      case ProductFilter.noCategory:
        query.where((p) => p.category.isNull());
      case final category:
        query.where((p) => p.category.equals(category));
    }
    if (text.isNotEmpty) {
      final digits = text.replaceAll(' ', '');
      query.where((p) {
        final inName = _contains(p.searchText, text);
        if (!RegExp(r'^\d+$').hasMatch(digits)) return inName;
        final eans = _database.productEans;
        return inName |
            existsQuery(
              _database.select(eans)..where(
                (e) =>
                    e.productId.equalsExp(p.id) &
                    e.deleted.not() &
                    _contains(e.ean, digits),
              ),
            );
      });
    }
    if (limit != null) query.limit(limit);
    return query.map((row) => _entry(row, filter.isDeleted)).watch();
  }

  /// The stored values, or null if there is no such product.
  Future<ProductDraft?> load(String id) => _database.transaction(() async {
    final row = await _row(id);
    if (row == null) return null;
    final eans =
        await (_database.select(_database.productEans)
              ..where((e) => e.productId.equals(id) & e.deleted.not())
              ..orderBy([(e) => OrderingTerm.asc(e.ean)]))
            .map((e) => e.ean)
            .get();
    return ProductDraft(
      name: row.name,
      category: row.category,
      unit: row.unit,
      packageQuantity: row.packageQuantity,
      packageUnit: row.packageUnit,
      imageUrl: row.imageUrl,
      minStock: row.minStock,
      maxStock: row.maxStock,
      isStocked: row.stocked,
      defaultLocationId: row.defaultLocationId,
      eans: eans.toSet(),
    );
  });

  /// The product [ean] belongs to. Deleted products do not count (F-15).
  Future<ProductEntry?> ownerOf(String ean) async {
    final owner = await findByEan(ean);
    return owner == null || owner.isDeleted ? null : owner;
  }

  /// The product [ean] is assigned to, deleted or not (F-98).
  Future<ProductEntry?> findByEan(String ean) async {
    final row = await _eanRow(ean);
    return row == null || row.deleted ? null : find(row.productId);
  }

  /// Addresses of all pictures. Deleted products count, because they can be
  /// restored.
  Future<Set<String>> imageUrls() async {
    final url = _database.products.imageUrl;
    final query = _database.selectOnly(_database.products, distinct: true)
      ..addColumns([url])
      ..where(url.isNotNull());
    return (await query.map((row) => row.read(url)!).get()).toSet();
  }

  /// Creates a product and returns its id.
  ///
  /// Throws [ProductNameExistsException] or [ProductNameDeletedException]
  /// unless [allowSameName] is set, and [EanTakenException] for EANs of other products that are not in [moves].
  Future<String> create(
    ProductDraft draft, {
    bool allowSameName = false,
    Set<EanMove> moves = const {},
  }) => _log.write((record) async {
    final fields = _fieldsOf(draft);
    final name = fields['name']! as String;
    if (!allowSameName) {
      final existing = await findByName(name);
      if (existing != null) throw ProductNameExistsException(existing);
      final deleted = await _findDeletedByName(name);
      if (deleted != null) throw ProductNameDeletedException(deleted);
    }
    final id = generateUuid();
    await _database
        .into(_database.products)
        .insert(
          rawColumns({...fields, 'id': id, 'search_text': searchTextOf(name)}),
        );
    // A missing field has its default: null, or false for `deleted`.
    record(
      type: _productType,
      objectId: id,
      fields: {
        for (final MapEntry(:key, :value) in fields.entries) key: ?value,
      },
    );
    await _addEans(record, id, draft.eans, moves);
    return id;
  });

  /// Stores what the user has changed from [original] to [draft]. Other
  /// changes made in the meantime stay (S-60).
  ///
  /// Throws [ProductNameExistsException] if the new name belongs to another
  /// product, unless [allowSameName] is set, and [EanTakenException] for EANs
  /// of other products that are not in [moves].
  Future<void> update(
    String id, {
    required ProductDraft original,
    required ProductDraft draft,
    bool allowSameName = false,
    Set<EanMove> moves = const {},
  }) => _log.write((record) async {
    final row = await _row(id);
    if (row == null) throw StateError('Unknown product');
    final before = _rawFieldsOf(original);
    final stored = _rawFieldsOfRow(row);
    final changed = {
      for (final MapEntry(:key, :value) in _fieldsOf(draft).entries)
        if (value != before[key] && value != stored[key]) key: value,
    };
    final name = changed['name'] as String?;
    // Another case is still the same name.
    if (name != null &&
        !allowSameName &&
        name.toLowerCase() != original.name.toLowerCase()) {
      final existing = await findByName(name, exceptId: id);
      if (existing != null) throw ProductNameExistsException(existing);
    }
    if (changed.isNotEmpty) await _updateProduct(record, id, changed);
    for (final ean in original.eans.difference(draft.eans)) {
      final row = await _eanRow(ean);
      // It may belong to another product by now.
      if (row == null || row.deleted || row.productId != id) continue;
      await _updateEan(record, ean, {'deleted': true});
    }
    await _addEans(record, id, draft.eans.difference(original.eans), moves);
  });

  /// Throws [ProductInUseException] if the product is in use.
  Future<void> delete(String id) => _log.write((record) async {
    final places = await _usage.placesOf(id);
    if (places.isNotEmpty) throw ProductInUseException(places);
    await _setDeleted(record, id, true);
  });

  /// Takes back [delete].
  Future<void> restore(String id) =>
      _log.write((record) => _setDeleted(record, id, false));

  Future<void> _setDeleted(RecordChange record, String id, bool value) async {
    final row = await _row(id);
    if (row == null) throw StateError('Unknown product');
    if (row.deleted == value) return;
    await _updateProduct(record, id, {'deleted': value});
  }

  Future<void> _addEans(
    RecordChange record,
    String productId,
    Set<String> eans,
    Set<EanMove> moves,
  ) async {
    for (final ean in eans) {
      if (parseEan(ean).value != ean) {
        throw ArgumentError.value(ean, 'ean', 'Malformed');
      }
      final row = await _eanRow(ean);
      if (row == null) {
        await _database
            .into(_database.productEans)
            .insert(
              ProductEansCompanion.insert(ean: ean, productId: productId),
            );
        record(
          type: _eanType,
          objectId: ean,
          fields: {'product_id': productId},
        );
        continue;
      }
      if (!row.deleted && row.productId != productId) {
        final owner = await find(row.productId);
        if (owner != null &&
            !owner.isDeleted &&
            !moves.contains((ean: ean, ownerId: owner.id))) {
          throw EanTakenException(ean, owner);
        }
      }
      final changed = {
        if (row.productId != productId) 'product_id': productId,
        if (row.deleted) 'deleted': false,
      };
      if (changed.isNotEmpty) await _updateEan(record, ean, changed);
    }
  }

  Future<void> _updateProduct(
    RecordChange record,
    String id,
    Map<String, Object?> fields,
  ) async {
    final name = fields['name'] as String?;
    await (_database.update(
      _database.products,
    )..where((p) => p.id.equals(id))).write(
      rawColumns<ProductRow>({
        ...fields,
        if (name != null) 'search_text': searchTextOf(name),
      }),
    );
    record(type: _productType, objectId: id, fields: fields);
  }

  Future<void> _updateEan(
    RecordChange record,
    String ean,
    Map<String, Object?> fields,
  ) async {
    await (_database.update(_database.productEans)
          ..where((e) => e.ean.equals(ean)))
        .write(rawColumns<ProductEanRow>(fields));
    record(type: _eanType, objectId: ean, fields: fields);
  }

  Future<ProductRow?> _row(String id) => (_database.select(
    _database.products,
  )..where((p) => p.id.equals(id))).getSingleOrNull();

  Future<ProductEanRow?> _eanRow(String ean) => (_database.select(
    _database.productEans,
  )..where((e) => e.ean.equals(ean))).getSingleOrNull();

  /// The product, deleted or not.
  Future<ProductEntry?> find(String id) async {
    final isDeleted = _isDeleted(_database.products);
    final query = _database.select(_database.products).addColumns([isDeleted])
      ..where(_database.products.id.equals(id));
    final row = await query.getSingleOrNull();
    if (row == null) return null;
    return _entry(row.readTable(_database.products), row.read(isDeleted)!);
  }

  /// A product with the same name, ignoring case (F-12).
  Future<ProductEntry?> findByName(String name, {String? exceptId}) async {
    for (final row in await _rowsByName(name, isDeleted: false)) {
      if (row.id != exceptId) return _entry(row, false);
    }
    return null;
  }

  /// Of several deleted products the one deleted last, on any device.
  Future<ProductEntry?> _findDeletedByName(String name) async {
    final rows = {
      for (final row in await _rowsByName(name, isDeleted: true)) row.id: row,
    };
    if (rows.isEmpty) return null;
    final last =
        await (_database.select(_database.fieldClocks)
              ..where(
                (c) =>
                    c.type.equals(_productType) &
                    c.field.equals('deleted') &
                    c.objectId.isIn(rows.keys),
              )
              ..orderBy([(c) => OrderingTerm.desc(c.ts)])
              ..limit(1))
            .getSingleOrNull();
    return _entry(rows[last?.objectId] ?? rows.values.first, true);
  }

  Future<List<ProductRow>> _rowsByName(
    String name, {
    required bool isDeleted,
  }) async {
    // The search text ignores more than the case, so it only preselects.
    final rows =
        await (_database.select(_database.products)
              ..where(
                (p) =>
                    p.searchText.equals(searchTextOf(name)) &
                    _isDeleted(p).equals(isDeleted),
              )
              ..orderBy([(p) => OrderingTerm.asc(p.id)]))
            .get();
    return [
      for (final row in rows)
        if (row.name.toLowerCase() == name.toLowerCase()) row,
    ];
  }

  /// A deleted product counts as not deleted while it is in use (F-14).
  Expression<bool> _isDeleted($ProductsTable p) =>
      p.deleted & _usage.isUsed(p.id).not();

  static ProductEntry _entry(ProductRow row, bool isDeleted) => ProductEntry(
    id: row.id,
    name: row.name,
    category: row.category,
    imageUrl: row.imageUrl,
    isDeleted: isDeleted,
  );

  /// Unlike LIKE, this has no wildcards.
  static Expression<bool> _contains(Expression<String> text, String part) =>
      _position(text, part).isBiggerThanValue(0);

  /// Counts from 1, or 0 if there is none.
  static Expression<int> _position(Expression<String> text, String part) =>
      FunctionCallExpression('instr', [text, Variable<String>(part)]);

  /// Values of [draft] by column, checked and ready to be stored.
  static Map<String, Object?> _fieldsOf(ProductDraft draft) {
    final name = normalizeName(draft.name);
    if (name.isEmpty || isNameTooLong(name)) {
      throw ArgumentError.value(draft.name, 'name', 'Empty or too long');
    }
    if (draft.packageQuantity != null && draft.packageUnit == null) {
      throw ArgumentError('A package quantity needs a unit');
    }
    if ([
      draft.packageQuantity,
      draft.minStock,
      draft.maxStock,
    ].any((quantity) => quantity != null && quantity < 0)) {
      throw ArgumentError('Negative quantity');
    }
    return {..._rawFieldsOf(draft), 'name': name};
  }

  static Map<String, Object?> _rawFieldsOf(ProductDraft draft) => {
    'name': draft.name,
    'category': draft.category,
    'unit': draft.unit,
    'package_quantity': draft.packageQuantity,
    'package_unit': draft.packageUnit,
    'image_url': draft.imageUrl,
    'min_stock': draft.minStock,
    'max_stock': draft.maxStock,
    'stocked': draft.isStocked,
    'default_location_id': draft.defaultLocationId,
  };

  static Map<String, Object?> _rawFieldsOfRow(ProductRow row) => {
    'name': row.name,
    'category': row.category,
    'unit': row.unit,
    'package_quantity': row.packageQuantity,
    'package_unit': row.packageUnit,
    'image_url': row.imageUrl,
    'min_stock': row.minStock,
    'max_stock': row.maxStock,
    'stocked': row.stocked,
    'default_location_id': row.defaultLocationId,
  };
}

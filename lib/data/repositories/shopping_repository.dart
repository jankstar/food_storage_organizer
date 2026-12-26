import 'package:drift/drift.dart';

import '../../core/names.dart';
import '../../core/quantity.dart';
import '../../core/unit.dart';
import '../../core/uuid.dart';
import '../db/app_database.dart';
import '../db/change_log.dart';
import '../db/raw_columns.dart';
import 'product_repository.dart';
import 'shopping_item.dart';

/// Reads and writes the shopping list.
class ShoppingRepository {
  ShoppingRepository(
    this._database,
    this._log,
    this._products, {
    this._now = DateTime.now,
  });

  static const _type = 'shopping_item';

  final AppDatabase _database;
  final ChangeLog _log;
  final ProductRepository _products;
  final DateTime Function() _now;

  /// Entries that are open or in the cart, in no particular order.
  Stream<List<ShoppingEntry>> watch() => _entries(isOnList);

  /// The entry, or null if it is not on the list any more.
  Stream<ShoppingEntry?> watchEntry(String id) =>
      _entries((i) => i.id.equals(id) & isOnList(i))
          .map((entries) => entries.firstOrNull);

  Stream<int> watchOpenCount() {
    final items = _database.shoppingItems;
    final count = items.id.count();
    final query = _database.selectOnly(items)
      ..addColumns([count])
      ..where(
        items.deleted.not() & items.status.equals(ShoppingStatus.open.code),
      );
    return query.map((row) => row.read(count)!).watchSingle().distinct();
  }

  Stream<List<ShoppingEntry>> _entries(
    Expression<bool> Function($ShoppingItemsTable i) filter,
  ) {
    final (items, products) = (_database.shoppingItems, _database.products);
    final query = _database.select(items).join([
      leftOuterJoin(products, products.id.equalsExp(items.productId)),
    ])..where(filter(items));
    return query
        .map(
          (row) => ShoppingEntry(
            row.readTable(items),
            row.readTableOrNull(products),
          ),
        )
        .watch();
  }

  /// Adds the product with the name [text], or a simple entry (F-22).
  Future<ItemAddition> addText(String text, {int? quantity, String? unit}) =>
      _log.write((record) async {
        final name = _checkedText(text);
        final product = await _products.findByName(name);
        return product == null
            ? _add(
                record,
                name: name,
                quantity: quantity ?? 1000,
                unit: unit ?? Unit.piece.code,
              )
            : _addProduct(record, product.id, quantity, unit);
      });

  /// Adds a product, by default with the quantity of F-23.
  Future<ItemAddition> addProduct(
    String productId, {
    int? quantity,
    String? unit,
  }) => _log.write((record) => _addProduct(record, productId, quantity, unit));

  Future<ItemAddition> _addProduct(
    RecordChange record,
    String productId,
    int? quantity,
    String? unit,
  ) async {
    final product = await _products.find(productId);
    if (product == null || product.isDeleted) {
      throw StateError('Unknown or deleted product');
    }
    final row = await _productRow(productId);
    return _add(
      record,
      productId: productId,
      name: row.name,
      quantity: quantity ?? ShoppingEntry.defaultQuantityOf(row),
      unit: unit ?? row.unit,
    );
  }

  /// Increases an open entry for the same thing, or creates one (F-20).
  Future<ItemAddition> _add(
    RecordChange record, {
    required String name,
    required int quantity,
    required String unit,
    String? productId,
  }) async {
    _checkQuantity(quantity);
    ItemAddition addition(String id, int total, String totalUnit, bool isNew) =>
        ItemAddition(
          itemId: id,
          name: name,
          quantity: quantity,
          unit: unit,
          isNew: isNew,
          total: total,
          totalUnit: totalUnit,
        );

    for (final row in await _openRows(productId)) {
      if (productId == null &&
          row.itemText?.toLowerCase() != name.toLowerCase()) {
        continue;
      }
      final amount = convertQuantity(quantity, from: unit, to: row.unit);
      if (amount == null || row.quantity + amount > maxQuantity) continue;
      final total = row.quantity + amount;
      await _update(record, row.id, {'quantity': total});
      return addition(row.id, total, row.unit, false);
    }
    final id = generateUuid();
    final fields = <String, Object>{
      'product_id': ?productId,
      if (productId == null) 'text': name,
      'quantity': quantity,
      'unit': unit,
      'status': ShoppingStatus.open.code,
      'added_by': _log.deviceId,
      'added_at': _now().millisecondsSinceEpoch,
    };
    await _database
        .into(_database.shoppingItems)
        .insert(rawColumns({...fields, 'id': id}));
    record(type: _type, objectId: id, fields: fields);
    return addition(id, quantity, unit, true);
  }

  /// Subtracts the added amount, so that other changes made since then stay.
  /// Removes a new entry if nothing else is left. Returns false if the entry
  /// has changed too much for that.
  Future<bool> undoAddition(ItemAddition addition) =>
      _log.write((record) async {
        final row = await _rowOnList(addition.itemId);
        if (row == null) return false;
        final amount = convertQuantity(
          addition.quantity,
          from: addition.unit,
          to: row.unit,
        );
        if (amount == null) return false;
        if (row.quantity > amount) {
          await _update(record, row.id, {'quantity': row.quantity - amount});
          return true;
        }
        if (!addition.isNew) return false;
        await _update(record, row.id, {'deleted': true});
        return true;
      });

  /// Plus and minus (F-24). Does nothing below one step.
  Future<void> changeByStep(String id, {required bool isIncrease}) =>
      _log.write((record) async {
        final row = await _rowOnList(id);
        if (row == null) return;
        final productId = row.productId;
        final step = ShoppingEntry.stepOf(
          row,
          productId == null ? null : await _productRowOrNull(productId),
        );
        final quantity = row.quantity + (isIncrease ? step : -step);
        if (isIncrease ? quantity > maxQuantity : quantity < step) return;
        await _update(record, id, {'quantity': quantity});
      });

  /// Puts an entry into the cart or back on the list (B-12).
  Future<void> setInCart(String id, {required bool isInCart}) =>
      _log.write((record) async {
        final row = await _rowOnList(id);
        final status =
            (isInCart ? ShoppingStatus.inCart : ShoppingStatus.open).code;
        if (row == null || row.status == status) return;
        await _update(record, id, {'status': status});
      });

  /// Stores what the user has changed from [original] to [draft]. Other
  /// changes made in the meantime stay (S-60).
  Future<void> update(
    String id, {
    required ShoppingDraft original,
    required ShoppingDraft draft,
  }) => _log.write((record) async {
    final row = await _rowOnList(id);
    if (row == null) throw StateError('Unknown entry');
    _checkQuantity(draft.quantity);
    final note = draft.note?.trim() ?? '';
    if (note.runes.length > maxNoteLength) {
      throw ArgumentError.value(note, 'note', 'Too long');
    }
    final before = _fieldsOf(original);
    final stored = {
      'text': row.itemText,
      'quantity': row.quantity,
      'unit': row.unit,
      'note': row.note,
    };
    final fields = {
      ..._fieldsOf(draft),
      'note': note.isEmpty ? null : note,
      // The name comes from the product, if there is one by now.
      'text': row.productId == null
          ? _checkedText(draft.text ?? '')
          : row.itemText,
    };
    final changed = {
      for (final MapEntry(:key, :value) in fields.entries)
        if (value != before[key] && value != stored[key]) key: value,
    };
    if (changed.isNotEmpty) await _update(record, id, changed);
  });

  /// Turns a simple entry into one of a product (F-25).
  Future<void> linkProduct(String id, String productId) =>
      _log.write((record) async {
        final row = await _rowOnList(id);
        if (row == null || await _productRowOrNull(productId) == null) {
          throw StateError('Unknown entry or product');
        }
        if (row.productId != null) return;
        await _update(record, id, {'product_id': productId, 'text': null});
      });

  /// Returns whether there was something to delete.
  Future<bool> delete(String id) => _log.write((record) async {
    if (await _rowOnList(id) == null) return false;
    await _update(record, id, {'deleted': true});
    return true;
  });

  /// Takes back [delete]. Everything else stays as it is by now.
  Future<void> restore(String id) => _log.write((record) async {
    final row = await _row(id);
    if (row == null) throw StateError('Unknown entry');
    if (row.deleted) await _update(record, id, {'deleted': false});
  });

  /// Completes everything in the cart (F-27). Null if it is empty.
  Future<ShoppingCompletion?> complete() => _log.write((record) async {
    final rows =
        await (_database.select(_database.shoppingItems)
              ..where(
                (i) =>
                    i.deleted.not() &
                    i.status.equals(ShoppingStatus.inCart.code),
              )
              ..orderBy([(i) => OrderingTerm.asc(i.id)]))
            .get();
    if (rows.isEmpty) return null;
    final completedAt = _now().millisecondsSinceEpoch;
    for (final row in rows) {
      await _update(record, row.id, {
        'status': ShoppingStatus.done.code,
        'completed_at': completedAt,
      });
    }
    return ShoppingCompletion([for (final row in rows) row.id], completedAt);
  });

  /// Puts the entries back into the cart, unless they were completed again
  /// since then. Returns whether there were any.
  Future<bool> undoCompletion(ShoppingCompletion completion) =>
      _log.write((record) async {
        var isAny = false;
        for (final id in completion.itemIds) {
          final row = await _row(id);
          if (row == null ||
              row.status != ShoppingStatus.done.code ||
              row.completedAt != completion.completedAt) {
            continue;
          }
          await _update(record, id, {
            'status': ShoppingStatus.inCart.code,
            'completed_at': null,
          });
          isAny = true;
        }
        return isAny;
      });

  Future<void> _update(
    RecordChange record,
    String id,
    Map<String, Object?> fields,
  ) async {
    await (_database.update(_database.shoppingItems)
          ..where((i) => i.id.equals(id)))
        .write(rawColumns<ShoppingItemRow>(fields));
    record(type: _type, objectId: id, fields: fields);
  }

  /// Open entries of a product, or all simple ones. Oldest first.
  Future<List<ShoppingItemRow>> _openRows(String? productId) =>
      (_database.select(_database.shoppingItems)
            ..where(
              (i) =>
                  i.deleted.not() &
                  i.status.equals(ShoppingStatus.open.code) &
                  i.productId.equalsNullable(productId),
            )
            ..orderBy([
              (i) => OrderingTerm.asc(i.addedAt),
              (i) => OrderingTerm.asc(i.id),
            ]))
          .get();

  Future<ShoppingItemRow?> _row(String id) => (_database.select(
    _database.shoppingItems,
  )..where((i) => i.id.equals(id))).getSingleOrNull();

  Future<ShoppingItemRow?> _rowOnList(String id) => (_database.select(
    _database.shoppingItems,
  )..where((i) => i.id.equals(id) & isOnList(i))).getSingleOrNull();

  Future<ProductRow?> _productRowOrNull(String id) => (_database.select(
    _database.products,
  )..where((p) => p.id.equals(id))).getSingleOrNull();

  Future<ProductRow> _productRow(String id) async =>
      (await _productRowOrNull(id))!;

  static Map<String, Object?> _fieldsOf(ShoppingDraft draft) => {
    'text': draft.text,
    'quantity': draft.quantity,
    'unit': draft.unit,
    'note': draft.note,
  };

  static String _checkedText(String text) {
    final result = normalizeName(text);
    if (result.isEmpty || isNameTooLong(result)) {
      throw ArgumentError.value(text, 'text', 'Empty or too long');
    }
    return result;
  }

  static void _checkQuantity(int quantity) {
    if (quantity <= 0 || quantity > maxQuantity) {
      throw ArgumentError.value(quantity, 'quantity', 'Out of range');
    }
  }
}

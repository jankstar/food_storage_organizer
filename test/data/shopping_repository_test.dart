import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/core/shopping_sort.dart';
import 'package:food_storage_organizer/data/db/app_database.dart';
import 'package:food_storage_organizer/data/db/change_log.dart';
import 'package:food_storage_organizer/data/repositories/product.dart';
import 'package:food_storage_organizer/data/repositories/product_repository.dart';
import 'package:food_storage_organizer/data/repositories/product_usage.dart';
import 'package:food_storage_organizer/data/repositories/shopping_item.dart';
import 'package:food_storage_organizer/data/repositories/shopping_repository.dart';
import 'package:food_storage_organizer/features/shopping/shopping_sections.dart';

import '../support/databases.dart';

const _device = 'device-a';

void main() {
  late AppDatabase database;
  late ChangeLog log;
  late ProductRepository products;
  late ShoppingRepository shopping;
  late DateTime now;
  var seen = 0;

  setUp(() {
    database = memoryDatabase();
    log = ChangeLog(database, deviceId: _device);
    products = ProductRepository(
      database,
      log,
      usage: ShoppingProductUsage(database),
    );
    now = DateTime.utc(2026, 12, 26, 10);
    shopping = ShoppingRepository(database, log, products, now: () => now);
    seen = 0;
  });
  tearDown(() => database.close());

  /// Fields of the entries logged since the last call.
  Future<List<Map<String, Object?>>> newChanges() async {
    final changes = await log.changesOf(_device);
    final result = [for (final change in changes.skip(seen)) change.fields];
    seen = changes.length;
    return result;
  }

  Future<List<ShoppingEntry>> entries() => shopping.watch().first;
  Future<ShoppingEntry> single() async => (await entries()).single;
  Future<ShoppingItemRow> row(String id) => (database.select(
    database.shoppingItems,
  )..where((i) => i.id.equals(id))).getSingle();

  Future<String> product(
    String name, {
    String unit = 'piece',
    int? package,
    String? packageUnit,
    String? category,
  }) => products.create(
    ProductDraft(
      name: name,
      unit: unit,
      packageQuantity: package,
      packageUnit: packageUnit,
      category: category,
    ),
    allowSameName: true,
  );

  Future<void> edit(
    String id, {
    String? text,
    int? quantity,
    String? unit,
    String? note,
  }) async {
    final entry = (await entries()).singleWhere((entry) => entry.id == id);
    final original = ShoppingDraft.of(entry);
    await shopping.update(
      id,
      original: original,
      draft: ShoppingDraft(
        text: text ?? original.text,
        quantity: quantity ?? original.quantity,
        unit: unit ?? original.unit,
        note: note ?? original.note,
      ),
    );
  }

  group('adding', () {
    test('a simple entry', () async {
      final addition = await shopping.addText('  Blumen   rot ');
      expect(addition.isNew, isTrue);
      final entry = await single();
      expect(entry.name, 'Blumen rot');
      expect((entry.quantity, entry.unit), (1000, 'piece'));
      expect(entry.productId, isNull);
      expect(await newChanges(), [
        {
          'text': 'Blumen rot',
          'quantity': 1000,
          'unit': 'piece',
          'status': 'open',
          'added_by': _device,
          'added_at': now.millisecondsSinceEpoch,
        },
      ]);
    });

    test('a text with the name of a product uses the product', () async {
      final id = await product('Äpfel', category: 'food_produce');
      await newChanges();
      await shopping.addText('äPFEL');
      final entry = await single();
      expect(entry.productId, id);
      expect(entry.name, 'Äpfel');
      expect(entry.category, 'food_produce');
      expect((await newChanges()).single, isNot(contains('text')));
      // Without the dots it is another name.
      await shopping.addText('Apfel');
      expect(await entries(), hasLength(2));
    });

    test('a deleted product is not used', () async {
      final id = await product('Reis');
      await products.delete(id);
      await shopping.addText('Reis');
      expect((await single()).productId, isNull);
      await expectLater(shopping.addProduct(id), throwsStateError);
      await expectLater(shopping.addProduct('unknown'), throwsStateError);
      expect(await entries(), hasLength(1));
    });

    test('with the default quantity', () async {
      for (final (unit, package, packageUnit, quantity) in [
        ('g', 500000, 'g', 500000),
        ('g', 1500, 'kg', 1500000),
        ('ml', 1000, 'l', 1000000),
        ('g', null, null, 100000),
        ('g', 1000, 'piece', 100000),
        ('g', 0, 'g', 100000),
        ('ml', null, null, 100000),
        ('kg', 5000, 'kg', 1000),
        ('l', null, null, 1000),
        ('bag', 500000, 'g', 1000),
        ('barrel', null, null, 1000),
      ]) {
        final id = await product(
          'x',
          unit: unit,
          package: package,
          packageUnit: packageUnit,
        );
        final addition = await shopping.addProduct(id);
        expect(
          (addition.quantity, addition.unit),
          (quantity, unit),
          reason: '$unit $package $packageUnit',
        );
      }
    });

    test('refuses malformed values', () async {
      for (final text in ['', '  ', 'x' * 121]) {
        await expectLater(shopping.addText(text), throwsArgumentError);
      }
      for (final quantity in [0, -1000]) {
        await expectLater(
          shopping.addText('a', quantity: quantity),
          throwsArgumentError,
        );
      }
      expect(await newChanges(), isEmpty);
    });
  });

  group('increasing', () {
    test('g and kg, ml and l in the unit of the entry', () async {
      for (final (first, second, total) in [
        ((500000, 'g'), (1000, 'kg'), (1500000, 'g')),
        ((1000, 'kg'), (500000, 'g'), (1500, 'kg')),
        ((250000, 'ml'), (1000, 'l'), (1250000, 'ml')),
        ((1000, 'l'), (250000, 'ml'), (1250, 'l')),
      ]) {
        final id = await product('x', unit: first.$2);
        await shopping.addProduct(id, quantity: first.$1, unit: first.$2);
        await newChanges();
        final addition = await shopping.addProduct(
          id,
          quantity: second.$1,
          unit: second.$2,
        );
        expect(addition.isNew, isFalse);
        expect((addition.total, addition.totalUnit), total);
        expect(await newChanges(), [
          {'quantity': total.$1},
        ]);
        expect(
          (await entries()).where((entry) => entry.productId == id),
          hasLength(1),
        );
      }
    });

    test('other units get an entry of their own', () async {
      final id = await product('Milch');
      await shopping.addProduct(id, quantity: 1000, unit: 'bottle');
      await shopping.addProduct(id, quantity: 1000, unit: 'l');
      expect(await entries(), hasLength(2));
      // Goes to the one that fits.
      await shopping.addProduct(id, quantity: 500000, unit: 'ml');
      expect(
        {for (final entry in await entries()) entry.unit: entry.quantity},
        {'bottle': 1000, 'l': 1500},
      );
      // Half a gram is no whole thousandth of a kilogram.
      await shopping.addProduct(id, quantity: 1000, unit: 'kg');
      await shopping.addProduct(id, quantity: 500, unit: 'g');
      expect(await entries(), hasLength(4));
    });

    test('never in the cart', () async {
      await shopping.addText('Brot');
      final first = await single();
      await shopping.setInCart(first.id, isInCart: true);
      final addition = await shopping.addText('Brot');
      expect(addition.isNew, isTrue);
      expect((await row(first.id)).quantity, 1000);
    });

    test('a simple entry in another case', () async {
      await shopping.addText('Öl für Lampe');
      final addition = await shopping.addText('ÖL FÜR lampe');
      expect(addition.isNew, isFalse);
      final entry = await single();
      expect((entry.name, entry.quantity), ('Öl für Lampe', 2000));
    });

    test('twice at the same time', () async {
      final id = await product('Reis');
      await Future.wait([
        shopping.addProduct(id),
        shopping.addText('Reis'),
        shopping.addText('Brot'),
        shopping.addText('brot'),
      ]);
      expect(
        [for (final entry in await entries()) entry.quantity],
        [2000, 2000],
      );
    });
  });

  group('taking back', () {
    test('a new entry', () async {
      final addition = await shopping.addText('Brot');
      await newChanges();
      expect(await shopping.undoAddition(addition), isTrue);
      expect(await entries(), isEmpty);
      expect(await newChanges(), [
        {'deleted': true},
      ]);
      expect(await shopping.undoAddition(addition), isFalse);
    });

    test('a new entry that was increased meanwhile', () async {
      final first = await shopping.addText('Brot');
      await shopping.addText('Brot', quantity: 3000);
      expect(await shopping.undoAddition(first), isTrue);
      expect((await single()).quantity, 3000);
    });

    test('an increase subtracts the added amount', () async {
      final id = await product('Mehl', unit: 'g');
      await shopping.addProduct(id, quantity: 500000);
      final addition = await shopping.addProduct(
        id,
        quantity: 1000,
        unit: 'kg',
      );
      // Meanwhile more, and in another unit.
      await edit(addition.itemId, quantity: 4000, unit: 'kg', note: 'Bio');
      await newChanges();
      expect(await shopping.undoAddition(addition), isTrue);
      final entry = await single();
      expect((entry.quantity, entry.unit, entry.note), (3000, 'kg', 'Bio'));
      expect(await newChanges(), [
        {'quantity': 3000},
      ]);
    });

    test('an increase that is not possible any more', () async {
      await shopping.addText('Brot');
      final addition = await shopping.addText('Brot');
      await newChanges();
      // Less than was added.
      await shopping.changeByStep(addition.itemId, isIncrease: false);
      expect(await shopping.undoAddition(addition), isFalse);
      await edit(addition.itemId, unit: 'kg', quantity: 5000);
      expect(await shopping.undoAddition(addition), isFalse);
      expect((await single()).quantity, 5000);
      await shopping.setInCart(addition.itemId, isInCart: true);
      await shopping.complete();
      expect(await shopping.undoAddition(addition), isFalse);
    });

    test('deleting keeps later changes', () async {
      final id = (await shopping.addText('Brot')).itemId;
      final original = ShoppingDraft.of(await single());
      expect(await shopping.delete(id), isTrue);
      expect(await shopping.delete(id), isFalse);
      expect(await entries(), isEmpty);
      await expectLater(
        shopping.update(id, original: original, draft: original),
        throwsStateError,
      );
      // As it may arrive from another device.
      await (database.update(database.shoppingItems)
            ..where((i) => i.id.equals(id)))
          .write(const ShoppingItemsCompanion(quantity: Value(7000)));
      await newChanges();
      await shopping.restore(id);
      expect((await single()).quantity, 7000);
      expect(await newChanges(), [
        {'deleted': false},
      ]);
    });

    test('completing, except for entries changed since then', () async {
      final ids = [
        for (final text in ['a', 'b', 'c', 'open'])
          (await shopping.addText(text)).itemId,
      ];
      expect(await shopping.complete(), isNull);
      for (final id in ids.take(3)) {
        await shopping.setInCart(id, isInCart: true);
      }
      await newChanges();
      final completion = (await shopping.complete())!;
      expect((await single()).name, 'open');
      expect(
        await newChanges(),
        List.filled(3, {
          'status': 'done',
          'completed_at': now.millisecondsSinceEpoch,
        }),
      );
      // Completed by another device at another time, and changed otherwise.
      await (database.update(database.shoppingItems)
            ..where((i) => i.id.equals(ids[0])))
          .write(const ShoppingItemsCompanion(completedAt: Value(1)));
      await (database.update(database.shoppingItems)
            ..where((i) => i.id.equals(ids[1])))
          .write(const ShoppingItemsCompanion(note: Value('x')));
      expect(await shopping.undoCompletion(completion), isTrue);
      expect((await row(ids[0])).status, 'done');
      final second = await row(ids[1]);
      expect(
        (second.status, second.note, second.completedAt),
        ('in_cart', 'x', null),
      );
      expect((await row(ids[2])).status, 'in_cart');
      expect(await shopping.undoCompletion(completion), isFalse);
    });
  });

  test('done entries do not change any more', () async {
    final id = (await shopping.addText('Brot')).itemId;
    await shopping.setInCart(id, isInCart: true);
    await shopping.complete();
    await newChanges();
    await shopping.setInCart(id, isInCart: false);
    await shopping.changeByStep(id, isIncrease: true);
    expect(await shopping.delete(id), isFalse);
    expect(await newChanges(), isEmpty);
    // New demand is a new entry.
    expect((await shopping.addText('Brot')).isNew, isTrue);
  });

  test('plus and minus', () async {
    Future<List<int>> steps(String id) async {
      final result = <int>[];
      for (final isIncrease in [true, false, false, false]) {
        await shopping.changeByStep(id, isIncrease: isIncrease);
        result.add((await row(id)).quantity);
      }
      return result;
    }

    Future<String> add(String unit, {int? package, String? packageUnit}) async {
      final id = await product(
        'x',
        unit: unit,
        package: package,
        packageUnit: packageUnit,
      );
      return (await shopping.addProduct(id)).itemId;
    }

    final flour = await add('g', package: 500000, packageUnit: 'g');
    expect(await steps(flour), [1000000, 500000, 500000, 500000]);
    // The same step in another unit.
    await edit(flour, unit: 'kg', quantity: 1200);
    expect(await steps(flour), [1700, 1200, 700, 700]);
    expect(await steps(await add('ml')), [200000, 100000, 100000, 100000]);
    expect(await steps(await add('kg')), [2000, 1000, 1000, 1000]);
    // The units do not fit.
    await edit(flour, unit: 'bottle', quantity: 2500);
    expect(await steps(flour), [3500, 2500, 1500, 1500]);

    final simple = (await shopping.addText('Brot')).itemId;
    expect(await steps(simple), [2000, 1000, 1000, 1000]);
    await edit(simple, unit: 'g', quantity: 250000);
    expect(await steps(simple), [350000, 250000, 150000, 150000]);
    // Every one of several quick taps counts.
    await Future.wait([
      for (var i = 0; i < 5; i++)
        shopping.changeByStep(simple, isIncrease: true),
    ]);
    expect((await row(simple)).quantity, 650000);
  });

  test('details: only changed fields, other changes stay', () async {
    final id = (await shopping.addText('Brot')).itemId;
    final original = ShoppingDraft.of(await single());
    await shopping.changeByStep(id, isIncrease: true);
    await newChanges();
    await shopping.update(
      id,
      original: original,
      draft: const ShoppingDraft(
        text: ' Brot  dunkel ',
        quantity: 1000,
        unit: 'piece',
        note: ' geschnitten\nfrisch ',
      ),
    );
    expect(await newChanges(), [
      {'text': 'Brot dunkel', 'note': 'geschnitten\nfrisch'},
    ]);
    expect((await single()).quantity, 2000);
    await edit(id);
    await edit(id, note: '');
    expect(await newChanges(), [
      {'note': null},
    ]);

    await expectLater(edit(id, text: ' '), throwsArgumentError);
    await expectLater(edit(id, quantity: 0), throwsArgumentError);
    await expectLater(edit(id, note: 'x' * 501), throwsArgumentError);
    expect(await newChanges(), isEmpty);
  });

  test('links a simple entry to a product', () async {
    final id = (await shopping.addText('Brot')).itemId;
    await edit(id, quantity: 3000, note: 'frisch');
    await shopping.setInCart(id, isInCart: true);
    final bread = await product('Vollkornbrot');
    await newChanges();
    await shopping.linkProduct(id, bread);
    expect(await newChanges(), [
      {'product_id': bread, 'text': null},
    ]);
    final entry = await single();
    expect(entry.name, 'Vollkornbrot');
    expect(
      (entry.quantity, entry.note, entry.isInCart),
      (3000, 'frisch', true),
    );
    // The first one counts.
    await shopping.linkProduct(id, await product('Toast'));
    expect((await single()).productId, bread);
    await expectLater(shopping.linkProduct(id, 'unknown'), throwsStateError);
  });

  test('a renamed product has its new name at once', () async {
    final id = await product('Reis');
    await shopping.addProduct(id);
    final names = <String?>[];
    final subscription = shopping.watch().listen(
      (entries) => names.add(entries.single.name),
    );
    await pumpEventQueue();
    final original = (await products.load(id))!;
    await products.update(
      id,
      original: original,
      draft: const ProductDraft(name: 'Basmati'),
    );
    await pumpEventQueue();
    expect(names, ['Reis', 'Basmati']);
    await subscription.cancel();
  });

  test('a product on the list or in the cart cannot be deleted', () async {
    final id = await product('Reis');
    final item = (await shopping.addProduct(id)).itemId;
    final throwsInUse = throwsA(
      isA<ProductInUseException>().having((e) => e.places, 'places', {
        ProductUsePlace.shoppingList,
      }),
    );
    await expectLater(products.delete(id), throwsInUse);
    await shopping.setInCart(item, isInCart: true);
    await expectLater(products.delete(id), throwsInUse);
    final completion = (await shopping.complete())!;
    await products.delete(id);
    expect((await products.find(id))!.isDeleted, isTrue);

    // Back in the cart, so it counts as not deleted (F-14).
    await shopping.undoCompletion(completion);
    expect((await products.find(id))!.isDeleted, isFalse);
    await shopping.delete(item);
    expect((await products.find(id))!.isDeleted, isTrue);
    await products.restore(id);
    await products.delete(id);
  });

  test('a product deleted on another device stays while in use', () async {
    final id = await product('Reis');
    final item = (await shopping.addProduct(id)).itemId;
    final names = <List<String>>[];
    final subscription = products
        .watch(const ProductFilter())
        .listen(
          (products) =>
              names.add([for (final product in products) product.name]),
        );
    await (database.update(database.products)..where((p) => p.id.equals(id)))
        .write(const ProductsCompanion(deleted: Value(true)));
    await pumpEventQueue();
    expect(names.last, ['Reis']);
    expect((await single()).name, 'Reis');
    // The same product, not a simple entry.
    expect((await shopping.addText('reis')).itemId, item);
    await shopping.delete(item);
    await pumpEventQueue();
    expect(names.last, isEmpty);
    await subscription.cancel();
  });

  test('counts open entries only', () async {
    final counts = <int>[];
    final subscription = shopping.watchOpenCount().listen(counts.add);
    await pumpEventQueue();
    final id = (await shopping.addText('a')).itemId;
    await pumpEventQueue();
    await shopping.addText('b');
    await pumpEventQueue();
    await shopping.addText('b');
    await shopping.setInCart(id, isInCart: true);
    await pumpEventQueue();
    expect(counts, [0, 1, 2, 1]);
    await subscription.cancel();
  });

  test('suggestions start with the best match and are limited', () async {
    for (final name in [
      for (var i = 0; i < 9; i++) 'Milchreis $i',
      'Reis',
      'Reiswaffeln',
    ]) {
      await product(name);
    }
    final found = await products
        .watch(const ProductFilter(text: 'REIS'), limit: 8)
        .first;
    expect(found, hasLength(8));
    expect(found.take(3).map((p) => p.name), [
      'Reis',
      'Reiswaffeln',
      'Milchreis 0',
    ]);
  });

  test('contents of a package, only where they say something', () async {
    for (final (unit, package, packageUnit, itemUnit, expected) in [
      ('box', 6000, 'piece', 'box', (quantity: 6000, unit: 'piece')),
      ('bottle', 750000, 'ml', 'bottle', (quantity: 750000, unit: 'ml')),
      ('piece', 500000, 'g', 'piece', (quantity: 500000, unit: 'g')),
      // Weights and volumes.
      ('g', 500000, 'g', 'g', null),
      ('g', 1000, 'bag', 'g', null),
      ('kg', 1000, 'bag', 'kg', null),
      ('ml', 1000, 'bottle', 'ml', null),
      ('l', 1000, 'bottle', 'l', null),
      // Incomplete.
      ('box', null, 'piece', 'box', null),
      ('box', null, null, 'box', null),
      ('box', 0, 'piece', 'box', null),
      // The default.
      ('box', 1000, 'box', 'box', null),
      // The entry has another unit.
      ('box', 6000, 'piece', 'bag', null),
      ('box', 6000, 'piece', 'piece', null),
    ]) {
      final id = await product(
        'x',
        unit: unit,
        package: package,
        packageUnit: packageUnit,
      );
      final item = (await shopping.addProduct(id)).itemId;
      if (itemUnit != unit) {
        final entry = (await entries()).singleWhere((e) => e.id == item);
        final original = ShoppingDraft.of(entry);
        await shopping.update(
          item,
          original: original,
          draft: ShoppingDraft(quantity: 1000, unit: itemUnit),
        );
      }
      final entry = (await entries()).singleWhere((e) => e.id == item);
      expect(entry.unit, itemUnit);
      expect(entry.package, expected, reason: '$unit $package $packageUnit');
    }
    // A quantity without unit cannot be saved, but may arrive.
    final id = await product('y', unit: 'box', package: 1, packageUnit: 'g');
    final item = (await shopping.addProduct(id)).itemId;
    await (database.update(database.products)..where((p) => p.id.equals(id)))
        .write(const ProductsCompanion(packageUnit: Value(null)));
    expect((await entries()).singleWhere((e) => e.id == item).package, isNull);
    final simple = (await shopping.addText('Blumen')).itemId;
    expect(
      (await entries()).singleWhere((e) => e.id == simple).package,
      isNull,
    );
  });

  test('sections in all three orders', () async {
    for (final (name, category) in [
      ('Zucker', 'food_spices'),
      ('Äpfel', 'food_produce'),
      ('Birnen', 'food_produce'),
      ('Grillen', 'food_insects'),
      ('Dinge', null),
    ]) {
      now = now.add(const Duration(minutes: 1));
      await shopping.addProduct(await product(name, category: category));
    }
    now = now.add(const Duration(minutes: 1));
    await shopping.addText('Blumen');
    now = now.add(const Duration(minutes: 1));
    final cart = (await shopping.addText('Im Wagen')).itemId;
    await shopping.setInCart(cart, isInCart: true);

    final list = await entries();
    List<(SectionKind, List<String?>)> sections(ShoppingSort sort) => [
      for (final section in sectionsOf(list, sort))
        (section.kind, [for (final entry in section.entries) entry.name]),
    ];
    void check(ShoppingSort sort, List<(SectionKind, List<String>)> expected) {
      final actual = sections(sort);
      expect(
        [for (final (kind, _) in actual) kind],
        [for (final (kind, _) in expected) kind],
      );
      expect(
        [for (final (_, names) in actual) names],
        [for (final (_, names) in expected) names],
      );
    }

    const inCart = (SectionKind.cart, ['Im Wagen']);
    check(ShoppingSort.category, [
      (SectionKind.category, ['Zucker']),
      (SectionKind.category, ['Äpfel', 'Birnen']),
      (SectionKind.unknownCategory, ['Grillen']),
      (SectionKind.noCategory, ['Blumen', 'Dinge']),
      inCart,
    ]);
    check(ShoppingSort.name, [
      (
        SectionKind.plain,
        ['Äpfel', 'Birnen', 'Blumen', 'Dinge', 'Grillen', 'Zucker'],
      ),
      inCart,
    ]);
    check(ShoppingSort.recent, [
      (
        SectionKind.plain,
        ['Blumen', 'Dinge', 'Grillen', 'Birnen', 'Äpfel', 'Zucker'],
      ),
      inCart,
    ]);
    expect(sectionsOf(const [], ShoppingSort.name), isEmpty);
  });

  test('columns have the field names of the log', () {
    expect(
      {
        for (final GeneratedColumn(:name) in database.shoppingItems.$columns)
          name,
      },
      {
        'id',
        'product_id',
        'text',
        'quantity',
        'unit',
        'note',
        'status',
        'added_by',
        'added_at',
        'completed_at',
        'deleted',
      },
    );
  });
}

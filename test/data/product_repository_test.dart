import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/core/uuid.dart';
import 'package:food_storage_organizer/data/db/app_database.dart';
import 'package:food_storage_organizer/data/db/change_log.dart';
import 'package:food_storage_organizer/data/repositories/product.dart';
import 'package:food_storage_organizer/data/repositories/product_repository.dart';
import 'package:food_storage_organizer/data/repositories/product_usage.dart';

import '../support/databases.dart';
import '../support/product_usage.dart';

const _device = 'device-a';
const _ean1 = '4006381333931';
const _ean2 = '96385074';

void main() {
  late AppDatabase database;
  late ChangeLog log;
  late FakeProductUsage usage;
  late ProductRepository products;

  setUp(() {
    database = memoryDatabase();
    log = ChangeLog(database, deviceId: _device);
    usage = FakeProductUsage();
    products = ProductRepository(database, log, usage: usage);
  });
  tearDown(() => database.close());

  /// Entries since the last call.
  var seen = 0;
  setUp(() => seen = 0);
  Future<List<List<Object?>>> newChanges() async {
    final changes = await log.changesOf(_device);
    final result = [
      for (final change in changes.skip(seen))
        [change.type, change.objectId, change.fields],
    ];
    seen = changes.length;
    return result;
  }

  Future<List<String>> names([
    ProductFilter filter = const ProductFilter(),
  ]) async => [
    for (final product in await products.watch(filter).first) product.name,
  ];

  Future<void> edit(
    String id,
    ProductDraft Function(ProductDraft old) change, {
    Set<EanMove> moves = const {},
  }) async {
    final original = (await products.load(id))!;
    await products.update(
      id,
      original: original,
      draft: change(original),
      moves: moves,
    );
  }

  ProductDraft withEans(ProductDraft old, Set<String> eans) => ProductDraft(
    name: old.name,
    category: old.category,
    unit: old.unit,
    eans: eans,
  );

  test('keeps the picture and finds products by EAN, deleted or not', () async {
    const url = 'https://images.openfoodfacts.org/a.jpg';
    final id = await products.create(
      const ProductDraft(name: 'Reis', imageUrl: url, eans: {_ean1}),
    );
    expect((await newChanges()).first.last, containsPair('image_url', url));
    expect((await products.load(id))!.imageUrl, url);
    expect((await products.findByEan(_ean1))!.imageUrl, url);
    expect(await products.findByEan(_ean2), isNull);
    await products.delete(id);
    expect((await products.findByEan(_ean1))!.isDeleted, isTrue);
    expect(await products.ownerOf(_ean1), isNull);
    // Can be restored, so its picture is still needed.
    expect(await products.imageUrls(), {url});
    await products.restore(id);
    await edit(id, (old) => ProductDraft(name: old.name));
    expect(await products.findByEan(_ean1), isNull);
    expect(await products.imageUrls(), isEmpty);
  });

  test('creates a product with all fields', () async {
    final id = await products.create(
      const ProductDraft(
        name: '  Basmati   Reis ',
        category: 'food_staples',
        unit: 'bag',
        packageQuantity: 500000,
        packageUnit: 'g',
        minStock: 1500,
        maxStock: 6000,
        defaultLocationId: 'cellar',
        eans: {_ean1},
      ),
    );
    expect(isUuid(id), isTrue);
    final stored = (await products.load(id))!;
    expect(stored.name, 'Basmati Reis');
    expect(stored.category, 'food_staples');
    expect(stored.unit, 'bag');
    expect(stored.packageQuantity, 500000);
    expect(stored.packageUnit, 'g');
    expect(stored.minStock, 1500);
    expect(stored.maxStock, 6000);
    expect(stored.isStocked, isTrue);
    expect(stored.defaultLocationId, 'cellar');
    expect(stored.eans, {_ean1});
    // The search text is local and not in the log.
    expect(await newChanges(), [
      [
        'product',
        id,
        {
          'name': 'Basmati Reis',
          'category': 'food_staples',
          'unit': 'bag',
          'package_quantity': 500000,
          'package_unit': 'g',
          'min_stock': 1500,
          'max_stock': 6000,
          'stocked': true,
          'default_location_id': 'cellar',
        },
      ],
      [
        'product_ean',
        _ean1,
        {'product_id': id},
      ],
    ]);
  });

  test('logs changed fields only', () async {
    final id = await products.create(
      const ProductDraft(name: 'Reis', category: 'food_staples', minStock: 1),
    );
    await newChanges();
    await edit(
      id,
      (old) => ProductDraft(name: 'Reis', category: null, minStock: 2),
    );
    expect(await newChanges(), [
      [
        'product',
        id,
        {'category': null, 'min_stock': 2},
      ],
    ]);
    expect((await products.load(id))!.category, isNull);

    await edit(id, (old) => old);
    await edit(id, (old) => ProductDraft(name: ' Reis ', minStock: 2));
    expect(await newChanges(), isEmpty);
  });

  test('keeps what another device has changed meanwhile', () async {
    final id = await products.create(
      const ProductDraft(name: 'Reis', eans: {_ean1}),
    );
    final original = (await products.load(id))!;
    await edit(id, (old) => ProductDraft(name: 'Reis', unit: 'bag'));
    await newChanges();
    await products.update(
      id,
      original: original,
      draft: ProductDraft(
        name: 'Langkornreis',
        unit: original.unit,
        eans: original.eans,
      ),
    );
    expect(await newChanges(), [
      [
        'product',
        id,
        {'name': 'Langkornreis'},
      ],
    ]);
    final stored = (await products.load(id))!;
    expect(stored.unit, 'bag');
    expect(stored.eans, isEmpty);
  });

  test('a failure leaves nothing behind', () async {
    final owner = await products.create(
      const ProductDraft(name: 'Reis', eans: {_ean1}),
    );
    await newChanges();
    // The product and the first EAN are written before the error.
    await expectLater(
      products.create(const ProductDraft(name: 'Mehl', eans: {_ean2, _ean1})),
      throwsA(isA<EanTakenException>()),
    );
    expect(await names(), ['Reis']);
    expect(await products.ownerOf(_ean2), isNull);
    expect(await newChanges(), isEmpty);
    expect((await products.load(owner))!.eans, {_ean1});
  });

  test('refuses malformed values', () async {
    for (final draft in [
      const ProductDraft(name: '  '),
      ProductDraft(name: 'x' * 121),
      const ProductDraft(name: 'a', packageQuantity: 1),
      const ProductDraft(name: 'a', minStock: -1),
      const ProductDraft(name: 'a', maxStock: -1),
      const ProductDraft(name: 'a', eans: {'123'}),
    ]) {
      await expectLater(products.create(draft), throwsArgumentError);
    }
    expect(await newChanges(), isEmpty);
  });

  test('asks about the same name in another case', () async {
    final id = await products.create(const ProductDraft(name: 'Äpfel Boskop'));
    await expectLater(
      products.create(const ProductDraft(name: ' äpfel  BOSKOP ')),
      throwsA(
        isA<ProductNameExistsException>().having(
          (e) => e.existing.id,
          'existing',
          id,
        ),
      ),
    );
    // Only the case is ignored.
    await products.create(const ProductDraft(name: 'Apfel Boskop'));
    await products.create(
      const ProductDraft(name: 'äpfel boskop'),
      allowSameName: true,
    );
    expect(await names(), hasLength(3));
  });

  test('the same name does not ignore accents', () async {
    await products.create(const ProductDraft(name: 'Crème'));
    await products.create(const ProductDraft(name: 'Creme'));
    final deleted = await products.create(const ProductDraft(name: 'Crémé'));
    await products.delete(deleted);
    await products.create(const ProductDraft(name: 'Cremé'));
    expect(await names(), hasLength(3));
  });

  test('finds names without their accents', () async {
    await products.create(const ProductDraft(name: 'Crème fraîche'));
    await products.create(const ProductDraft(name: 'Cre\u0300me double'));
    await products.create(const ProductDraft(name: 'Reis'));
    for (final text in ['creme', 'CRÈME', 'cre\u0300me']) {
      expect(await names(ProductFilter(text: text)), [
        'Cre\u0300me double',
        'Crème fraîche',
      ], reason: text);
    }
  });

  test('asks when renaming to the name of another product', () async {
    final rice = await products.create(const ProductDraft(name: 'Reis'));
    final flour = await products.create(const ProductDraft(name: 'Mehl'));
    await newChanges();
    await expectLater(
      edit(flour, (_) => const ProductDraft(name: 'REIS', minStock: 1)),
      throwsA(
        isA<ProductNameExistsException>().having(
          (e) => e.existing.id,
          'existing',
          rice,
        ),
      ),
    );
    expect(await newChanges(), isEmpty);

    // Another case of the own name.
    await edit(flour, (_) => const ProductDraft(name: 'MEHL'));
    expect(await newChanges(), [
      [
        'product',
        flour,
        {'name': 'MEHL'},
      ],
    ]);

    final original = (await products.load(flour))!;
    await products.update(
      flour,
      original: original,
      draft: const ProductDraft(name: 'Reis'),
      allowSameName: true,
    );
    // The name is not changed any more.
    await edit(flour, (_) => const ProductDraft(name: 'Reis', minStock: 1));
    await edit(flour, (_) => const ProductDraft(name: 'reis', minStock: 1));
    expect(await names(), ['Reis', 'reis']);
  });

  test('renaming ignores deleted products', () async {
    final rice = await products.create(const ProductDraft(name: 'Reis'));
    await products.delete(rice);
    final flour = await products.create(const ProductDraft(name: 'Mehl'));
    await edit(flour, (_) => const ProductDraft(name: 'Reis'));
    expect(await names(), ['Reis']);
  });

  test(
    'reports the product deleted last if only those have the name',
    () async {
      const draft = ProductDraft(name: 'Reis');
      Matcher throwsDeleted(String id) => throwsA(
        isA<ProductNameDeletedException>().having(
          (e) => e.deleted.id,
          'deleted',
          id,
        ),
      );
      final ids = [
        for (var i = 0; i < 3; i++)
          await products.create(draft, allowSameName: true),
      ];
      // Every one is the last once, so the order of the ids does not matter.
      for (final id in ids) {
        await products.delete(id);
      }
      for (final id in ids) {
        await products.restore(id);
        await products.delete(id);
        await newChanges();
        await expectLater(products.create(draft), throwsDeleted(id));
        expect(await newChanges(), isEmpty);
      }

      // A product that is not deleted comes first.
      await products.restore(ids.first);
      await expectLater(
        products.create(draft),
        throwsA(
          isA<ProductNameExistsException>().having(
            (e) => e.existing.id,
            'existing',
            ids.first,
          ),
        ),
      );
      await products.delete(ids.first);
      // So does a deleted one that is still in use (F-14).
      usage.places[ids[1]] = {ProductUsePlace.storage};
      await expectLater(
        products.create(draft),
        throwsA(isA<ProductNameExistsException>()),
      );
      usage.places.clear();
      await products.create(draft, allowSameName: true);
      expect(await names(), ['Reis']);
    },
  );

  test('moves an EAN only with consent', () async {
    final rice = await products.create(
      const ProductDraft(name: 'Reis', eans: {_ean1}),
    );
    final flour = await products.create(const ProductDraft(name: 'Mehl'));
    await newChanges();
    await expectLater(
      edit(flour, (old) => withEans(old, {_ean1})),
      throwsA(
        isA<EanTakenException>()
            .having((e) => e.ean, 'ean', _ean1)
            .having((e) => e.owner.name, 'owner', 'Reis'),
      ),
    );
    // Consent for another owner does not count.
    await expectLater(
      edit(
        flour,
        (old) => withEans(old, {_ean1}),
        moves: {(ean: _ean1, ownerId: 'x')},
      ),
      throwsA(isA<EanTakenException>()),
    );
    expect(await newChanges(), isEmpty);

    await edit(
      flour,
      (old) => withEans(old, {_ean1}),
      moves: {(ean: _ean1, ownerId: rice)},
    );
    expect(await newChanges(), [
      [
        'product_ean',
        _ean1,
        {'product_id': flour},
      ],
    ]);
    expect((await products.ownerOf(_ean1))!.id, flour);
    expect((await products.load(rice))!.eans, isEmpty);
  });

  test('removes an EAN and assigns it again', () async {
    final rice = await products.create(
      const ProductDraft(name: 'Reis', eans: {_ean1}),
    );
    final flour = await products.create(const ProductDraft(name: 'Mehl'));
    await newChanges();
    await edit(rice, (old) => withEans(old, {}));
    expect(await products.ownerOf(_ean1), isNull);
    await edit(rice, (old) => withEans(old, {_ean1}));
    await edit(rice, (old) => withEans(old, {}));
    await edit(flour, (old) => withEans(old, {_ean1}));
    expect(await newChanges(), [
      [
        'product_ean',
        _ean1,
        {'deleted': true},
      ],
      [
        'product_ean',
        _ean1,
        {'deleted': false},
      ],
      [
        'product_ean',
        _ean1,
        {'deleted': true},
      ],
      [
        'product_ean',
        _ean1,
        {'product_id': flour, 'deleted': false},
      ],
    ]);
  });

  test('the EAN of a deleted product is free, unless it is in use', () async {
    final rice = await products.create(
      const ProductDraft(name: 'Reis', eans: {_ean1, _ean2}),
    );
    await products.delete(rice);
    expect((await products.load(rice))!.eans, {_ean1, _ean2});
    expect(await products.ownerOf(_ean1), isNull);
    final flour = await products.create(
      const ProductDraft(name: 'Mehl', eans: {_ean1}),
    );
    expect((await products.ownerOf(_ean1))!.id, flour);

    // Used on another device at the same time (F-14).
    usage.places[rice] = {ProductUsePlace.shoppingList};
    expect((await products.ownerOf(_ean2))!.id, rice);
    await expectLater(
      edit(flour, (old) => withEans(old, {_ean1, _ean2})),
      throwsA(isA<EanTakenException>()),
    );
    usage.places.clear();
    await products.restore(rice);
    expect((await products.load(rice))!.eans, {_ean2});
  });

  test('deletes and restores', () async {
    final id = await products.create(const ProductDraft(name: 'Reis'));
    await newChanges();
    await products.delete(id);
    await products.delete(id);
    expect(await names(), isEmpty);
    expect(await names(const ProductFilter(isDeleted: true)), ['Reis']);
    await products.restore(id);
    await products.restore(id);
    expect(await names(), ['Reis']);
    expect(await names(const ProductFilter(isDeleted: true)), isEmpty);
    expect(await newChanges(), [
      [
        'product',
        id,
        {'deleted': true},
      ],
      [
        'product',
        id,
        {'deleted': false},
      ],
    ]);
  });

  test('a product in use cannot be deleted', () async {
    final id = await products.create(const ProductDraft(name: 'Reis'));
    await newChanges();
    usage.places[id] = {ProductUsePlace.storage};
    await expectLater(
      products.delete(id),
      throwsA(
        isA<ProductInUseException>().having((e) => e.places, 'places', {
          ProductUsePlace.storage,
        }),
      ),
    );
    expect(await newChanges(), isEmpty);
    expect(await names(), ['Reis']);
  });

  test('a deleted product in use is shown as not deleted', () async {
    final id = await products.create(const ProductDraft(name: 'Reis'));
    await products.delete(id);
    usage.places[id] = {ProductUsePlace.shoppingList};
    expect(await names(), ['Reis']);
    expect(await names(const ProductFilter(isDeleted: true)), isEmpty);
  });

  test('searches names and EANs', () async {
    await products.create(const ProductDraft(name: 'Äpfel', eans: {_ean1}));
    await products.create(const ProductDraft(name: 'Süßstoff 100%'));
    await products.create(const ProductDraft(name: 'Zimt'));
    await products.create(const ProductDraft(name: 'Birnen'));
    expect(await names(), ['Äpfel', 'Birnen', 'Süßstoff 100%', 'Zimt']);
    for (final (text, expected) in [
      ('apfel', ['Äpfel']),
      ('ÄPF', ['Äpfel']),
      ('suss', ['Süßstoff 100%']),
      ('süß', ['Süßstoff 100%']),
      ('0%', ['Süßstoff 100%']),
      ('%', ['Süßstoff 100%']),
      ('_', <String>[]),
      ('400638', ['Äpfel']),
      ('4 006381 333931', ['Äpfel']),
      ('100', ['Süßstoff 100%']),
      ('999', <String>[]),
    ]) {
      expect(await names(ProductFilter(text: text)), expected, reason: text);
    }
  });

  test('a removed EAN is not found, a new name is', () async {
    final id = await products.create(
      const ProductDraft(name: 'Reis', eans: {_ean1}),
    );
    await edit(id, (_) => const ProductDraft(name: 'Grieß'));
    expect(await names(const ProductFilter(text: _ean1)), isEmpty);
    expect(await names(const ProductFilter(text: 'griess')), ['Grieß']);
    expect(await names(const ProductFilter(text: 'reis')), isEmpty);
  });

  test('filters by category and keeps unknown codes', () async {
    await products.create(
      const ProductDraft(name: 'Reis', category: 'food_staples'),
    );
    await products.create(const ProductDraft(name: 'Ohne'));
    final id = await products.create(
      const ProductDraft(name: 'Neu', category: 'food_insects', unit: 'barrel'),
    );
    expect(await names(const ProductFilter(category: 'food_staples')), [
      'Reis',
    ]);
    expect(
      await names(
        const ProductFilter(category: ProductFilter.unknownCategories),
      ),
      ['Neu'],
    );
    expect(
      await names(const ProductFilter(category: ProductFilter.noCategory)),
      ['Ohne'],
    );
    await newChanges();
    await edit(
      id,
      (old) =>
          ProductDraft(name: 'Neuer', category: old.category, unit: old.unit),
    );
    final stored = (await products.load(id))!;
    expect(stored.category, 'food_insects');
    expect(stored.unit, 'barrel');
    expect(await newChanges(), [
      [
        'product',
        id,
        {'name': 'Neuer'},
      ],
    ]);
  });

  test('the list follows changes', () async {
    final lists = <List<String>>[];
    final subscription = products
        .watch(const ProductFilter(text: _ean1))
        .listen((list) => lists.add([for (final p in list) p.name]));
    await pumpEventQueue();
    final id = await products.create(const ProductDraft(name: 'Reis'));
    await pumpEventQueue();
    await edit(id, (old) => withEans(old, {_ean1}));
    await pumpEventQueue();
    expect(lists.first, isEmpty);
    expect(lists.last, ['Reis']);
    await subscription.cancel();
  });

  test('raw rows have the field names of the log', () {
    final columns = {
      for (final GeneratedColumn(:name) in database.products.$columns) name,
    };
    expect(columns, {
      'id',
      'name',
      'category',
      'unit',
      'package_quantity',
      'package_unit',
      'image_url',
      'min_stock',
      'max_stock',
      'stocked',
      'default_location_id',
      'deleted',
      'search_text',
    });
  });
}

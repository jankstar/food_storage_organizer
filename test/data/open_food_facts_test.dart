import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/app/app_version.dart';
import 'package:food_storage_organizer/data/ean/open_food_facts.dart';
import 'package:food_storage_organizer/data/ean/product_lookup.dart';
import 'package:food_storage_organizer/data/http/https_fetcher.dart';

import '../support/loopback.dart';

const _nutella = '3017620422003';

/// Real answers of December 2026.
String _fixture(String ean) =>
    File('test/data/fixtures/open_food_facts/$ean.json').readAsStringSync();

ProductSuggestion _read(Map<String, Object?> product) =>
    OpenFoodFactsLookup.suggestionOf(_nutella, product);

void main() {
  Future<LookupResult> ask(
    Object answer, {
    int status = 200,
    String ean = _nutella,
  }) async {
    final loopback = await Loopback.start((request) async {
      request.response.statusCode = status;
      request.response.add(
        answer is List<int> ? answer : utf8.encode('$answer'),
      );
    });
    final result = await OpenFoodFactsLookup(fetcher: loopback.fetcher)
        .byEan(ean);
    expect(loopback.requests, hasLength(1));
    return result;
  }

  test('address and headers of the one request', () async {
    final loopback = await Loopback.start((request) async {
      request.response.write(_fixture(_nutella));
    });
    await OpenFoodFactsLookup(fetcher: loopback.fetcher).byEan(_nutella);
    final request = loopback.requests.single;
    expect(loopback.targets.single.scheme, 'https');
    expect(loopback.targets.single.host, 'world.openfoodfacts.org');
    expect(request.method, 'GET');
    expect(request.uri.path, '/api/v3/product/$_nutella');
    expect(request.uri.queryParameters.keys, {'product_type', 'fields'});
    expect(request.uri.queryParameters['product_type'], 'all');
    expect(
      request.headers.value('user-agent'),
      'FoodStorage/$appVersion '
      '(https://github.com/jankstar/food_storage_organizer)',
    );
    final names = <String>{};
    request.headers.forEach((name, _) => names.add(name));
    expect(names, {
      'user-agent',
      'accept',
      'accept-encoding',
      'host',
      // Of the simulated server only.
      if (names.contains('connection')) 'connection',
      if (names.contains('content-length')) 'content-length',
    });
  });

  test('real answers', () async {
    for (final (ean, name, quantity, unit, domain) in [
      (_nutella, 'Nutella', 400000, 'g', 'openfoodfacts'),
      (
        '4000540000108',
        'Kölln Blütenzarte Haferflocken',
        500000,
        'g',
        'openfoodfacts',
      ),
      ('4001686301265', 'Haribo Goldbären', 200000, 'g', 'openfoodfacts'),
      (
        '8710447445990',
        'Monsavon Gel Douche Passion Bien Fruitée 300ml',
        300000,
        'ml',
        'openbeautyfacts',
      ),
    ]) {
      final result = await ask(_fixture(ean), ean: ean);
      final suggestion = (result as LookupFound).suggestion;
      expect(suggestion.name, name);
      expect(suggestion.packageQuantity, quantity);
      expect(suggestion.packageUnit, unit);
      expect(suggestion.imageUrl, startsWith('https://images.$domain.org/'));
      final page = 'https://world.$domain.org/product/$ean';
      expect('${suggestion.sourceUrl}', page);
      expect('${openFoodFactsPageOf(suggestion.imageUrl)}', page);
    }
    expect(
      await ask(_fixture('4006381999991'), status: 404, ean: '4006381999991'),
      isA<LookupUnknown>(),
    );
  });

  test('follows the redirect to a sister database only', () async {
    for (final (location, isFollowed) in [
      ('https://world.openbeautyfacts.org/api/v3/product/1', true),
      ('/api/v3/product/1', true),
      ('http://world.openbeautyfacts.org/api/v3/product/1', false),
      ('https://openfoodfacts.org.example.com/', false),
      ('https://example.com/', false),
    ]) {
      final loopback = await Loopback.start((request) async {
        if (request.uri.path.endsWith(_nutella)) {
          request.response.statusCode = 302;
          request.response.headers.set('location', location);
        } else {
          request.response.write(_fixture('8710447445990'));
        }
      });
      final result = await OpenFoodFactsLookup(fetcher: loopback.fetcher)
          .byEan(_nutella);
      expect(result is LookupFound, isFollowed, reason: location);
      expect(loopback.requests, hasLength(isFollowed ? 2 : 1));
    }
  });

  test('a redirect without end', () async {
    final loopback = await Loopback.start((request) async {
      request.response.statusCode = 302;
      request.response.headers.set('location', '/again');
    });
    expect(
      await OpenFoodFactsLookup(fetcher: loopback.fetcher).byEan(_nutella),
      isA<LookupFailed>(),
    );
    expect(loopback.requests, hasLength(4));
  });

  test('names (F-92)', () {
    for (final (product, name) in <(Map<String, Object?>, String?)>[
      ({}, null),
      ({'product_name': ' ', 'brands': ' , '}, null),
      ({'brands': 'Haribo'}, 'Haribo'),
      (
        {'brands': 'Haribo', 'product_name_de': 'Goldbären'},
        'Haribo Goldbären',
      ),
      ({'brands': 'HARIBO', 'product_name': 'Haribo Mix'}, 'Haribo Mix'),
      ({'brands': 'Ferrero,Nutella', 'product_name': 'nutella'}, 'nutella'),
      // Only whole words count.
      ({'brands': 'Ja', 'product_name': 'Jasminreis'}, 'Ja Jasminreis'),
      ({'brands': "D'Oro", 'product_name': 'Orsetti D’Oro'}, 'Orsetti D’Oro'),
      (
        {
          'product_name_de': '',
          'product_name': 'B',
          'generic_name_de': 'C',
          'generic_name': 'D',
        },
        'B',
      ),
      ({'generic_name_de': 'C', 'generic_name': 'D'}, 'C'),
      ({'generic_name': 'D  d'}, 'D d'),
      // Wrong types.
      (
        {
          'product_name_de': 5,
          'product_name': 'B',
          'brands': ['x'],
        },
        'B',
      ),
      ({'product_name': 'x' * 200}, 'x' * 120),
    ]) {
      expect(_read(product).name, name, reason: '$product');
    }
  });

  test('packages (F-92)', () {
    for (final (quantity, unit, expected) in <(Object?, Object?, Object?)>[
      (400, 'g', (400000, 'g')),
      ('1.5', 'kg', (1500, 'kg')),
      (0.75, 'l', (750, 'l')),
      (500.0, 'ml', (500000, 'ml')),
      (75, 'cl', (750000, 'ml')),
      ('33', ' CL ', (330000, 'ml')),
      (12, 'oz', null),
      (12, null, null),
      (null, 'g', null),
      (0, 'g', null),
      (-5, 'g', null),
      ('viel', 'g', null),
      ([1], 'g', null),
      (1, 5, null),
      (1e30, 'g', null),
      (999999999, 'cl', null),
    ]) {
      final suggestion = _read({
        'product_quantity': quantity,
        'product_quantity_unit': unit,
      });
      expect(
        suggestion.packageQuantity == null
            ? null
            : (suggestion.packageQuantity, suggestion.packageUnit),
        expected,
        reason: '$quantity $unit',
      );
    }
  });

  test('addresses of pictures', () {
    for (final (url, isUsed) in <(Object?, bool)>[
      ('https://images.openfoodfacts.org/a.jpg', true),
      ('http://images.openfoodfacts.org/a.jpg', false),
      ('https:///a.jpg', false),
      ('file:///a.jpg', false),
      ('', false),
      (7, false),
    ]) {
      expect(
        _read({'image_front_url': url}).imageUrl,
        isUsed ? url : null,
        reason: '$url',
      );
    }
    expect(openFoodFactsPageOf(null), isNull);
    expect(openFoodFactsPageOf('https://example.com/a.jpg'), isNull);
    expect(openFoodFactsPageOf('https://notopenfoodfacts.org/a.jpg'), isNull);
    expect(
      '${openFoodFactsPageOf('https://images.openfoodfacts.org/a.jpg')}',
      'https://world.openfoodfacts.org/',
    );
  });

  test('unknown only if the service says so (F-97)', () async {
    expect(await ask('not found', status: 404), isA<LookupFailed>());
    expect(await ask('', status: 404), isA<LookupFailed>());
    expect(await ask('{}', status: 404), isA<LookupFailed>());
  });

  test('overload, failures and answers that make no sense', () async {
    for (final status in [429, 503]) {
      expect(await ask('', status: status), isA<LookupBusy>());
    }
    for (final status in [400, 403, 500, 502]) {
      expect(
        await ask(_fixture(_nutella), status: status),
        isA<LookupFailed>(),
      );
    }
    for (final answer in <Object>[
      '{"result":',
      '[]',
      'null',
      '{"result":"product_found","product":{}}',
      '{"result":{"id":"product_found"}}',
      '{"result":{"id":"product_found"},"product":[]}',
      [0xFF, 0xFE, 0x00],
      ' ' * (256 * 1024 + 1),
    ]) {
      expect(await ask(answer), isA<LookupFailed>());
    }
    // Everything optional is missing.
    final empty = await ask('{"result":{"id":"product_found"},"product":{}}');
    expect((empty as LookupFound).suggestion.name, isNull);
  });

  test('a compressed answer that grows too large', () async {
    final loopback = await Loopback.start((request) async {
      request.response.headers.set('content-encoding', 'gzip');
      request.response.add(gzip.encode(List.filled(5000000, 32)));
    });
    expect(
      await OpenFoodFactsLookup(fetcher: loopback.fetcher).byEan(_nutella),
      isA<LookupFailed>(),
    );
  });

  test('no connection', () async {
    expect(
      await OpenFoodFactsLookup(fetcher: offlineFetcher()).byEan(_nutella),
      isA<LookupOffline>(),
    );
  });

  test('time runs out while waiting and in the middle of an answer', () async {
    for (final isStarted in [false, true]) {
      final loopback = await Loopback.start((request) async {
        if (isStarted) {
          request.response.contentLength = 100;
          request.response.write('{');
          await request.response.flush();
        }
        await Completer<void>().future;
      });
      await expectLater(
        loopback.fetcher.get(
          Uri.https('world.openfoodfacts.org', '/'),
          maxBytes: 1000,
          timeout: const Duration(milliseconds: 100),
        ),
        throwsA(isA<TimeoutException>()),
      );
    }
  });

  test('gives up after five seconds', () async {
    final loopback = await Loopback.start((_) => Completer<void>().future);
    final watch = Stopwatch()..start();
    expect(
      await OpenFoodFactsLookup(fetcher: loopback.fetcher).byEan(_nutella),
      isA<LookupTimeout>(),
    );
    expect(watch.elapsedMilliseconds, inInclusiveRange(4900, 6500));
    expect(loopback.requests, hasLength(1));
  });

  test('ends the request when cancelled', () async {
    final arrived = Completer<void>();
    final loopback = await Loopback.start((_) {
      arrived.complete();
      return Completer<void>().future;
    });
    final cancelled = Completer<void>();
    final request = loopback.fetcher.get(
      Uri.https('world.openfoodfacts.org', '/'),
      maxBytes: 1000,
      timeout: const Duration(seconds: 5),
      cancelled: cancelled.future,
    );
    final check = expectLater(request, throwsA(isA<FetchCancelledException>()));
    await arrived.future;
    cancelled.complete();
    await check;
  });

  test('refuses anything but https and a valid EAN', () async {
    final loopback = await Loopback.start((_) async {});
    await expectLater(
      loopback.fetcher.get(
        Uri.http('world.openfoodfacts.org', '/'),
        maxBytes: 1,
        timeout: const Duration(seconds: 1),
      ),
      throwsA(isA<FetchRefusedException>()),
    );
    expect(
      await OpenFoodFactsLookup(fetcher: loopback.fetcher).byEan('../1'),
      isA<LookupFailed>(),
    );
    expect(loopback.requests, isEmpty);
  });
}

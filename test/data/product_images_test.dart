import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/data/http/https_fetcher.dart';
import 'package:food_storage_organizer/data/images/product_images.dart';

import '../support/loopback.dart';

const _jpeg = [0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3];
const _png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1];
final _webp = [...'RIFF'.codeUnits, 1, 2, 3, 4, ...'WEBPVP8 '.codeUnits];
const _url = 'https://images.openfoodfacts.org/images/a.400.jpg';

void main() {
  late Directory folder;
  late DateTime now;
  setUp(() {
    folder = Directory.systemTemp.createTempSync('fso_images');
    now = DateTime.utc(2026, 12, 26);
  });
  tearDown(() => folder.deleteSync(recursive: true));

  StoredProductImages images(HttpsFetcher fetcher) => StoredProductImages(
    folder: () async => folder,
    fetcher: fetcher,
    now: () => now,
  );

  Future<Loopback> serve(List<int> bytes, {int status = 200}) =>
      Loopback.start((request) async {
        request.response.statusCode = status;
        request.response.add(bytes);
      });

  List<String> stored() => [
    for (final file in folder.listSync()) file.uri.pathSegments.last,
  ];

  test('loads once, then uses the copy without internet', () async {
    final loopback = await serve(_jpeg);
    final store = images(loopback.fetcher);
    final files = await Future.wait([
      for (var i = 0; i < 5; i++) store.load(_url, mayLoad: true),
    ]);
    expect({for (final file in files) file!.path}, hasLength(1));
    expect(files.first!.readAsBytesSync(), _jpeg);
    await store.load(_url, mayLoad: true);
    expect(loopback.requests, hasLength(1));
    expect(loopback.requests.single.headers.value('user-agent'), userAgent);

    // After the next start, without a connection or with the setting off.
    final offline = images(offlineFetcher());
    expect((await offline.load(_url, mayLoad: true))!.existsSync(), isTrue);
    expect(await offline.load(_url, mayLoad: false), isNotNull);
  });

  test('loads nothing while the setting is off', () async {
    final loopback = await serve(_jpeg);
    expect(await images(loopback.fetcher).load(_url, mayLoad: false), isNull);
    expect(loopback.requests, isEmpty);
  });

  test('accepts JPEG, PNG and WebP only', () async {
    for (final bytes in [_jpeg, _png, _webp]) {
      final store = images((await serve(bytes)).fetcher);
      expect(await store.load('$_url?${bytes[0]}', mayLoad: true), isNotNull);
    }
    expect(stored(), hasLength(3));
    for (final bytes in [
      'GIF89a'.codeUnits,
      '<html>'.codeUnits,
      '<svg/>'.codeUnits,
      <int>[],
      [0xFF, 0xD8],
    ]) {
      final store = images((await serve(bytes)).fetcher);
      expect(await store.load(_url, mayLoad: true), isNull);
    }
    final missing = images((await serve(_jpeg, status: 404)).fetcher);
    expect(await missing.load(_url, mayLoad: true), isNull);
    expect(stored(), hasLength(3));
  });

  test('up to 5 MB, with or without a named length', () async {
    const max = StoredProductImages.maxBytes;
    for (final (size, hasLength, isAccepted) in [
      (max, true, true),
      (max + 1, true, false),
      (max + 1, false, false),
    ]) {
      final loopback = await Loopback.start((request) async {
        if (hasLength) request.response.contentLength = size;
        request.response.add([
          ..._jpeg,
          ...List.filled(size - _jpeg.length, 0),
        ]);
      });
      final file = await images(loopback.fetcher)
          .load('$_url?$size$hasLength', mayLoad: true);
      expect(file != null, isAccepted, reason: '$size $hasLength');
    }
    expect(stored(), hasLength(1));
  });

  test('an interrupted download leaves nothing behind', () async {
    final loopback = await Loopback.start((request) async {
      final socket = await request.response.detachSocket(writeHeaders: false);
      socket.add('HTTP/1.1 200 OK\r\nContent-Length: 1000\r\n\r\n'.codeUnits);
      socket.add(_jpeg);
      await socket.flush();
      socket.destroy();
    });
    final store = images(loopback.fetcher);
    expect(await store.load(_url, mayLoad: true), isNull);
    expect(stored(), isEmpty);
    // Not again and again while scrolling.
    await store.load(_url, mayLoad: true);
    expect(loopback.requests, hasLength(1));
    now = now.add(const Duration(minutes: 1));
    await store.load(_url, mayLoad: true);
    expect(loopback.requests, hasLength(2));
  });

  test('redirects to https only', () async {
    for (final (location, isFollowed) in [
      ('https://static.example.com/b.jpg', true),
      ('http://static.example.com/b.jpg', false),
      ('file:///etc/hosts', false),
    ]) {
      final loopback = await Loopback.start((request) async {
        if (request.uri.path == '/b.jpg') {
          request.response.add(_jpeg);
        } else {
          request.response.statusCode = 301;
          request.response.headers.set('location', location);
        }
      });
      final file = await images(loopback.fetcher)
          .load('$_url?$location', mayLoad: true);
      expect(file != null, isFollowed, reason: location);
    }
    final loopback = await serve(_jpeg);
    final store = images(loopback.fetcher);
    for (final url in ['http://a.org/b.jpg', 'x', 'https://[']) {
      expect(await store.load(url, mayLoad: true), isNull);
    }
    expect(loopback.requests, isEmpty);
  });

  test('a few downloads at a time', () async {
    var running = 0;
    var most = 0;
    final loopback = await Loopback.start((request) async {
      running++;
      if (running > most) most = running;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      running--;
      request.response.add(_jpeg);
    });
    final store = images(loopback.fetcher);
    final files = await Future.wait([
      for (var i = 0; i < 20; i++) store.load('$_url?$i', mayLoad: true),
    ]);
    expect(files, everyElement(isNotNull));
    expect(most, lessThanOrEqualTo(4));
  });

  test('cleans up what belongs to no product', () async {
    final gate = Completer<void>();
    final loopback = await Loopback.start((request) async {
      if (request.uri.query == 'slow') await gate.future;
      request.response.add(_jpeg);
    });
    final store = images(loopback.fetcher);
    final used = (await store.load(_url, mayLoad: true))!;
    final unused = (await store.load('$_url?2', mayLoad: true))!;
    final part = File('${used.path}.part')..writeAsBytesSync([1]);
    final slow = store.load('$_url?slow', mayLoad: true);
    await pumpEventQueue();
    await store.cleanUp(() async => {_url, 'https://a.org/other.jpg'});
    expect(used.existsSync(), isTrue);
    expect(unused.existsSync(), isFalse);
    expect(part.existsSync(), isFalse);
    gate.complete();
    expect(await slow, isNotNull);
    // Nothing is deleted if the products cannot be read.
    await store.cleanUp(() async => throw StateError('closed'));
    expect(used.existsSync(), isTrue);
  });
}

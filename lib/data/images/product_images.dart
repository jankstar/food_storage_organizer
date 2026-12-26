import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/dart.dart';

import '../http/https_fetcher.dart';

/// Pictures of products from the internet.
abstract interface class ProductImages {
  /// The local copy of the picture at [url]. Without one it is loaded, if
  /// [mayLoad] is set. Null if there is none. Never throws.
  Future<File?> load(String url, {required bool mayLoad});
}

/// Keeps a copy of every picture in a folder of this device (F-101).
class StoredProductImages implements ProductImages {
  StoredProductImages({
    required this._folder,
    this._fetcher = const HttpsFetcher(),
    this._now = DateTime.now,
  });

  static const maxBytes = 5 * 1024 * 1024;
  static const _timeout = Duration(seconds: 30);
  static const _maxDownloads = 4;

  /// How long a failed address is left alone.
  static const _pause = Duration(minutes: 1);
  static const _partSuffix = '.part';

  final Future<Directory> Function() _folder;
  final HttpsFetcher _fetcher;
  final DateTime Function() _now;

  late final Future<Directory> _directory = _createFolder();
  final Map<String, Future<File?>> _loading = {};
  final Map<String, DateTime> _failed = {};
  int _downloads = 0;
  final List<Completer<void>> _waiting = [];

  Future<Directory> _createFolder() async =>
      (await _folder()).create(recursive: true);

  static String _nameOf(String url) => [
    for (final byte in const DartSha256().hashSync(url.codeUnits).bytes)
      byte.toRadixString(16).padLeft(2, '0'),
  ].join();

  @override
  Future<File?> load(String url, {required bool mayLoad}) async {
    try {
      final file = File('${(await _directory).path}/${_nameOf(url)}');
      // Only complete files have this name.
      if (file.existsSync()) return file;
      if (_loading[url] case final loading?) return await loading;
      if (!mayLoad) return null;
      final failed = _failed[url];
      if (failed != null && _now().difference(failed) < _pause) return null;
      final loading = _download(url, file);
      _loading[url] = loading;
      try {
        return await loading;
      } finally {
        unawaited(_loading.remove(url));
      }
    } catch (_) {
      return null;
    }
  }

  Future<File?> _download(String url, File file) async {
    if (_downloads >= _maxDownloads) {
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future;
    } else {
      _downloads++;
    }
    final part = File('${file.path}$_partSuffix');
    try {
      final body = await _fetcher.get(
        Uri.parse(url),
        maxBytes: maxBytes,
        timeout: _timeout,
        accept: 'image/jpeg, image/png, image/webp',
      );
      if (body.statusCode != HttpStatus.ok || !isPicture(body.bytes)) {
        throw const FetchRefusedException();
      }
      await part.writeAsBytes(body.bytes, flush: true);
      final result = await part.rename(file.path);
      _failed.remove(url);
      return result;
    } catch (_) {
      _failed[url] = _now();
      try {
        if (part.existsSync()) part.deleteSync();
      } on FileSystemException {
        // Removed when cleaning up.
      }
      return null;
    } finally {
      if (_waiting.isEmpty) {
        _downloads--;
      } else {
        _waiting.removeAt(0).complete();
      }
    }
  }

  /// Whether [bytes] start like a JPEG, PNG or WebP. The type named by the
  /// server is not reliable.
  static bool isPicture(Uint8List bytes) {
    bool has(int offset, List<int> expected) =>
        bytes.length >= offset + expected.length &&
        Iterable<int>.generate(expected.length)
            .every((i) => bytes[offset + i] == expected[i]);
    return has(0, const [0xFF, 0xD8, 0xFF]) ||
        has(0, const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) ||
        has(0, 'RIFF'.codeUnits) && has(8, 'WEBP'.codeUnits);
  }

  /// Deletes copies that belong to none of the products, and incomplete
  /// files. Files written after [usedUrls] was asked for stay.
  Future<void> cleanUp(Future<Set<String>> Function() usedUrls) async {
    try {
      final directory = await _directory;
      final files = directory.listSync().whereType<File>().toList();
      final used = {for (final url in await usedUrls()) _nameOf(url)};
      final loading = {for (final url in _loading.keys) _nameOf(url)};
      for (final file in files) {
        final name = file.uri.pathSegments.last;
        final id = name.replaceFirst(_partSuffix, '');
        if (loading.contains(id) || used.contains(name)) continue;
        await file.delete();
      }
    } catch (_) {
      // Tried again on the next start.
    }
  }
}

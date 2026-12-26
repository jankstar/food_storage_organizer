import 'dart:io';

import 'app_database.dart';

/// Complete copies of the database next to its file (A-15).
class DatabaseBackup {
  DatabaseBackup(this._database, {this._now = DateTime.now});

  /// Older copies are deleted.
  static const kept = 3;
  static const _marker = '.backup-';

  final AppDatabase _database;
  final DateTime Function() _now;

  /// Creates a copy. The database can be in use meanwhile: SQLite copies one
  /// consistent state. Throws if it fails; then no copy is left behind.
  Future<File> create() async {
    final source = await _source();
    var time = _now().toUtc();
    File file;
    do {
      final name = time.toIso8601String().replaceAll(RegExp('[^0-9TZ]'), '');
      file = File('${source.path}$_marker$name');
      time = time.add(const Duration(milliseconds: 1));
    } while (file.existsSync());
    try {
      await _database.customStatement('VACUUM INTO ?', [file.path]);
      if (file.lengthSync() == 0) {
        throw FileSystemException('Empty', file.path);
      }
    } catch (_) {
      await discard(file);
      rethrow;
    }
    return file;
  }

  /// Deletes a copy made by [create] that is not needed.
  Future<void> discard(File file) async {
    try {
      if (file.existsSync()) await file.delete();
    } on FileSystemException {
      // One copy too many does no harm.
    }
  }

  /// Deletes all but the newest copies.
  Future<void> prune() async {
    final source = await _source();
    final copies = [
      for (final entry in source.parent.listSync())
        if (entry is File && entry.path.startsWith('${source.path}$_marker'))
          entry,
    ]..sort((a, b) => b.path.compareTo(a.path));
    for (final file in copies.skip(kept)) {
      await discard(file);
    }
  }

  Future<File> _source() async {
    final rows = await _database.customSelect('PRAGMA database_list').get();
    final path = rows
        .firstWhere((row) => row.read<String>('name') == 'main')
        .read<String?>('file');
    if (path == null || path.isEmpty) {
      throw const FileSystemException('The database has no file');
    }
    return File(path);
  }
}

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Pure libraries without files, network or user interface.
const _allowed = [
  'dart:async',
  'dart:collection',
  'dart:convert',
  'dart:math',
  'dart:typed_data',
];

final _directive = RegExp(
  r'''^\s*(?:import|export|part)\s+(?!of\b)(.*?);''',
  multiLine: true,
  dotAll: true,
);
final _uri = RegExp(r'''['"]([^'"]+)['"]''');

/// Imports of [source] that sync_core must not have (A-04).
List<String> forbiddenImports(String source) => [
  for (final directive in _directive.allMatches(source))
    for (final uri in _uri.allMatches(directive[1]!))
      if (!_allowed.contains(uri[1]) &&
          (uri[1]!.contains(':') || uri[1]!.contains('..')))
        uri[1]!,
];

void main() {
  test('sync_core depends on nothing else', () {
    final files = Directory('lib/sync_core')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));
    expect(files, isNotEmpty);
    for (final file in files) {
      expect(
        forbiddenImports(file.readAsStringSync()),
        isEmpty,
        reason: file.path,
      );
    }
  });

  test('the check finds forbidden imports', () {
    expect(
      forbiddenImports('''
import 'dart:convert';
import 'dart:io';
import 'package:drift/drift.dart';
import "package:flutter/widgets.dart" show Widget;
import 'timestamp.dart';
import 'timestamp.dart'
    if (dart.library.ui) '../data/db/app_database.dart';
export '../core/time_format.dart';
'''),
      [
        'dart:io',
        'package:drift/drift.dart',
        'package:flutter/widgets.dart',
        '../data/db/app_database.dart',
        '../core/time_format.dart',
      ],
    );
  });
}

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Texts that are not shown, or are the same in every language.
const _allowed = {
  'lib/app/app_theme.dart': {'Food Storage'},
  'lib/app/test_household.dart': {
    '7d0f4c52-6b1e-4a7e-9a35-2f8c1b6e0d94',
    '00000000-0000-4000-8000-00000000f50a',
    'fso TEST issuer, protects nothing',
    'FOREIGN_DEVICE',
  },
};

final _comment = RegExp(r'^\s*//.*$', multiLine: true);
final _directive = RegExp(r'^(?:import|export|part)\s[^;]*;', multiLine: true);
final _literal = RegExp(
  r"'((?:\\.|[^'\\\n])*)'"
  r'|"((?:\\.|[^"\\\n])*)"',
);
final _interpolation = RegExp(r'\$\{[^}]*\}|\$\w+');
final _letter = RegExp(r'\p{L}', unicode: true);

/// String literals of [source] that contain letters of their own.
List<String> fixedTexts(String source) => [
  for (final match in _literal.allMatches(
    source.replaceAll(_comment, '').replaceAll(_directive, ''),
  ))
    if ((match[1] ?? match[2]!).replaceAll(_interpolation, '') case final text
        when _letter.hasMatch(text))
      text,
];

List<File> _dartFiles(List<String> folders) => [
  for (final folder in folders)
    ...Directory(folder)
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart')),
];

void main() {
  test('the user interface has no fixed texts', () {
    final files = _dartFiles(['lib/app', 'lib/features', 'lib/core/widgets']);
    expect(files, isNotEmpty);
    for (final file in files) {
      expect(
        fixedTexts(file.readAsStringSync())
            .toSet()
            .difference(_allowed[file.path] ?? {}),
        isEmpty,
        reason: file.path,
      );
    }
  });

  test('the check finds fixed texts', () {
    expect(
      fixedTexts('''
import 'package:a/a.dart';
// It's a comment.
Text('Gerät');
Text("offline seit \$time");
Text('\$ending, \${peer.label} – 1');
'''),
      ['Gerät', 'offline seit '],
    );
  });

  test('logic and network do not know the translations', () {
    for (final file in _dartFiles([
      'lib/data',
      'lib/network',
      'lib/sync_core',
    ])) {
      expect(
        file.readAsStringSync(),
        isNot(contains('l10n/')),
        reason: file.path,
      );
    }
  });
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final _placeholder = RegExp(r'\{\s*(\w+)\s*[,}]');

Map<String, String> _messages(String language) {
  final json = jsonDecode(
    File('lib/l10n/app_$language.arb').readAsStringSync(),
  ) as Map<String, Object?>;
  expect(json['@@locale'], language);
  return {
    for (final MapEntry(:key, :value) in json.entries)
      if (!key.startsWith('@')) key: value! as String,
  };
}

Set<String> _placeholders(String message) => {
  for (final match in _placeholder.allMatches(message)) match[1]!,
};

void main() {
  test('both languages have the same keys and placeholders', () {
    final german = _messages('de');
    final english = _messages('en');
    expect(german, isNotEmpty);
    expect(english.keys.toSet(), german.keys.toSet());
    for (final key in german.keys) {
      expect(german[key]!.trim(), isNotEmpty, reason: key);
      expect(english[key]!.trim(), isNotEmpty, reason: key);
      expect(
        _placeholders(english[key]!),
        _placeholders(german[key]!),
        reason: key,
      );
    }
  });
}

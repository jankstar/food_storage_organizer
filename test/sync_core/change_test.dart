import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/sync_core/change.dart';

void main() {
  Map<String, Object?> example() => {
    'dev': 'geräte-id',
    'nr': 418,
    'ts': '001798216000123:00000:geräte-id',
    'type': 'shopping_item',
    'id': 'uuid',
    'fields': {'quantity': 2000, 'status': 'in_cart'},
  };

  test('survives the way to JSON and back', () {
    final change = Change.tryParse(jsonDecode(jsonEncode(example())))!;
    expect(change.number, 418);
    expect(change.timestamp.millis, 1798216000123);
    expect(change.objectId, 'uuid');
    expect(change.toJson(), example());
  });

  test('keeps unknown types and fields', () {
    final json = {
      ...example(),
      'type': 'recipe',
      'fields': {
        'new': [
          1,
          {'a': null},
        ],
        'ratio': 1.5,
        'note': null,
      },
    };
    expect(Change.tryParse(json)!.toJson(), json);
  });

  test('malformed changes', () {
    for (final change in <Map<String, Object?>>[
      {'nr': 0},
      {'nr': '1'},
      {'nr': 1.5},
      {'dev': null},
      {'dev': 'other'},
      {'ts': 'yesterday'},
      {'type': ''},
      {'id': ''},
      {'id': 7},
      {'fields': null},
      {'fields': <Object?>[]},
    ]) {
      expect(
        Change.tryParse({...example(), ...change}),
        isNull,
        reason: '$change',
      );
    }
    for (final key in example().keys) {
      expect(Change.tryParse(example()..remove(key)), isNull, reason: key);
    }
    for (final json in [null, 1, 'x', <Object?>[]]) {
      expect(Change.tryParse(json), isNull);
    }
  });

  test('fields cannot be changed afterwards', () {
    final change = Change.tryParse(example())!;
    expect(() => change.fields['quantity'] = 1, throwsUnsupportedError);
  });
}

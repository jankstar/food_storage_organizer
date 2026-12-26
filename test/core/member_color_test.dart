import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/core/member_color.dart';
import 'package:food_storage_organizer/features/household/member_avatar.dart';

void main() {
  test('every member gets the next free colour, then from the start', () {
    final used = <String>[];
    for (final color in [...MemberColor.values, ...MemberColor.values]) {
      expect(MemberColor.next(used), color);
      used.add(color.code);
    }
    // A colour that became free, and one of a newer version.
    expect(MemberColor.next(['blue', 'orange', 'gold']), MemberColor.green);
  });

  test('initials', () {
    expect(initialsOf('Anna'), 'A');
    expect(initialsOf('  anna  maria berg '), 'AB');
    expect(initialsOf('Österreich'), 'Ö');
    expect(initialsOf('👩‍🍳 Koch'), '👩‍🍳K');
    expect(initialsOf(''), '');
  });
}

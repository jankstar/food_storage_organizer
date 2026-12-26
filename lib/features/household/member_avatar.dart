import 'package:material_ui/material_ui.dart';

import '../../core/member_color.dart';
import '../../core/names.dart';

/// First letters of up to two words of a name.
String initialsOf(String name) {
  final words = normalizeName(name).split(' ');
  return [
    for (final word in {words.first, words.last})
      if (word.isNotEmpty) word.characters.first.toUpperCase(),
  ].join();
}

/// Stands for the picture of a member. Decoration only, since the name is
/// always next to it.
class MemberAvatar extends StatelessWidget {
  const MemberAvatar({super.key, required this.name, required this.color});

  final String name;

  /// Code of a [MemberColor]. Unknown ones are shown in grey.
  final String color;

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: switch (MemberColor.fromCode(color)) {
        MemberColor.blue => Colors.blue,
        MemberColor.green => Colors.green,
        MemberColor.orange => Colors.orange,
        MemberColor.purple => Colors.purple,
        MemberColor.teal => Colors.teal,
        MemberColor.red => Colors.red,
        MemberColor.brown => Colors.brown,
        MemberColor.pink => Colors.pink,
        null => Colors.grey,
      },
      brightness: Theme.of(context).brightness,
    );
    return ExcludeSemantics(
      child: CircleAvatar(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        // The circle does not grow with the font size.
        child: MediaQuery.withNoTextScaling(child: Text(initialsOf(name))),
      ),
    );
  }
}

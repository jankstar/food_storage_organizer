import 'package:material_ui/material_ui.dart';

import 'category.dart';

/// Color and symbol of a group. The color is never the only hint.
extension CategoryStyle on CategoryGroup {
  IconData get icon => switch (this) {
    CategoryGroup.food => Icons.restaurant,
    CategoryGroup.home => Icons.cleaning_services,
    CategoryGroup.care => Icons.spa,
    CategoryGroup.medicine => Icons.medication,
    CategoryGroup.office => Icons.edit,
    CategoryGroup.energy => Icons.local_gas_station,
    CategoryGroup.tech => Icons.devices_other,
    CategoryGroup.other => Icons.widgets,
  };

  /// Readable on the surface of the light or the dark theme.
  Color color(Brightness brightness) {
    final (light, dark) = switch (this) {
      CategoryGroup.food => (0xFF2E7D32, 0xFF81C784),
      CategoryGroup.home => (0xFF6D4C41, 0xFFBCAAA4),
      CategoryGroup.care => (0xFF7B1FA2, 0xFFCE93D8),
      CategoryGroup.medicine => (0xFF756000, 0xFFFFF176),
      CategoryGroup.office => (0xFF01689B, 0xFF81D4FA),
      CategoryGroup.energy => (0xFFC62828, 0xFFEF9A9A),
      CategoryGroup.tech => (0xFFA84300, 0xFFFFB74D),
      CategoryGroup.other => (0xFF616161, 0xFFBDBDBD),
    };
    return Color(brightness == Brightness.light ? light : dark);
  }
}

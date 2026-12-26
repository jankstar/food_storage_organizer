/// A storage location that every device has from the first start (F-31).
class DefaultLocation {
  const DefaultLocation(this.id, this.name, this.symbol);

  /// The same on all devices. Must never change.
  final String id;

  /// German name, as stored. The user interface translates it as long as the
  /// location was not renamed.
  final String name;
  final String symbol;
}

/// In the order in which they are shown.
const List<DefaultLocation> defaultLocations = [
  DefaultLocation('5b0c7a10-3f1e-4c52-9d6a-0f50a0000001', 'Keller', 'cellar'),
  DefaultLocation('5b0c7a10-3f1e-4c52-9d6a-0f50a0000002', 'Küche', 'kitchen'),
  DefaultLocation(
    '5b0c7a10-3f1e-4c52-9d6a-0f50a0000003',
    'Kühlschrank',
    'fridge',
  ),
  DefaultLocation(
    '5b0c7a10-3f1e-4c52-9d6a-0f50a0000004',
    'Kühlraum',
    'cold_room',
  ),
  DefaultLocation('5b0c7a10-3f1e-4c52-9d6a-0f50a0000005', 'Sonstiges', 'other'),
];

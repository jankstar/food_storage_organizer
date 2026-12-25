import 'timestamp.dart';

/// One entry of the change log: the new values of some fields of an object.
///
/// Object types and fields this version does not know are kept as they are
/// (S-43).
class Change {
  Change({
    required this.deviceId,
    required this.number,
    required this.timestamp,
    required this.type,
    required this.objectId,
    required Map<String, Object?> fields,
  }) : fields = Map.unmodifiable(fields);

  /// Device that made the change.
  final String deviceId;

  /// Counts the changes of a device without gaps, starting at 1 (S-40).
  final int number;
  final Timestamp timestamp;

  /// Kind of object, for example `shopping_item`.
  final String type;
  final String objectId;

  /// New values by field name, as in JSON.
  final Map<String, Object?> fields;

  /// Returns null if a value is missing or malformed.
  static Change? tryParse(Object? json) {
    if (json
        case {
          'dev': final String deviceId,
          'nr': final int number,
          'ts': final String ts,
          'type': final String type,
          'id': final String objectId,
          'fields': final Map<String, Object?> fields,
        }
        when number >= 1 && type.isNotEmpty && objectId.isNotEmpty) {
      final timestamp = Timestamp.tryParse(ts);
      if (timestamp == null || timestamp.deviceId != deviceId) return null;
      return Change(
        deviceId: deviceId,
        number: number,
        timestamp: timestamp,
        type: type,
        objectId: objectId,
        fields: fields,
      );
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    'dev': deviceId,
    'nr': number,
    'ts': timestamp.toString(),
    'type': type,
    'id': objectId,
    'fields': fields,
  };
}

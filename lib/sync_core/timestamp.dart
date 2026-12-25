/// A point in time of the hybrid logical clock (S-41): milliseconds, counter
/// and device id. The order of the texts is the order of the timestamps.
class Timestamp implements Comparable<Timestamp> {
  Timestamp(this.millis, this.counter, this.deviceId) {
    RangeError.checkValueInInterval(millis, 0, maxMillis, 'millis');
    RangeError.checkValueInInterval(counter, 0, maxCounter, 'counter');
    if (deviceId.isEmpty) {
      throw ArgumentError.value(deviceId, 'deviceId', 'Empty');
    }
  }

  static const maxMillis = 999999999999999;
  static const maxCounter = 99999;

  static final _pattern = RegExp(r'^([0-9]{15}):([0-9]{5}):(.+)$');

  /// Milliseconds since 1970, UTC.
  final int millis;

  /// Tells timestamps of the same millisecond apart.
  final int counter;
  final String deviceId;

  /// Returns null if [text] is not a timestamp.
  static Timestamp? tryParse(String text) {
    final match = _pattern.firstMatch(text);
    if (match == null) return null;
    return Timestamp(int.parse(match[1]!), int.parse(match[2]!), match[3]!);
  }

  @override
  int compareTo(Timestamp other) => toString().compareTo(other.toString());

  @override
  bool operator ==(Object other) =>
      other is Timestamp &&
      other.millis == millis &&
      other.counter == counter &&
      other.deviceId == deviceId;

  @override
  int get hashCode => Object.hash(millis, counter, deviceId);

  /// The form that is stored and transmitted.
  @override
  String toString() =>
      '${'$millis'.padLeft(15, '0')}:${'$counter'.padLeft(5, '0')}:$deviceId';
}

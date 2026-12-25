import 'timestamp.dart';

/// Hybrid logical clock (S-41). Follows the system clock, but never runs
/// backwards and never falls behind a timestamp it has seen.
class HybridClock {
  /// [now] returns the milliseconds of the system clock. [last] is the highest
  /// timestamp known from before.
  HybridClock({required this.deviceId, required this._now, this._last});

  final String deviceId;
  final int Function() _now;
  Timestamp? _last;

  /// A new timestamp, later than all created or seen so far.
  Timestamp next() {
    final now = _now().clamp(0, Timestamp.maxMillis);
    final last = _last;
    final Timestamp next;
    if (last == null || now > last.millis) {
      next = Timestamp(now, 0, deviceId);
    } else if (last.counter < Timestamp.maxCounter) {
      next = Timestamp(last.millis, last.counter + 1, deviceId);
    } else {
      // Counter used up: borrow the next millisecond.
      next = Timestamp(last.millis + 1, 0, deviceId);
    }
    return _last = next;
  }

  /// Takes note of a timestamp of another device.
  void receive(Timestamp timestamp) {
    final last = _last;
    if (last == null || timestamp.compareTo(last) > 0) _last = timestamp;
  }
}

String _twoDigits(int value) => value.toString().padLeft(2, '0');

/// Local time such as "17:42".
String formatTime(DateTime time) {
  final local = time.toLocal();
  return '${_twoDigits(local.hour)}:${_twoDigits(local.minute)}';
}

/// Local time such as "17:42:05".
String formatTimeWithSeconds(DateTime time) =>
    '${formatTime(time)}:${_twoDigits(time.toLocal().second)}';

/// Duration such as "0,8 s", "42 s" or "3:12 min".
String formatDuration(Duration duration) {
  if (duration.inSeconds < 10) {
    final tenths = duration.inMilliseconds ~/ 100;
    return '${tenths ~/ 10},${tenths % 10} s';
  }
  if (duration.inMinutes < 1) return '${duration.inSeconds} s';
  return '${duration.inMinutes}:${_twoDigits(duration.inSeconds % 60)} min';
}

String _twoDigits(int value) => value.toString().padLeft(2, '0');

/// Local time such as "17:42".
String formatTime(DateTime time) {
  final local = time.toLocal();
  return '${_twoDigits(local.hour)}:${_twoDigits(local.minute)}';
}

/// Local time such as "17:42:05".
String formatTimeWithSeconds(DateTime time) =>
    '${formatTime(time)}:${_twoDigits(time.toLocal().second)}';

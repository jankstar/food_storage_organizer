import 'dart:collection';

import '../../core/time_format.dart';

class LogEntry {
  const LogEntry(this.time, this.message);

  final DateTime time;
  final String message;

  @override
  String toString() => '${formatTimeWithSeconds(time)}  $message';
}

/// Keeps the most recent events for the diagnostics page (B-70).
class EventLog {
  EventLog({required this._now});

  static const int capacity = 200;

  final DateTime Function() _now;
  final ListQueue<LogEntry> _entries = ListQueue();

  /// Entries, oldest first.
  List<LogEntry> get entries => List.unmodifiable(_entries);

  void add(String message) {
    if (_entries.length == capacity) _entries.removeFirst();
    _entries.add(LogEntry(_now(), message));
  }

  /// All entries as text, one per line, oldest first.
  String toText() => _entries.join('\n');
}

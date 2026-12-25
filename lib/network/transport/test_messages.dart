import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/dart.dart';

import '../signaling/signed_text.dart';
import 'sync_transport.dart';

enum TestResult {
  pending('gesendet, wartet auf Bestätigung'),
  unchanged('unverändert angekommen'),
  changed('verändert'),
  tooLong('zu lang, höchstens 16 KB'),
  failed('nicht gesendet');

  const TestResult(this.label);

  final String label;
}

/// Test messages of one device.
class TestRecord {
  /// Received texts, oldest first.
  final List<String> received = [];

  /// Outcome of the last message sent.
  TestResult? result;

  int? _id;
  String? _checksum;
}

/// Sends and confirms test messages on the diagnostics page (B-78).
class TestMessages {
  TestMessages({
    required this._transport,
    required this._log,
    required this._onChanged,
  }) {
    _subscription = _transport.messages.listen(_onMessage);
  }

  static const _maxReceived = 5;

  final SyncTransport _transport;
  final void Function(DeviceId device, String message) _log;
  final void Function() _onChanged;
  late final StreamSubscription<PeerMessage> _subscription;
  final Map<DeviceId, TestRecord> _records = {};
  int _lastId = 0;

  TestRecord? recordOf(DeviceId device) => _records[device];

  void dispose() => unawaited(_subscription.cancel());

  Future<void> sendText(DeviceId device, String text) =>
      _send(device, (id) => encodeTest(id, text));

  /// Sends a message of exactly [maxMessageLength] bytes with umlauts.
  Future<void> sendLarge(DeviceId device) => _send(device, encodeLargeTest);

  static Uint8List encodeTest(int id, String text) =>
      _encode({'type': 'test', 'id': id, 'text': text});

  static Uint8List encodeLargeTest(int id) {
    const pattern = 'Äpfel, Öl, Grüße, Süßes 🍎 ';
    final available = maxMessageLength - encodeTest(id, '').length;
    final patternLength = utf8.encode(pattern).length;
    final text =
        pattern * (available ~/ patternLength) +
        'x' * (available % patternLength);
    return encodeTest(id, text);
  }

  Future<void> _send(DeviceId device, Uint8List Function(int id) build) async {
    final record = _records[device] ??= TestRecord();
    final id = ++_lastId;
    final bytes = build(id);
    if (bytes.length > maxMessageLength) {
      record.result = TestResult.tooLong;
      _onChanged();
      return;
    }
    record
      .._id = id
      .._checksum = _checksumOf(bytes)
      ..result = TestResult.pending;
    _onChanged();
    try {
      await _transport.send(device, bytes);
      _log(device, 'Testnachricht mit ${bytes.length} Byte gesendet');
    } catch (_) {
      record.result = TestResult.failed;
      _onChanged();
    }
  }

  void _onMessage(PeerMessage message) {
    final device = message.sender;
    final json = decodeJsonObject(
      utf8.decode(message.bytes, allowMalformed: true),
    );
    switch (json) {
      case {'type': 'test', 'id': final int id, 'text': final String text}:
        final received = (_records[device] ??= TestRecord()).received;
        if (received.length == _maxReceived) received.removeAt(0);
        received.add(text);
        _log(
          device,
          'Testnachricht mit ${message.bytes.length} Byte empfangen',
        );
        // A failure ends the connection and is reported there.
        _transport
            .send(
              device,
              _encode({
                'type': 'test_ack',
                'id': id,
                'sha256': _checksumOf(message.bytes),
              }),
            )
            .ignore();
      case {
        'type': 'test_ack',
        'id': final int id,
        'sha256': final String checksum,
      }:
        final record = _records[device];
        // Only the last message is waiting for its confirmation.
        if (record == null || record._id != id) return;
        record._id = null;
        final result = record.result = checksum == record._checksum
            ? TestResult.unchanged
            : TestResult.changed;
        _log(device, 'Testnachricht ${result.label}');
      default:
        _log(device, 'unbekannte oder fehlerhafte Nachricht ignoriert');
    }
    _onChanged();
  }

  static String _checksumOf(List<int> bytes) => const DartSha256()
      .hashSync(bytes)
      .bytes
      .map((b) => b.toRadixString(16).padLeft(2, '0'))
      .join();

  static Uint8List _encode(Map<String, Object?> message) =>
      utf8.encode(jsonEncode(message));
}

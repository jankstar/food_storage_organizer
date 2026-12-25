import 'dart:typed_data';

/// Largest message content in bytes (S-20).
const int maxFrameLength = 256 * 1024;

/// A frame that must not be read. Ends the connection.
class FrameException implements Exception {
  const FrameException(this.length);

  final int length;

  @override
  String toString() => 'Invalid frame length $length';
}

/// Puts a 4 byte big endian length in front of [payload] (S-20).
Uint8List encodeFrame(List<int> payload) {
  if (payload.isEmpty || payload.length > maxFrameLength) {
    throw FrameException(payload.length);
  }
  final frame = Uint8List(4 + payload.length);
  ByteData.sublistView(frame).setUint32(0, payload.length);
  frame.setAll(4, payload);
  return frame;
}

/// Restores messages from TCP chunks of any size.
class FrameDecoder {
  final Uint8List _header = Uint8List(4);
  int _headerLength = 0;
  Uint8List? _payload;
  int _payloadLength = 0;

  /// Returns the messages completed by [chunk]. The length is checked before
  /// any content is read. Throws [FrameException] if it is not allowed;
  /// messages in front of it are still delivered.
  Iterable<Uint8List> add(Uint8List chunk) sync* {
    var offset = 0;
    while (offset < chunk.length) {
      final payload = _payload;
      if (payload == null) {
        _header[_headerLength++] = chunk[offset++];
        if (_headerLength < 4) continue;
        _headerLength = 0;
        final length = ByteData.sublistView(_header).getUint32(0);
        if (length == 0 || length > maxFrameLength) {
          throw FrameException(length);
        }
        _payload = Uint8List(length);
        _payloadLength = 0;
        continue;
      }
      final available = chunk.length - offset;
      final missing = payload.length - _payloadLength;
      final count = available < missing ? available : missing;
      payload.setRange(_payloadLength, _payloadLength + count, chunk, offset);
      _payloadLength += count;
      offset += count;
      if (_payloadLength == payload.length) {
        _payload = null;
        yield payload;
      }
    }
  }
}

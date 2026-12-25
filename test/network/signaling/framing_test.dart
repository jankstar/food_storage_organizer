import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/network/signaling/framing.dart';

void main() {
  late FrameDecoder decoder;
  setUp(() => decoder = FrameDecoder());

  Uint8List bytes(List<int> values) => Uint8List.fromList(values);

  test('writes the length as 4 bytes big endian', () {
    expect(encodeFrame([7, 8, 9]), [0, 0, 0, 3, 7, 8, 9]);
  });

  test('restores a message split into single bytes', () {
    final received = <Uint8List>[];
    for (final byte in encodeFrame([7, 8, 9])) {
      received.addAll(decoder.add(bytes([byte])));
    }
    expect(received, [
      [7, 8, 9],
    ]);
  });

  test('separates messages that arrive together', () {
    final second = encodeFrame([4, 5]);
    final chunk = [
      ...encodeFrame([1]),
      ...encodeFrame([2, 3]),
      ...second,
    ];
    expect(decoder.add(bytes(chunk.sublist(0, chunk.length - 1))), [
      [1],
      [2, 3],
    ]);
    expect(decoder.add(bytes([5])), [
      [4, 5],
    ]);
  });

  test('accepts the maximum length', () {
    final payload = Uint8List(maxFrameLength);
    expect(decoder.add(encodeFrame(payload)).single, hasLength(256 * 1024));
  });

  test('rejects a length that is too long before any content', () {
    final header = Uint8List(4);
    ByteData.sublistView(header).setUint32(0, maxFrameLength + 1);
    expect(() => decoder.add(header).toList(), throwsA(isA<FrameException>()));
    expect(
      () => encodeFrame(Uint8List(maxFrameLength + 1)),
      throwsA(isA<FrameException>()),
    );
  });

  test('rejects an empty message', () {
    expect(
      () => decoder.add(Uint8List(4)).toList(),
      throwsA(isA<FrameException>()),
    );
  });

  test('delivers messages in front of a broken one', () {
    final received = <Uint8List>[];
    expect(() {
      for (final payload in decoder.add(
        bytes([
          ...encodeFrame([1]),
          255,
          255,
          255,
          255,
        ]),
      )) {
        received.add(payload);
      }
    }, throwsA(isA<FrameException>()));
    expect(received, [
      [1],
    ]);
  });
}

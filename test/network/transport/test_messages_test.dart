import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/network/transport/sync_transport.dart';
import 'package:food_storage_organizer/network/transport/test_messages.dart';

import '../../support/fakes.dart';
import '../../support/memory_transport.dart';

void main() {
  late MemoryNetwork network;
  late MemoryTransport own;
  late MemoryTransport peer;
  late TestMessages ownMessages;
  late TestMessages peerMessages;
  final log = <String>[];

  setUp(() async {
    log.clear();
    network = MemoryNetwork();
    own = network.add(ownId);
    peer = network.add(peerId);
    TestMessages create(MemoryTransport transport) => TestMessages(
      transport: transport,
      log: (_, message) => log.add(message),
      onChanged: () {},
    );
    ownMessages = create(own);
    peerMessages = create(peer);
    await own.start();
    await peer.start();
  });

  tearDown(() {
    ownMessages.dispose();
    peerMessages.dispose();
  });

  test('the large message has exactly 16,384 bytes with every id', () {
    for (final id in [1, 9, 10, 12345, 999999999]) {
      final bytes = TestMessages.encodeLargeTest(id);
      expect(bytes, hasLength(16384));
      final text = (jsonDecode(utf8.decode(bytes)) as Map)['text'] as String;
      expect(text, contains('Süßes'));
      expect(text, contains('🍎'));
    }
  });

  test('umlauts and emoji arrive unchanged', () async {
    const text = 'Äpfel, Öl, Grüße 🍎👩‍🍳 "\\\n';
    await ownMessages.sendText(peerId, text);
    await pumpEventQueue();
    expect(peerMessages.recordOf(ownId)!.received, [text]);
    expect(ownMessages.recordOf(peerId)!.result, TestResult.unchanged);
    expect(log.join(), isNot(contains('Äpfel')));

    await ownMessages.sendLarge(peerId);
    await pumpEventQueue();
    expect(ownMessages.recordOf(peerId)!.result, TestResult.unchanged);
    expect(peerMessages.recordOf(ownId)!.received, hasLength(2));
  });

  test('a changed message is noticed', () async {
    network.tamper = (message) =>
        utf8.encode(utf8.decode(message).replaceFirst('Äpfel', 'Birne'));
    await ownMessages.sendText(peerId, 'Äpfel');
    await pumpEventQueue();
    expect(ownMessages.recordOf(peerId)!.result, TestResult.changed);
  });

  test('too long, or no connection', () async {
    await ownMessages.sendText(peerId, 'ä' * 8192);
    expect(ownMessages.recordOf(peerId)!.result, TestResult.tooLong);
    await peer.stop();
    await ownMessages.sendText(peerId, 'x');
    expect(ownMessages.recordOf(peerId)!.result, TestResult.failed);
  });

  test('foreign confirmations and malformed messages are ignored', () async {
    await ownMessages.sendText(peerId, 'x');
    for (final message in [
      '{"type":"test_ack","id":99,"sha256":"x"}',
      '{"type":"test_ack"}',
      '{"type":"test","id":"1","text":"x"}',
      '{"type":"test","id":1}',
      '{"type":"unknown"}',
      '[]',
      'x',
    ]) {
      await peer.send(ownId, utf8.encode(message));
    }
    await pumpEventQueue();
    expect(ownMessages.recordOf(peerId)!.result, TestResult.unchanged);
    expect(ownMessages.recordOf(peerId)!.received, isEmpty);
  });

  test('memory transport reports connections and their end', () async {
    final states = <PeerState>[];
    own.peers.listen(states.add);
    await peer.stop();
    await peer.start();
    await pumpEventQueue();
    expect(states.first, isA<PeerDisconnected>());
    expect(states.last, isA<PeerConnected>());
    await expectLater(own.send('nobody', const []), throwsStateError);
  });
}

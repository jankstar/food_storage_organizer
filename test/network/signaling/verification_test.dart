import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/network/signaling/connection.dart';
import 'package:food_storage_organizer/network/signaling/framing.dart';
import 'package:food_storage_organizer/network/signaling/handshake.dart';
import 'package:food_storage_organizer/network/signaling/handshake_result.dart';
import 'package:food_storage_organizer/network/signaling/signaling_message.dart';
import 'package:food_storage_organizer/network/signaling/tcp_listener.dart';
import 'package:food_storage_organizer/network/signaling/verification.dart';

import '../../support/fakes.dart';
import '../../support/identities.dart';

class _MemoryConnection extends FakeConnection {
  final incoming = StreamController<Uint8List>();
  final sent = <int>[];

  @override
  Stream<Uint8List> get input => incoming.stream;

  @override
  void send(List<int> bytes) => sent.addAll(bytes);
}

void main() {
  late TestKeys keys;
  setUp(() async => keys = await TestKeys.create());

  Future<Handshake> handshake(String deviceId, {bool foreign = false}) async =>
      Handshake(
        identity: await keys.identity(
          deviceId,
          issuerKey: foreign ? (await TestKeys.create()).issuer : null,
        ),
        issuers: keys.issuers,
        checkDevice: (_) => DeviceCheck.accepted,
      );

  testWidgets('a silent peer times out after 10 seconds', (tester) async {
    final connection = _MemoryConnection();
    final ownHandshake = await handshake(ownId);
    HandshakeResult? result;
    unawaited(
      HandshakeVerification(
        connection,
        ownHandshake,
      ).result.then((r) => result = r),
    );
    expect(connection.sent, isNotEmpty);
    await tester.pump(const Duration(milliseconds: 9900));
    expect(result, isNull);
    await tester.pump(const Duration(milliseconds: 100));
    expect(result, isA<Unfinished>());
    expect(connection.isClosed, isTrue);
  });

  test('closing, errors and bad lengths are no rejection', () async {
    final causes = <void Function(_MemoryConnection)>[
      (c) => c.incoming.close(),
      (c) => c.incoming.addError(Exception('reset')),
      (c) => c.incoming.add(Uint8List(4)),
      (c) => c.incoming.add(Uint8List.fromList([255, 0, 0, 0])),
      (c) => c.incoming.add(encodeFrame([1, 2, 3])),
    ];
    for (final cause in causes) {
      final connection = _MemoryConnection();
      final verification = HandshakeVerification(
        connection,
        await handshake(ownId),
      );
      cause(connection);
      expect(await verification.result, isA<Unfinished>());
      expect(connection.isClosed, isTrue);
    }
  });

  group('over sockets on localhost', () {
    Future<(HandshakeResult, HandshakeResult)> connect({
      required bool foreign,
    }) async {
      final server = await handshake(ownId);
      final client = await handshake(peerId, foreign: foreign);
      final incoming = Completer<HandshakeResult>();
      final listener = TcpPortListener();
      final port = await listener.open(
        onConnection: (connection) =>
            incoming.complete(HandshakeVerification(connection, server).result),
        onNotice: (_) {},
      );
      addTearDown(listener.close);
      final connection = await dialSocket('127.0.0.1', port).connection;
      final outgoing = HandshakeVerification(connection, client).result;
      return (await incoming.future, await outgoing);
    }

    test('trusted', () async {
      final (incoming, outgoing) = await connect(foreign: false);
      expect(incoming, isA<Trusted>());
      expect(outgoing, isA<Trusted>());
    });

    test('the connection stays open for further messages', () async {
      final incoming = Completer<HandshakeVerification>();
      final server = await handshake(ownId);
      final listener = TcpPortListener();
      final port = await listener.open(
        onConnection: (connection) =>
            incoming.complete(HandshakeVerification(connection, server)),
        onNotice: (_) {},
      );
      addTearDown(listener.close);
      final a = HandshakeVerification(
        await dialSocket('127.0.0.1', port).connection,
        await handshake(peerId),
      );
      final b = await incoming.future;
      expect(await a.result, isA<Trusted>());
      expect(await b.result, isA<Trusted>());

      // Sent without waiting, the first ones before anybody listens.
      final sdp = 'x' * 100000;
      a.channel
        ..send(Offer(sdp))
        ..send(const Candidate('1', mid: '0', line: 0));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final received = <SignalingMessage>[];
      final closed = Completer<HandshakeResult>();
      b.channel.listen(onMessage: received.add, onClosed: closed.complete);
      a.channel
        ..send(const Candidate('2', mid: '0', line: 0))
        ..send(const Done());
      // Still delivers what was sent before.
      await a.channel.finish();
      expect(await closed.future, isA<Unfinished>());
      expect(received.map((m) => m.type), [
        'offer',
        'candidate',
        'candidate',
        'done',
      ]);
      expect((received.first as Offer).sdp, sdp);
      expect(received.whereType<Candidate>().map((c) => c.candidate), [
        '1',
        '2',
      ]);
    });

    test('rejected', () async {
      // Repeated, because a reset connection would lose the error message.
      for (var i = 0; i < 10; i++) {
        final (incoming, outgoing) = await connect(foreign: true);
        expect((incoming as Rejected).reason, RejectReason.certificate);
        expect((outgoing as Rejected).reason, RejectReason.byPeer);
      }
    });
  });
}

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/network/signaling/handshake_result.dart';
import 'package:food_storage_organizer/network/signaling/signaling_message.dart';
import 'package:food_storage_organizer/network/transport/peer_session.dart';
import 'package:food_storage_organizer/network/transport/rtc_connection.dart';
import 'package:food_storage_organizer/network/transport/sync_transport.dart';

import '../../support/fakes.dart';

Candidate _candidate(String text) => Candidate(text, mid: '0', line: 0);

/// testWidgets is used for its simulated time.
void main() {
  late FakeChannel channel;
  late FakeNetwork net;
  late PeerSession session;
  late List<String> notices;
  late List<Uint8List> messages;
  late int opened;
  (DisconnectReason, RejectReason?)? end;

  PeerSession start({required bool isOfferer, CreateRtcConnection? createRtc}) {
    channel = FakeChannel();
    net = FakeNetwork();
    notices = [];
    messages = [];
    opened = 0;
    end = null;
    return session = PeerSession(
      isOfferer: isOfferer,
      channel: channel,
      createRtc: createRtc ?? net.createRtc,
      onOffer: (_) {},
      onOpen: (_) => opened++,
      onMessage: (_, bytes) => messages.add(bytes),
      onEnd: (_, reason, rejection) {
        expectSync(end, isNull, reason: 'ended twice');
        end = (reason, rejection);
      },
      onNotice: notices.add,
    )..start();
  }

  FakeRtc rtc() => net.connections.single;
  List<String> types() => [for (final m in channel.sent) m.type];
  List<Object?> sentTypes() => [
    for (final bytes in rtc().sent)
      (jsonDecode(utf8.decode(bytes)) as Map)['type'],
  ];

  Future<void> open(WidgetTester tester) async {
    start(isOfferer: true);
    await tester.pump();
    channel.receive(const Answer('peer answer'));
    await tester.pump();
    net.open();
    channel.receive(const Done());
    await tester.pump();
    expect(opened, 1);
  }

  testWidgets('the offerer sends offer, candidates and done', (tester) async {
    start(isOfferer: true);
    await tester.pump();
    rtc().events.onCandidate(_candidate('own'));
    expect(types(), ['offer', 'candidate']);
    channel.receive(const Answer('peer answer'));
    await tester.pump();
    net.open();
    expect(types(), ['offer', 'candidate', 'done']);
    expect(channel.isFinished, isFalse);
    channel.receive(const Done());
    await tester.pump();
    expect(channel.isFinished, isTrue);
    expect(session.isOpen, isTrue);
    await session.close();
  });

  testWidgets('candidates wait for the description on both sides', (
    tester,
  ) async {
    // Offerer: early candidate, then the answer, then a late one.
    start(isOfferer: true);
    await tester.pump();
    channel.receive(_candidate('early'));
    await tester.pump();
    expect(rtc().calls, ['createOffer']);
    channel
      ..receive(const Answer('peer answer'))
      ..receive(_candidate('late'));
    await tester.pump();
    expect(rtc().calls, [
      'createOffer',
      'acceptAnswer peer answer',
      'addCandidate early',
      'addCandidate late',
    ]);
    await session.close();

    // Answerer: the same, and own candidates follow the answer.
    start(isOfferer: false);
    channel.receive(_candidate('early'));
    await tester.pump();
    expect(net.connections, isEmpty);
    channel.receive(const Offer('peer offer'));
    await tester.pump();
    channel.receive(_candidate('late'));
    await tester.pump();
    expect(rtc().calls, [
      'acceptOffer peer offer',
      'addCandidate early',
      'addCandidate late',
    ]);
    expect(types(), ['answer']);
    await session.close();
  });

  testWidgets('own candidates never overtake the description', (tester) async {
    final gate = Completer<void>();
    late FakeRtc connection;
    start(
      isOfferer: true,
      createRtc: (events) async => connection = FakeRtc(events)..gate = gate,
    );
    await tester.pump();
    connection.events.onCandidate(_candidate('own'));
    expect(types(), isEmpty);
    gate.complete();
    await tester.pump();
    expect(types(), ['offer', 'candidate']);
    await session.close();
    expect(connection.isClosed, isTrue);
  });

  testWidgets('an unusable candidate does not end the setup', (tester) async {
    start(isOfferer: false);
    channel
      ..receive(const Offer('peer offer'))
      ..receive(_candidate('bad'))
      ..receive(_candidate('good'));
    await tester.pump();
    expect(rtc().calls.last, 'addCandidate good');
    expect(notices, hasLength(1));
    expect(end, isNull);
    await session.close();
  });

  testWidgets('unexpected offers and answers end the setup', (tester) async {
    for (final (isOfferer, sent) in [
      (true, [const Offer('x')]),
      (false, [const Answer('x')]),
      (false, [const Offer('x'), const Offer('x')]),
      (true, [const Answer('x'), const Answer('x')]),
    ]) {
      start(isOfferer: isOfferer);
      await tester.pump();
      sent.forEach(channel.receive);
      await tester.pump();
      expect(end, (DisconnectReason.setup, null));
      expect(net.openConnections, 0);
      expect(channel.isClosed, isTrue);
    }
  });

  testWidgets('the setup takes at most 15 seconds', (tester) async {
    for (final isOfferer in [true, false]) {
      start(isOfferer: isOfferer);
      await tester.pump(const Duration(milliseconds: 14900));
      expect(end, isNull);
      await tester.pump(const Duration(milliseconds: 100));
      expect(end, (DisconnectReason.setup, null));
      expect(channel.isFinished, isTrue);
      expect(net.openConnections, 0);
    }
  });

  testWidgets('a missing done closes signaling after 15 seconds only', (
    tester,
  ) async {
    start(isOfferer: true);
    await tester.pump();
    net.open();
    await tester.pump(const Duration(seconds: 15));
    expect(channel.isFinished, isTrue);
    expect(session.isOpen, isTrue);
    await session.close();
  });

  testWidgets('a refused message reports the rejection', (tester) async {
    start(isOfferer: true);
    await tester.pump();
    channel.closeByPeer(const Rejected(RejectReason.signature));
    await tester.pump();
    expect(end, (DisconnectReason.setup, RejectReason.signature));
    expect(net.openConnections, 0);
  });

  testWidgets('losing signaling matters only before the channel is open', (
    tester,
  ) async {
    start(isOfferer: true);
    await tester.pump();
    channel.closeByPeer();
    await tester.pump();
    expect(end, (DisconnectReason.setup, null));

    start(isOfferer: true);
    await tester.pump();
    net.open();
    channel.closeByPeer();
    await tester.pump();
    expect(end, isNull);
    await session.close();
  });

  testWidgets('closing while the native side is created releases it', (
    tester,
  ) async {
    final created = Completer<RtcConnection>();
    late RtcEvents events;
    start(
      isOfferer: true,
      createRtc: (e) {
        events = e;
        return created.future;
      },
    );
    await tester.pump();
    await session.close();
    final late = FakeRtc(events);
    created.complete(late);
    await tester.pump();
    expect(late.isClosed, isTrue);
    expect(late.calls, isEmpty);
    expect(end, isNull);
  });

  testWidgets('closing during a native call releases the connection', (
    tester,
  ) async {
    final gate = Completer<void>();
    late FakeRtc connection;
    start(
      isOfferer: false,
      createRtc: (events) async => connection = FakeRtc(events)..gate = gate,
    );
    channel.receive(const Offer('peer offer'));
    await tester.pump();
    await session.close();
    expect(connection.isClosed, isTrue);
    gate.complete();
    await tester.pump();
    expect(channel.sent, isEmpty);
    expect(end, isNull);
  });

  testWidgets('an error of the native side ends the setup', (tester) async {
    start(isOfferer: true, createRtc: (_) async => throw 'secret sdp');
    await tester.pump();
    expect(end, (DisconnectReason.setup, null));
    expect(notices.join(), isNot(contains('secret')));
  });

  testWidgets('ping after 10 seconds without sending', (tester) async {
    await open(tester);
    await tester.pump(const Duration(milliseconds: 9900));
    expect(sentTypes(), isEmpty);
    await tester.pump(const Duration(milliseconds: 100));
    expect(sentTypes(), ['ping']);
    await tester.pump(const Duration(seconds: 5));
    await session.send(utf8.encode('{"type":"test"}'));
    await tester.pump(const Duration(milliseconds: 9900));
    expect(sentTypes(), ['ping', 'test']);
    await tester.pump(const Duration(milliseconds: 100));
    expect(sentTypes(), ['ping', 'test', 'ping']);
    await session.close();
  });

  testWidgets('the end after 30 seconds of silence', (tester) async {
    await open(tester);
    await tester.pump(const Duration(seconds: 20));
    net.receive({'type': 'ping'});
    await tester.pump(const Duration(milliseconds: 29900));
    expect(end, isNull);
    await tester.pump(const Duration(milliseconds: 100));
    expect(end, (DisconnectReason.silence, null));
    expect(net.openConnections, 0);
    expect(messages, isEmpty);
  });

  testWidgets('bye is sent with its reason, then all is released', (
    tester,
  ) async {
    for (final reason in ByeReason.values) {
      await open(tester);
      unawaited(session.close(bye: reason));
      await tester.pump();
      expect(jsonDecode(utf8.decode(rtc().sent.last)), {
        'type': 'bye',
        'reason': reason.name,
      });
      await tester.pump(PeerSession.byeGrace);
      expect(net.openConnections, 0);
      expect(end, isNull);
    }
  });

  testWidgets('before the channel is open, bye takes the TCP connection', (
    tester,
  ) async {
    for (final isOfferer in [true, false]) {
      start(isOfferer: isOfferer);
      await tester.pump();
      unawaited(session.close(bye: ByeReason.user));
      expect((channel.sent.last as Bye).reason, ByeReason.user);
      await tester.pump();
      expect(channel.isFinished, isTrue);
      expect(net.openConnections, 0);

      start(isOfferer: isOfferer);
      await tester.pump();
      channel.receive(const Bye(ByeReason.user));
      await tester.pump();
      expect(end, (DisconnectReason.peer, null));
      expect(net.openConnections, 0);
    }
  });

  testWidgets('the reason of a received bye', (tester) async {
    for (final (bye, reason) in [
      ('user', DisconnectReason.peer),
      ('paused', DisconnectReason.paused),
      ('other', DisconnectReason.lost),
      (null, DisconnectReason.lost),
    ]) {
      await open(tester);
      net.receive({'type': 'bye', 'reason': bye});
      expect(end, (reason, null));
      expect(net.openConnections, 0);
    }
  });

  testWidgets('bad messages are ignored', (tester) async {
    await open(tester);
    final receive = rtc().events.onMessage;
    receive(null);
    receive(Uint8List(0));
    receive(Uint8List.fromList([0xff, 0xfe]));
    receive(utf8.encode('{"type":"test","text":"${'x' * maxMessageLength}"}'));
    for (final text in ['{', '[]', 'null', '1', '{}', '{"type":1}']) {
      receive(utf8.encode(text));
    }
    expect(notices, hasLength(10));
    expect(messages, isEmpty);
    expect(end, isNull);
    receive(utf8.encode('{"type":"new"}'));
    expect(messages, hasLength(1));
    await session.close();
  });

  testWidgets('sends up to 16 KB', (tester) async {
    await open(tester);
    await session.send(Uint8List(16384));
    expect(rtc().sent.last, hasLength(16384));
    await expectLater(session.send(Uint8List(16385)), throwsArgumentError);
    expect(end, isNull);

    rtc().sendError = Exception('closed');
    await expectLater(session.send(const [1]), throwsException);
    expect(end, (DisconnectReason.lost, null));
    await expectLater(session.send(const [1]), throwsStateError);
  });
}

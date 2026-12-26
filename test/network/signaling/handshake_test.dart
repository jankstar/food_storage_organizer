import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/network/discovery/service_txt.dart';
import 'package:food_storage_organizer/network/signaling/handshake.dart';
import 'package:food_storage_organizer/network/signaling/handshake_result.dart';
import 'package:food_storage_organizer/network/signaling/membership.dart';
import 'package:food_storage_organizer/network/signaling/signaling_message.dart';
import 'package:food_storage_organizer/network/signaling/signed_text.dart';

import '../../support/fakes.dart';
import '../../support/identities.dart';

void main() {
  late TestKeys keys;
  late DeviceIdentity own;
  late DeviceIdentity peer;

  setUp(() async {
    keys = await TestKeys.create();
    own = await keys.identity(ownId);
    peer = await keys.identity(peerId);
  });

  Handshake handshake(
    DeviceIdentity identity, {
    DeviceCheck check = DeviceCheck.accepted,
    int version = protocolVersion,
  }) => Handshake(
    identity: identity,
    checkDevice: (_) => check,
    version: version,
  );

  Map<String, dynamic> decode(Uint8List message) =>
      jsonDecode(utf8.decode(message)) as Map<String, dynamic>;
  Uint8List encode(Object? json) => utf8.encode(jsonEncode(json));

  Matcher rejected(RejectReason reason) =>
      isA<Rejected>().having((r) => r.reason, 'reason', reason);

  /// Signs a message as [peer] and hands it to [target].
  Future<HandshakeResult?> receiveSigned(
    Handshake target,
    Uint8List targetHello,
    Uint8List peerHello, {
    Map<String, Object?> change = const {},
    SimpleKeyPair? key,
  }) async {
    final body = {
      'type': 'ready',
      'manual': false,
      'from': peerId,
      'to': ownId,
      'nonceFrom': decode(peerHello)['nonce'],
      'nonceTo': decode(targetHello)['nonce'],
      'nr': 1,
      ...change,
    };
    final signed = await SignedText.sign(
      SigningPurpose.message,
      jsonEncode(body),
      key ?? peer.keyPair,
    );
    return (await target.receive(encode(signed.toJson()))).result;
  }

  /// A handshake of the own device that has accepted the hello of [peer].
  Future<(Handshake, Uint8List, Uint8List)> afterHello() async {
    final a = handshake(own);
    final helloA = a.hello();
    final helloB = handshake(peer).hello();
    expect((await a.receive(helloB)).result, isNull);
    return (a, helloA, helloB);
  }

  test('both sides trust each other', () async {
    final a = handshake(own);
    final b = handshake(peer);
    final readyA = await a.receive(b.hello());
    final readyB = await b.receive(a.hello());
    expect(readyA.result, isNull);
    expect((await a.receive(readyB.send.single)).result, isA<Trusted>());
    expect((await b.receive(readyA.send.single)).result, isA<Trusted>());
  });

  group('after both sides are trusted', () {
    const messages = <SignalingMessage>[
      Offer('sdp'),
      Answer('sdp'),
      Candidate('address', mid: '0', line: 0),
      Done(),
      Bye(ByeReason.user),
      Bye(ByeReason.paused),
    ];

    /// Two devices that trust each other.
    Future<(Handshake, Handshake)> trusted() async {
      final a = handshake(own);
      final b = handshake(peer);
      final readyA = await a.receive(b.hello());
      final readyB = await b.receive(a.hello());
      await a.receive(readyB.send.single);
      await b.receive(readyA.send.single);
      return (a, b);
    }

    test('messages arrive in both directions', () async {
      final (a, b) = await trusted();
      for (final message in messages) {
        for (final (from, to) in [(a, b), (b, a)]) {
          final step = await to.receive(await from.sign(message));
          expect(step.result, isNull);
          expect(step.message!.type, message.type);
          expect(step.message!.data, message.data);
        }
      }
    });

    for (final message in messages) {
      test(
        'a changed ${message.type} ${message.data['reason'] ?? ''} is rejected',
        () async {
          final (a, b) = await trusted();
          final json = decode(await a.sign(message));
          json['body'] = (json['body'] as String).replaceFirst(
            '"type"',
            '"extra":1,"type"',
          );
          final step = await b.receive(encode(json));
          expect(step.message, isNull);
          expect(step.result, rejected(RejectReason.signature));
        },
      );

      test(
        'a repeated or skipped ${message.type} ${message.data['reason'] ?? ''} is rejected',
        () async {
          var (a, b) = await trusted();
          final payload = await a.sign(message);
          expect((await b.receive(payload)).message, isNotNull);
          expect(
            (await b.receive(payload)).result,
            rejected(RejectReason.signature),
          );

          (a, b) = await trusted();
          await a.sign(message);
          final step = await b.receive(await a.sign(message));
          expect(step.message, isNull);
          expect(step.result, rejected(RejectReason.signature));
        },
      );
    }

    test('unknown or malformed content is no rejection', () {
      for (final json in <Map<String, Object?>>[
        {'type': 'pair_request'},
        {'type': 'bye', 'reason': 'other'},
        {'type': 'offer'},
        {'type': 'offer', 'sdp': 1},
        {'type': 'answer', 'sdp': ''},
        {'type': 'candidate', 'candidate': 'x', 'mid': null, 'line': 0},
        {'type': 'candidate', 'candidate': 'x', 'mid': '0', 'line': -1},
        {},
      ]) {
        expect(SignalingMessage.tryParse(json), isNull, reason: '$json');
      }
    });

    test('nothing is signed for a peer that is not trusted', () {
      expect(() => handshake(own).sign(const Done()), throwsStateError);
    });
  });

  test('ready without a valid "manual" is malformed, not rejected', () async {
    for (final value in [null, 'true', 1]) {
      final (a, helloA, helloB) = await afterHello();
      final result = await receiveSigned(
        a,
        helloA,
        helloB,
        change: {'manual': value},
      );
      expect(result, isA<Unfinished>());
    }
  });

  test('ready tells whether the user asked for the connection', () async {
    for (final isManual in [true, false]) {
      final a = Handshake(
        identity: own,
        checkDevice: (_) => DeviceCheck.accepted,
        isManual: (deviceId) => isManual && deviceId == peerId,
      );
      final b = handshake(peer);
      final readyA = await a.receive(b.hello());
      final readyB = await b.receive(a.hello());
      final resultB = (await b.receive(readyA.send.single)).result;
      expect((resultB as Trusted).isManual, isManual);
      final resultA = (await a.receive(readyB.send.single)).result;
      expect((resultA as Trusted).isManual, isFalse);
    }
  });

  test('a foreign device is rejected on both sides', () async {
    // Another founder with the same household id.
    final foreign = await (await TestKeys.create()).identity(peerId);
    final a = handshake(own);
    final b = handshake(foreign);
    final step = await a.receive(b.hello());
    expect(step.result, rejected(RejectReason.certificate));
    // It does not accept this household either.
    expect(
      (await b.receive(a.hello())).result,
      rejected(RejectReason.certificate),
    );
  });

  test('a removed device is rejected and told so (S-07)', () async {
    final a = Handshake(
      identity: own,
      checkDevice: (_) => DeviceCheck.accepted,
      isRemoved: (deviceId) => deviceId == peerId,
    );
    final b = handshake(peer);
    final step = await a.receive(b.hello());
    expect(step.result, rejected(RejectReason.certificate));
    expect(
      (await b.receive(step.send.single)).result,
      rejected(RejectReason.byPeer),
    );
  });

  test('another household is rejected', () async {
    final other = await (await TestKeys.create(householdHash: '0' * 16))
        .identity(peerId);
    expect(
      (await handshake(own).receive(handshake(other).hello())).result,
      rejected(RejectReason.certificate),
    );
  });

  test('another device than expected is rejected', () async {
    final a = handshake(own, check: DeviceCheck.mismatch);
    expect(
      (await a.receive(handshake(peer).hello())).result,
      rejected(RejectReason.deviceId),
    );
  });

  test('an unknown device is closed without an error message', () async {
    final a = handshake(own, check: DeviceCheck.unknown);
    final step = await a.receive(handshake(peer).hello());
    expect(step.result, isA<Unfinished>());
    expect(step.send, isEmpty);
  });

  test('a device rejected before is told so', () async {
    final a = handshake(own, check: DeviceCheck.alreadyRejected);
    final b = handshake(peer);
    final step = await a.receive(b.hello());
    expect(step.result, isA<Unfinished>());
    expect(
      (await b.receive(step.send.single)).result,
      rejected(RejectReason.byPeer),
    );
  });

  test('another protocol version is not a rejection', () async {
    final a = handshake(own);
    final b = handshake(peer, version: protocolVersion + 1);
    final step = await a.receive(b.hello());
    expect(step.result, isA<IncompatibleVersion>());
    expect(
      (await b.receive(step.send.single)).result,
      isA<IncompatibleVersion>(),
    );
  });

  test('a correct signed message is trusted', () async {
    final (a, helloA, helloB) = await afterHello();
    expect(await receiveSigned(a, helloA, helloB), isA<Trusted>());
  });

  test('a wrong signature is rejected', () async {
    final (a, helloA, helloB) = await afterHello();
    expect(
      await receiveSigned(a, helloA, helloB, key: own.keyPair),
      rejected(RejectReason.signature),
    );
  });

  test('a body changed after signing is rejected', () async {
    final a = handshake(own);
    final b = handshake(peer);
    await a.receive(b.hello());
    final ready = decode((await b.receive(a.hello())).send.single);
    ready['body'] = '${ready['body']} ';
    expect(
      (await a.receive(encode(ready))).result,
      rejected(RejectReason.signature),
    );
  });

  test('a message of an old connection is rejected', () async {
    final oldA = handshake(own);
    final oldB = handshake(peer);
    await oldA.receive(oldB.hello());
    final oldReady = (await oldB.receive(oldA.hello())).send.single;
    expect((await oldA.receive(oldReady)).result, isA<Trusted>());

    // Everything the peer sent is played back to a new connection.
    final a = handshake(own);
    await a.receive(oldB.hello());
    expect(
      (await a.receive(oldReady)).result,
      rejected(RejectReason.signature),
    );
  });

  test('a reflected message is rejected', () async {
    final a = handshake(own);
    final ready = (await a.receive(handshake(peer).hello())).send.single;
    expect((await a.receive(ready)).result, rejected(RejectReason.signature));
  });

  test('a reflected hello ends the connection', () async {
    final a = handshake(own);
    expect((await a.receive(a.hello())).result, isA<Unfinished>());
  });

  test('wrong number, sender or receiver is rejected', () async {
    const wrong = [
      ({'nr': 0}, RejectReason.signature),
      ({'nr': 2}, RejectReason.signature),
      ({'from': ownId}, RejectReason.deviceId),
      ({'to': peerId}, RejectReason.deviceId),
    ];
    for (final (change, reason) in wrong) {
      final (a, helloA, helloB) = await afterHello();
      expect(
        await receiveSigned(a, helloA, helloB, change: change),
        rejected(reason),
        reason: '$change',
      );
    }
  });

  test('malformed messages end the connection without rejection', () async {
    final malformed = <Uint8List>[
      Uint8List.fromList([0xff, 0xfe]),
      utf8.encode('{'),
      utf8.encode('[]'),
      utf8.encode('null'),
      encode({'type': 'offer'}),
      encode({'type': 'hello'}),
      encode({
        'type': 'hello',
        'v': protocolVersion,
        'nonce': 'AA==',
        'chain': null,
      }),
      encode({'type': 'error', 'reason': 'something new'}),
      encode({'type': 'error'}),
    ];
    for (final message in malformed) {
      final step = await handshake(own).receive(message);
      expect(step.result, isA<Unfinished>(), reason: '$message');
      final (a, _, _) = await afterHello();
      expect((await a.receive(message)).result, isA<Unfinished>());
    }
  });

  test('a signed message of unknown type ends the connection', () async {
    final (a, helloA, helloB) = await afterHello();
    expect(
      await receiveSigned(a, helloA, helloB, change: {'type': 'offer'}),
      isA<Unfinished>(),
    );
  });
}

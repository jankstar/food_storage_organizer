import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/network/discovery/peer.dart';
import 'package:food_storage_organizer/network/discovery/service_txt.dart';
import 'package:food_storage_organizer/network/pairing/invitation.dart';
import 'package:food_storage_organizer/network/pairing/pairing_cipher.dart';
import 'package:food_storage_organizer/network/pairing/pairing_guest.dart';
import 'package:food_storage_organizer/network/pairing/pairing_host.dart';
import 'package:food_storage_organizer/network/pairing/pairing_messages.dart';
import 'package:food_storage_organizer/network/signaling/membership.dart';
import 'package:food_storage_organizer/network/signaling/signed_text.dart';

import '../../support/fakes.dart';
import '../../support/identities.dart';

const _householdId = '7d0f4c52-6b1e-4a7e-9a35-2f8c1b6e0d94';
const _memberId = '7d0f4c52-6b1e-4a7e-9a35-000000000001';

Matcher _rejected(PairRejectReason reason) =>
    isA<GuestRejected>().having((s) => s.reason, 'reason', reason);

void main() {
  late DateTime now;
  late DeviceIdentity founder;
  late PairingHost host;
  late SimpleKeyPair guestKey;

  setUp(() async {
    now = DateTime.utc(2026, 12, 25, 17, 42);
    founder = await DeviceIdentity.found(
      deviceId: ownId,
      householdHash: householdHashOf(_householdId),
      keyPair: await Ed25519().newKeyPair(),
    );
    host = PairingHost(identity: founder, householdId: _householdId);
    guestKey = await Ed25519().newKeyPair();
  });

  Future<PairingGuest> guest(
    Invitation invitation, {
    String deviceId = peerId,
    SimpleKeyPair? keyPair,
    String name = 'iPhone von Ben',
  }) => PairingGuest.create(
    invitation: invitation,
    deviceId: deviceId,
    name: name,
    platform: PeerPlatform.ios,
    keyPair: keyPair ?? guestKey,
  );

  Future<Uint8List> accept(PairingHost host, {List<DeviceInfo>? devices}) =>
      host.accept(
        (request, certificate) async => (
          members: const [
            MemberInfo(id: _memberId, name: 'Anna', color: 'blue'),
          ],
          devices:
              devices ??
              [
                DeviceInfo(
                  id: request.deviceId,
                  publicKey: request.publicKey,
                  certificate: certificate,
                  addedBy: host.identity.deviceId,
                  memberId: _memberId,
                  name: request.name,
                  platform: request.platform,
                ),
              ],
        ),
      );

  Future<Uint8List> answerTo(PairingHost host, PairingGuest guest) async =>
      (await host.receive(await guest.request(), now) as HostAnswer).payload;

  test('a device joins and gets all it needs (S-05)', () async {
    final invitation = await host.invite(now);
    final joining = await guest(Invitation.tryParse(invitation.encode())!);
    final ask = await host.receive(await joining.request(), now) as HostAsk;
    expect(ask.request.deviceId, peerId);
    expect(ask.request.name, 'iPhone von Ben');
    expect(ask.request.platform, PeerPlatform.ios);
    expect(ask.request.publicKey, await guestKey.extractPublicKey());
    expect(host.request, ask.request);

    final step = await joining.receive(await accept(host)) as GuestAccepted;
    expect(step.accept.householdId, _householdId);
    expect(step.accept.founder.deviceId, ownId);
    expect(step.accept.chain, hasLength(2));
    expect(step.accept.members.single.name, 'Anna');
    expect(step.accept.devices.single.id, peerId);
    expect(host.invitation, isNull);
    expect(host.request, isNull);
  });

  test(
    'the second device admits a third, the founder knows its chain (S-48)',
    () async {
      Future<DeviceIdentity> admit(
        PairingHost host,
        String deviceId,
        SimpleKeyPair keyPair,
      ) async {
        final joining = await guest(
          await host.invite(now),
          deviceId: deviceId,
          keyPair: keyPair,
        );
        await host.receive(await joining.request(), now);
        final step = await joining.receive(await accept(host)) as GuestAccepted;
        return DeviceIdentity(
          deviceId: deviceId,
          householdHash: householdHashOf(step.accept.householdId),
          keyPair: keyPair,
          chain: step.accept.chain,
          founder: step.accept.founder,
        );
      }

      final second = await admit(host, peerId, guestKey);
      final third = await admit(
        PairingHost(identity: second, householdId: _householdId),
        smallerId,
        await Ed25519().newKeyPair(),
      );
      expect(third.chain, hasLength(3));
      final membership = await verifyChain(
        third.chain,
        founder: founder.founder,
        householdHash: founder.householdHash,
      );
      expect(membership?.deviceId, smallerId);
      expect(membership?.issuerId, peerId);
    },
  );

  test('nothing readable is sent, and every box has its own nonce', () async {
    final joining = await guest(await host.invite(now));
    final messages = <Uint8List>[];
    for (var i = 0; i < 3; i++) {
      final request = await joining.request();
      messages.add(request);
      await host.receive(request, now);
    }
    messages.add(await accept(host));
    final nonces = <String>{};
    for (final message in messages) {
      final text = utf8.decode(message);
      final json = jsonDecode(text) as Map<String, Object?>;
      expect(json.keys, ['type', 'box']);
      for (final content in ['Anna', 'Ben', ownId, peerId, _householdId]) {
        expect(text, isNot(contains(content)));
      }
      nonces.add(
        base64Encode(base64Decode(json['box']! as String).sublist(0, 12)),
      );
    }
    expect(nonces, hasLength(messages.length));
  });

  test('each direction has a key of its own (S-03)', () async {
    final cipher = await PairingCipher.create(List.filled(16, 1));
    final text = await SignedText.sign(SigningPurpose.message, 'x', guestKey);
    Map<String, Object?> read(Uint8List bytes) =>
        jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
    final request = read(await cipher.sealRequest(text));
    final reply = read(await cipher.sealReply('pair_accept', text));
    expect((await cipher.openRequest(request))?.body, 'x');
    expect((await cipher.openReply(reply))?.body, 'x');
    expect(await cipher.openReply(request), isNull);
    expect(await cipher.openRequest(reply), isNull);
    final other = await PairingCipher.create(List.filled(16, 2));
    expect(await other.openRequest(request), isNull);
  });

  test('an expired invitation is reported encrypted (S-02)', () async {
    final joining = await guest(await host.invite(now));
    now = now.add(const Duration(minutes: 4, seconds: 59));
    expect(await host.receive(await joining.request(), now), isA<HostAsk>());

    final late = await guest(await (host..end()).invite(now));
    now = now.add(const Duration(minutes: 5));
    expect(
      await late.receive(await answerTo(host, late)),
      _rejected(PairRejectReason.expired),
    );
    expect(host.invitation, isNull);
    expect(host.request, isNull);
  });

  test('an ended or replaced invitation has expired', () async {
    final first = await guest(await host.invite(now));
    final second = await guest(await host.invite(now));
    expect(
      await first.receive(await answerTo(host, first)),
      _rejected(PairRejectReason.expired),
    );
    expect(await host.end(), isNull);
    expect(
      await second.receive(await answerTo(host, second)),
      _rejected(PairRejectReason.expired),
    );
  });

  test('ending answers a waiting device', () async {
    final joining = await guest(await host.invite(now));
    await host.receive(await joining.request(), now);
    expect(
      await joining.receive((await host.end())!),
      _rejected(PairRejectReason.expired),
    );
  });

  test('an invitation is for one device', () async {
    final invitation = await host.invite(now);
    final first = await guest(invitation);
    final other = await guest(
      invitation,
      deviceId: smallerId,
      keyPair: await Ed25519().newKeyPair(),
    );
    await host.receive(await first.request(), now);
    final used = _rejected(PairRejectReason.used);
    expect(await other.receive(await answerTo(host, other)), used);
    // It does not take the place of the first one.
    expect(host.request?.deviceId, peerId);
    await accept(host);
    expect(await other.receive(await answerTo(host, other)), used);
    // The same device, but another attempt.
    final again = await guest(invitation);
    expect(await again.receive(await answerTo(host, again)), used);
  });

  test('declined', () async {
    final joining = await guest(await host.invite(now));
    await host.receive(await joining.request(), now);
    final declined = _rejected(PairRejectReason.declined);
    expect(await joining.receive(await host.decline()), declined);
    expect(host.invitation, isNull);
    // The answer got lost.
    expect(await joining.receive(await answerTo(host, joining)), declined);
  });

  test('a lost answer comes again while the invitation is valid', () async {
    final joining = await guest(await host.invite(now));
    await host.receive(await joining.request(), now);
    final answer = await accept(host);
    now = now.add(const Duration(minutes: 4));
    expect(await answerTo(host, joining), answer);
    expect(await joining.receive(answer), isA<GuestAccepted>());
    now = now.add(const Duration(minutes: 1));
    expect(
      await joining.receive(await answerTo(host, joining)),
      _rejected(PairRejectReason.expired),
    );
  });

  test('a device that starts again may still be admitted', () async {
    final invitation = await host.invite(now);
    await host.receive(await (await guest(invitation)).request(), now);
    final again = await guest(invitation, name: 'Neu');
    expect(await host.receive(await again.request(), now), isA<HostAsk>());
    expect(host.request?.name, 'Neu');
    expect(await again.receive(await accept(host)), isA<GuestAccepted>());
  });

  test('5 failures end the invitation (S-02)', () async {
    final invitation = await host.invite(now);
    final wrong = Invitation.create(
      householdId: _householdId,
      deviceId: ownId,
      publicKey: invitation.publicKey,
      expiresAt: invitation.expiresAt,
    );
    final stranger = await guest(wrong);
    for (var i = 1; i <= PairingHost.maxFailures; i++) {
      expect(host.invitation, isNotNull);
      expect(host.isLocked, isFalse);
      expect(
        await host.receive(await stranger.request(), now),
        isA<HostFailure>(),
      );
    }
    expect(host.isLocked, isTrue);
    expect(host.invitation, isNull);
    final joining = await guest(invitation);
    expect(
      await joining.receive(await answerTo(host, joining)),
      _rejected(PairRejectReason.expired),
    );
    await host.invite(now);
    expect(host.isLocked, isFalse);
  });

  test('failures of others do not disturb a waiting device', () async {
    final joining = await guest(await host.invite(now));
    await host.receive(await joining.request(), now);
    for (var i = 0; i < 9; i++) {
      await host.receive(utf8.encode('{"type":"pair_request"}'), now);
    }
    expect(host.request, isNotNull);
    expect(await joining.receive(await accept(host)), isA<GuestAccepted>());
  });

  test('changed requests fail', () async {
    final invitation = await host.invite(now);
    final request = await (await guest(invitation)).request();
    final json = jsonDecode(utf8.decode(request)) as Map<String, Object?>;
    final box = base64Decode(json['box']! as String);
    for (final position in [0, box.length ~/ 2, box.length - 1]) {
      await host.end();
      await host.invite(now);
      final changed = [...box]..[position] ^= 1;
      expect(
        await host.receive(
          utf8.encode(jsonEncode({...json, 'box': base64Encode(changed)})),
          now,
        ),
        isA<HostFailure>(),
      );
    }
    for (final text in [
      '',
      '[]',
      '{}',
      '{"type":"hello"}',
      '{"type":"pair_request","box":"AA=="}',
    ]) {
      expect(
        await host.receive(utf8.encode(text), now),
        isA<HostFailure>(),
        reason: text,
      );
    }
  });

  /// Requests of somebody who knows the invitation, but breaks the rules.
  test('the content of a request is checked', () async {
    final publicKey = base64Encode((await guestKey.extractPublicKey()).bytes);
    final valid = {
      'type': 'pair_request',
      'from': peerId,
      'to': ownId,
      'name': 'x',
      'pf': 'ios',
      'pub': publicKey,
      'nonce': base64Encode(List.filled(32, 1)),
    };
    Future<HostStep> send(
      Map<String, Object?> content, {
      SimpleKeyPair? keyPair,
      SigningPurpose purpose = SigningPurpose.message,
    }) async {
      await host.end();
      final invitation = await host.invite(now);
      final cipher = await PairingCipher.create(invitation.secret);
      return host.receive(
        await cipher.sealRequest(
          await SignedText.sign(
            purpose,
            jsonEncode(content),
            keyPair ?? guestKey,
          ),
        ),
        now,
      );
    }

    expect(await send(valid), isA<HostAsk>());
    // Somebody else's public key.
    expect(
      await send(valid, keyPair: await Ed25519().newKeyPair()),
      isA<HostFailure>(),
    );
    expect(
      await send(valid, purpose: SigningPurpose.certificate),
      isA<HostFailure>(),
    );
    for (final wrong in [
      {'to': smallerId},
      {'from': ownId},
      {'from': 'x'},
      {'name': ' '},
      {'name': 'x' * 121},
      {'pf': 'windows'},
      {'pub': 'AA=='},
      {'nonce': 'AA=='},
      {'type': 'pair_accept'},
    ]) {
      expect(
        await send({...valid, ...wrong}),
        isA<HostFailure>(),
        reason: '$wrong',
      );
    }
    // Characters that could disturb the question.
    await send({...valid, 'name': 'Ben\u202e\n x'});
    expect(host.request?.name, isNot(contains('\u202e')));
  });

  group('the joining device ignores', () {
    late Invitation invitation;
    late PairingGuest joining;
    setUp(() async {
      invitation = await host.invite(now);
      joining = await guest(invitation);
      await host.receive(await joining.request(), now);
    });

    test('changed answers and those of another attempt', () async {
      final answer = await accept(host);
      final json = jsonDecode(utf8.decode(answer)) as Map<String, Object?>;
      final box = base64Decode(json['box']! as String)..[40] ^= 1;
      for (final changed in [
        {...json, 'box': base64Encode(box)},
        {...json, 'type': 'pair_reject'},
        {'type': 'pair_accept'},
      ]) {
        expect(
          await joining.receive(utf8.encode(jsonEncode(changed))),
          isA<GuestIgnored>(),
        );
      }
      expect(await joining.receive(utf8.encode('x')), isA<GuestIgnored>());
      // A repeated answer belongs to the request with its random value.
      final other = await guest(invitation);
      expect(await other.receive(answer), isA<GuestIgnored>());
      expect(await joining.receive(answer), isA<GuestAccepted>());
    });

    test('its own request sent back', () async {
      expect(
        await joining.receive(await joining.request()),
        isA<GuestIgnored>(),
      );
    });

    /// An answer signed by [signer], with [chain] and [founder].
    Future<GuestStep> receive({
      required DeviceIdentity signer,
      List<SignedText>? chain,
      Founder? founder,
      String householdId = _householdId,
      String? listedId,
    }) async {
      final request = host.request!;
      final own = chain ?? await signer.admit(peerId, request.publicKey);
      final cipher = await PairingCipher.create(invitation.secret);
      return joining.receive(
        await cipher.sealReply(
          'pair_accept',
          await SignedText.sign(
            SigningPurpose.message,
            jsonEncode({
              ...PairAccept(
                householdId: householdId,
                chain: own,
                founder: founder ?? signer.founder,
                members: const [],
                devices: [
                  DeviceInfo(
                    id: listedId ?? peerId,
                    publicKey: request.publicKey,
                    certificate: own.first,
                    addedBy: signer.deviceId,
                  ),
                ],
              ).toJson(),
              'type': 'pair_accept',
              'from': ownId,
              'to': peerId,
              'nonce': request.nonce,
            }),
            signer.keyPair,
          ),
        ),
      );
    }

    test('answers without a valid chain (S-48)', () async {
      expect(await receive(signer: founder), isA<GuestAccepted>());
      final chain = await founder.admit(peerId, host.request!.publicKey);
      // Interrupted.
      expect(
        await receive(signer: founder, chain: [chain.first]),
        isA<GuestIgnored>(),
      );
      // Certificate of another device.
      expect(
        await receive(
          signer: founder,
          chain: await founder.admit(smallerId, host.request!.publicKey),
        ),
        isA<GuestIgnored>(),
      );
      expect(
        await receive(
          signer: founder,
          chain: await founder.admit(peerId, founder.founder.publicKey),
        ),
        isA<GuestIgnored>(),
      );
      // The own device is missing in the list.
      expect(
        await receive(signer: founder, listedId: smallerId),
        isA<GuestIgnored>(),
      );
      // Another household than in the invitation.
      expect(
        await receive(signer: founder, householdId: _memberId),
        isA<GuestIgnored>(),
      );
    });

    test('another founder with the same household id', () async {
      final other = await DeviceIdentity.found(
        deviceId: ownId,
        householdHash: founder.householdHash,
        keyPair: await Ed25519().newKeyPair(),
      );
      // Signed by a key that is not in the invitation.
      expect(await receive(signer: other), isA<GuestIgnored>());
      expect(
        await receive(signer: founder, founder: other.founder),
        isA<GuestIgnored>(),
      );
      expect(
        await receive(
          signer: founder,
          chain: await other.admit(peerId, host.request!.publicKey),
          founder: other.founder,
        ),
        isA<GuestIgnored>(),
      );
    });
  });

  test('a device at the end of the longest chain cannot admit', () async {
    var identity = founder;
    for (var i = 1; i < maxChainLength; i++) {
      identity = await admitted(
        identity,
        '${'$i'.padLeft(8, '0')}-0000-4000-8000-000000000000',
      );
    }
    final last = PairingHost(identity: identity, householdId: _householdId);
    final joining = await guest(await last.invite(now));
    await last.receive(await joining.request(), now);
    await expectLater(accept(last), throwsStateError);
  });

  test('if saving fails, the request keeps waiting', () async {
    final joining = await guest(await host.invite(now));
    await host.receive(await joining.request(), now);
    await expectLater(
      host.accept((_, _) async => throw StateError('disk full')),
      throwsStateError,
    );
    expect(host.request, isNotNull);
    expect(await joining.receive(await accept(host)), isA<GuestAccepted>());
  });
}

import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/network/discovery/service_txt.dart';
import 'package:food_storage_organizer/network/signaling/membership.dart';
import 'package:food_storage_organizer/network/signaling/signed_text.dart';

import '../../support/fakes.dart';
import '../../support/identities.dart';

String _id(int number) =>
    '${'$number'.padLeft(8, '0')}-0000-4000-8000-000000000000';

void main() {
  late TestKeys keys;
  setUp(() async => keys = await TestKeys.create());

  Future<bool> isValid(
    List<SignedText> chain, {
    Founder? founder,
    String? householdHash,
  }) async =>
      await verifyChain(
        chain,
        founder: founder ?? keys.founder.founder,
        householdHash: householdHash ?? household,
      ) !=
      null;

  test('the chain leads from a device to the founder', () async {
    final identity = await keys.identity(peerId);
    final membership = (await verifyChain(
      identity.chain,
      founder: identity.founder,
      householdHash: household,
    ))!;
    expect(membership.deviceId, peerId);
    expect(membership.householdHash, household);
    expect(membership.issuerId, issuerId);
    expect(membership.publicKey, await identity.keyPair.extractPublicKey());
    expect(await isValid(keys.founder.chain), isTrue);
    // Admitted by a device that was admitted itself.
    expect(await isValid((await admitted(identity, ownId)).chain), isTrue);
  });

  test('another founder with the same household id is foreign', () async {
    final other = await TestKeys.create();
    // Even the device id of the founder is the same.
    expect(other.founder.deviceId, keys.founder.deviceId);
    expect(await isValid((await other.identity(peerId)).chain), isFalse);
    expect(await isValid(other.founder.chain), isFalse);
  });

  test('an interrupted chain is not valid', () async {
    final second = await keys.identity(peerId);
    final third = await admitted(second, ownId);
    final [own, middle, root] = third.chain;
    for (final chain in <List<SignedText>>[
      [],
      [own],
      [own, middle],
      [own, root],
      [root, middle, own],
      [own, root, middle],
      [own, middle, root, root, own],
    ]) {
      expect(await isValid(chain), isFalse, reason: '${chain.length}');
    }
  });

  test('a link signed by somebody else is not valid', () async {
    final second = await keys.identity(peerId);
    final forged = await Membership(
      householdHash: household,
      deviceId: ownId,
      publicKey: await second.keyPair.extractPublicKey(),
      issuerId: issuerId,
    ).issue(second.keyPair);
    expect(await isValid([forged, ...keys.founder.chain]), isFalse);
  });

  test('at most 16 links', () async {
    var identity = keys.founder;
    for (var i = 1; i < maxChainLength; i++) {
      expect(identity.canAdmit, isTrue);
      identity = await admitted(identity, _id(i));
    }
    expect(identity.chain, hasLength(16));
    expect(await isValid(identity.chain), isTrue);
    expect(identity.canAdmit, isFalse);
    await expectLater(admitted(identity, _id(16)), throwsStateError);

    // Somebody ignores the limit.
    final keyPair = await Ed25519().newKeyPair();
    final certificate = await Membership(
      householdHash: household,
      deviceId: _id(16),
      publicKey: await keyPair.extractPublicKey(),
      issuerId: identity.deviceId,
    ).issue(identity.keyPair);
    final chain = [certificate, ...identity.chain];
    expect(await isValid(chain), isFalse);
    expect(parseChain([for (final c in chain) c.toJson()]), isNull);
  });

  test('changed content is not valid', () async {
    final [own, root] = (await keys.identity(peerId)).chain;
    final changed = own.body.replaceFirst(peerId, ownId);
    expect(await isValid([SignedText(changed, own.signature), root]), isFalse);
    // Same meaning, other bytes.
    expect(
      await isValid([SignedText('${own.body} ', own.signature), root]),
      isFalse,
    );
  });

  test('another household in any link is not valid', () async {
    final other = householdHashOf('other');
    final identity = await keys.identity(peerId);
    expect(await isValid(identity.chain, householdHash: other), isFalse);
    final certificate = await Membership(
      householdHash: other,
      deviceId: issuerId,
      publicKey: keys.founder.founder.publicKey,
      issuerId: issuerId,
    ).issue(keys.founder.keyPair);
    expect(await isValid([identity.chain.first, certificate]), isFalse);
  });

  test('a message signature is not valid for a certificate', () async {
    final [own, root] = (await keys.identity(peerId)).chain;
    final wrong = await SignedText.sign(
      SigningPurpose.message,
      own.body,
      keys.founder.keyPair,
    );
    expect(await isValid([wrong, root]), isFalse);
  });

  test('malformed content is not read', () {
    SignedText text(String body) => SignedText(body, List.filled(64, 0));
    for (final body in ['', '[]', '{}', '{"hh":1}', 'x']) {
      expect(Membership.tryParse(text(body)), isNull, reason: body);
    }
    expect(SignedText.tryParse({'body': 'x', 'sig': 'AA=='}), isNull);
    expect(SignedText.tryParse({'body': 'x', 'sig': '%'}), isNull);
    expect(
      SignedText.tryParse({'body': 1, 'sig': base64Encode(List.filled(64, 0))}),
      isNull,
    );
    for (final json in [
      null,
      'x',
      <Object?>[],
      [1],
      [null],
    ]) {
      expect(parseChain(json), isNull, reason: '$json');
    }
  });
}

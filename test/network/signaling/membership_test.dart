import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/app/test_household.dart';
import 'package:food_storage_organizer/network/discovery/service_txt.dart';
import 'package:food_storage_organizer/network/signaling/membership.dart';
import 'package:food_storage_organizer/network/signaling/signed_text.dart';

import '../../support/fakes.dart';
import '../../support/identities.dart';

void main() {
  late TestKeys keys;
  setUp(() async => keys = await TestKeys.create());

  Future<bool> isValid(
    SignedText certificate, {
    Map<String, SimplePublicKey>? issuers,
  }) async =>
      await Membership.tryParse(certificate)?.isValid(
        certificate,
        issuers: issuers ?? keys.issuers,
        expectedHouseholdHash: household,
      ) ??
      false;

  test('a certificate of a known issuer is valid', () async {
    final identity = await keys.identity(peerId);
    final membership = Membership.tryParse(identity.certificate)!;
    expect(membership.deviceId, peerId);
    expect(membership.householdHash, household);
    expect(membership.issuerId, issuerId);
    expect(membership.publicKey, await identity.keyPair.extractPublicKey());
    expect(await isValid(identity.certificate), isTrue);
  });

  test('an unknown issuer or another key is not valid', () async {
    final unknown = await keys.identity(peerId, issuedBy: ownId);
    expect(await isValid(unknown.certificate), isFalse);
    final otherKey = await keys.identity(
      peerId,
      issuerKey: await Ed25519().newKeyPair(),
    );
    expect(await isValid(otherKey.certificate), isFalse);
  });

  test('changed content is not valid', () async {
    final certificate = (await keys.identity(peerId)).certificate;
    final changed = certificate.body.replaceFirst(peerId, ownId);
    expect(await isValid(SignedText(changed, certificate.signature)), isFalse);
    // Same meaning, other bytes.
    expect(
      await isValid(SignedText('${certificate.body} ', certificate.signature)),
      isFalse,
    );
  });

  test('another household is not valid', () async {
    final other = await keys.identity(
      peerId,
      householdHash: householdHashOf('other'),
    );
    expect(await isValid(other.certificate), isFalse);
  });

  test('a message signature is not valid for a certificate', () async {
    final body = (await keys.identity(peerId)).certificate.body;
    final wrong = await SignedText.sign(
      SigningPurpose.message,
      body,
      keys.issuer,
    );
    expect(await isValid(wrong), isFalse);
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
  });

  test('the test household certifies own but not foreign devices', () async {
    final issuers = await testIssuers();
    for (final foreign in [false, true]) {
      final identity = await createTestIdentity(
        deviceId: peerId,
        householdHash: household,
        foreign: foreign,
      );
      expect(await isValid(identity.certificate, issuers: issuers), !foreign);
    }
  });
}

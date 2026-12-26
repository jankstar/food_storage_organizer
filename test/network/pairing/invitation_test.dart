import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/network/pairing/invitation.dart';

import '../../support/fakes.dart';

const _household = '7d0f4c52-6b1e-4a7e-9a35-2f8c1b6e0d94';

void main() {
  final invitation = Invitation.create(
    householdId: _household,
    deviceId: ownId,
    publicKey: SimplePublicKey(
      List.generate(32, (i) => i * 7),
      type: KeyPairType.ed25519,
    ),
    expiresAt: DateTime.utc(2026, 12, 25, 17, 42),
  );

  test('fixed bytes in Base64url behind FSO1: (S-01)', () {
    final text = invitation.encode();
    expect(text, matches(RegExp(r'^FSO1:[A-Za-z0-9_-]+$')));
    final bytes = base64Url.decode(base64Url.normalize(text.substring(5)));
    expect(bytes, hasLength(85));
    expect(bytes.first, 1);
    final read = Invitation.tryParse(text)!;
    expect(read.householdId, _household);
    expect(read.deviceId, ownId);
    expect(read.publicKey, invitation.publicKey);
    expect(read.secret, invitation.secret);
    expect(read.secret, hasLength(16));
    expect(read.expiresAt.isAtSameMomentAs(invitation.expiresAt), isTrue);
  });

  test('every invitation has another secret', () {
    final secrets = {
      for (var i = 0; i < 20; i++)
        base64Encode(
          Invitation.create(
            householdId: _household,
            deviceId: ownId,
            publicKey: invitation.publicKey,
            expiresAt: invitation.expiresAt,
          ).secret,
        ),
    };
    expect(secrets, hasLength(20));
  });

  test('line breaks and spaces do not matter', () {
    final text = invitation.encode();
    final wrapped = ' ${text.substring(0, 30)}\n ${text.substring(30)}\r\n';
    expect(Invitation.tryParse(wrapped)?.secret, invitation.secret);
  });

  test('anything else is no invitation', () {
    final text = invitation.encode();
    final bytes = base64Url.decode(base64Url.normalize(text.substring(5)));
    for (final other in [
      '',
      'FSO1:',
      'https://example.org',
      '4006381333931',
      text.substring(5),
      text.substring(0, text.length - 2),
      '${text}AAAA',
      'FSO1:%%%',
      text.replaceFirst('FSO1', 'FSO2'),
      // Another version of the content.
      'FSO1:${base64Url.encode([2, ...bytes.skip(1)])}',
      // The household id is no UUID.
      'FSO1:${base64Url.encode([1, ...List.filled(16, 0xff), ...bytes.skip(17)])}',
    ]) {
      expect(Invitation.tryParse(other), isNull, reason: other);
    }
  });
}

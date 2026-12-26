import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../discovery/peer.dart';
import '../discovery/service_txt.dart';
import '../signaling/membership.dart';
import '../signaling/signed_text.dart';
import 'invitation.dart';
import 'pairing_cipher.dart';
import 'pairing_messages.dart';

/// What a received message means.
sealed class GuestStep {
  const GuestStep();
}

class GuestAccepted extends GuestStep {
  const GuestAccepted(this.accept);

  final PairAccept accept;
}

class GuestRejected extends GuestStep {
  const GuestRejected(this.reason);

  final PairRejectReason reason;
}

/// The other device does not know the invitation. Not signed, so it is only a
/// hint.
class GuestRefused extends GuestStep {
  const GuestRefused();
}

/// Not a genuine answer to the request.
class GuestIgnored extends GuestStep {
  const GuestIgnored();
}

/// The side of the pairing that joins a household (S-03, S-05). Knows neither
/// sockets nor timers.
class PairingGuest {
  PairingGuest._(this.invitation, this._request, this._signed, this._cipher);

  static Future<PairingGuest> create({
    required Invitation invitation,
    required String deviceId,
    required String name,
    required PeerPlatform platform,
    required SimpleKeyPair keyPair,
    Random? random,
  }) async {
    final source = random ?? Random.secure();
    final request = PairRequest(
      deviceId: deviceId,
      name: name,
      platform: platform,
      publicKey: await keyPair.extractPublicKey(),
      nonce: base64Encode([
        for (var i = 0; i < requestNonceLength; i++) source.nextInt(256),
      ]),
    );
    return PairingGuest._(
      invitation,
      request,
      await SignedText.sign(
        SigningPurpose.message,
        jsonEncode(request.toJson(to: invitation.deviceId)),
        keyPair,
      ),
      await PairingCipher.create(invitation.secret),
    );
  }

  final Invitation invitation;
  final PairRequest _request;
  final SignedText _signed;
  final PairingCipher _cipher;

  /// The request, encrypted anew for every connection. The content stays the
  /// same, so a lost answer comes again.
  Future<Uint8List> request() => _cipher.sealRequest(_signed);

  Future<GuestStep> receive(Uint8List payload) async {
    final Map<String, Object?>? envelope;
    try {
      envelope = decodeJsonObject(utf8.decode(payload));
    } on FormatException {
      return const GuestIgnored();
    }
    if (envelope == null) return const GuestIgnored();
    final type = envelope['type'];
    if (type == 'error') return const GuestRefused();
    final signed = await _cipher.openReply(envelope);
    if (signed == null ||
        !await signed.verify(SigningPurpose.message, invitation.publicKey)) {
      return const GuestIgnored();
    }
    final body = decodeJsonObject(signed.body);
    if (body == null ||
        body['type'] != type ||
        body['from'] != invitation.deviceId ||
        body['to'] != _request.deviceId ||
        body['nonce'] != _request.nonce) {
      return const GuestIgnored();
    }
    switch (type) {
      case PairRejectReason.type:
        final reason = PairRejectReason.values.asNameMap()[body['reason']];
        return reason == null ? const GuestIgnored() : GuestRejected(reason);
      case PairAccept.type:
        final accept = PairAccept.tryParse(body);
        return accept != null && await _isValid(accept)
            ? GuestAccepted(accept)
            : const GuestIgnored();
      default:
        return const GuestIgnored();
    }
  }

  /// Checks everything this device will rely on from now on.
  Future<bool> _isValid(PairAccept accept) async {
    if (accept.householdId != invitation.householdId) return false;
    final own = await verifyChain(
      accept.chain,
      founder: accept.founder,
      householdHash: householdHashOf(accept.householdId),
    );
    if (own == null ||
        own.deviceId != _request.deviceId ||
        own.publicKey != _request.publicKey ||
        own.issuerId != invitation.deviceId ||
        accept.chain.length < 2) {
      return false;
    }
    final issuer = Membership.tryParse(accept.chain[1])!;
    return issuer.publicKey == invitation.publicKey &&
        accept.devices.any(
          (device) =>
              device.id == own.deviceId && device.publicKey == own.publicKey,
        );
  }
}

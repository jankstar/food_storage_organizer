import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../discovery/service_txt.dart';
import 'handshake_result.dart';
import 'membership.dart';
import 'signed_text.dart';

/// Whether the device named in a certificate may take part.
enum DeviceCheck {
  accepted,

  /// Not the device this connection was made for.
  mismatch,

  /// Not visible via mDNS yet (S-35).
  unknown,

  /// Rejected before and not reappeared since (S-29).
  alreadyRejected,
}

/// Messages to send, and the outcome once it is known.
class HandshakeStep {
  const HandshakeStep({this.send = const [], this.result});

  final List<Uint8List> send;
  final HandshakeResult? result;
}

/// Mutual check of two devices (S-21, S-28). Works the same on both sides and
/// knows neither sockets nor time.
class Handshake {
  Handshake({
    required this.identity,
    required this.issuers,
    required this.checkDevice,
    this.version = protocolVersion,
    Random? random,
  }) : _ownNonce = _createNonce(random ?? Random.secure());

  final DeviceIdentity identity;

  /// Public keys of the accepted issuers by device id.
  final Map<String, SimplePublicKey> issuers;
  final DeviceCheck Function(String deviceId) checkDevice;
  final int version;

  final String _ownNonce;
  String? _peerNonce;
  Membership? _peer;
  int _sent = 0;
  int _received = 0;
  bool _isDone = false;

  static const _nonceLength = 32;

  // Values of `reason` in an error message.
  static const _errorCertificate = 'certificate';
  static const _errorSignature = 'signature';
  static const _errorDevice = 'device';
  static const _errorRejected = 'rejected';
  static const _errorVersion = 'version';
  static const _errorProtocol = 'protocol';

  static String _createNonce(Random random) => base64Encode(
    List<int>.generate(_nonceLength, (_) => random.nextInt(256)),
  );

  /// First message of this side.
  Uint8List hello() => _encode({
    'type': 'hello',
    'v': version,
    'cert': identity.certificate.toJson(),
    'nonce': _ownNonce,
  });

  /// Handles one received message. Must not be called again before the
  /// returned future completes. Messages after the result are ignored.
  Future<HandshakeStep> receive(Uint8List payload) async {
    if (_isDone) return const HandshakeStep();
    final step = await _handle(payload);
    if (step.result != null) _isDone = true;
    return step;
  }

  Future<HandshakeStep> _handle(Uint8List payload) async {
    final Map<String, Object?>? message;
    try {
      message = decodeJsonObject(utf8.decode(payload));
    } on FormatException {
      return _protocolError();
    }
    if (message == null) return _protocolError();
    if (message['type'] == 'error') return _onError(message['reason']);
    if (_peer case final peer?) return _onSigned(message, peer);
    if (message['type'] == 'hello') return _onHello(message);
    return _protocolError();
  }

  Future<HandshakeStep> _onHello(Map<String, Object?> message) async {
    final peerVersion = message['v'];
    if (peerVersion is! int) return _protocolError();
    if (peerVersion != version) {
      return _fail(_errorVersion, const IncompatibleVersion());
    }
    final nonce = message['nonce'];
    final certificate = SignedText.tryParse(message['cert']);
    if (nonce is! String ||
        decodeBase64(nonce, length: _nonceLength) == null ||
        nonce == _ownNonce ||
        certificate == null) {
      return _protocolError();
    }

    final peer = Membership.tryParse(certificate);
    if (peer == null) {
      return _reject(_errorCertificate, RejectReason.certificate);
    }
    final check = checkDevice(peer.deviceId);
    // No error message: the peer tries again until mDNS has found it (S-35).
    if (check == DeviceCheck.unknown) {
      return const HandshakeStep(
        result: Unfinished('Gerät noch nicht gefunden'),
      );
    }
    if (check == DeviceCheck.alreadyRejected) {
      return _fail(_errorRejected, const Unfinished('bereits abgewiesen'));
    }
    final isValid = await peer.isValid(
      certificate,
      issuers: issuers,
      expectedHouseholdHash: identity.householdHash,
    );
    if (!isValid) return _reject(_errorCertificate, RejectReason.certificate);
    if (check == DeviceCheck.mismatch) {
      return _reject(_errorDevice, RejectReason.deviceId);
    }

    _peer = peer;
    _peerNonce = nonce;
    return HandshakeStep(send: [await _signed('ready')]);
  }

  Future<HandshakeStep> _onSigned(
    Map<String, Object?> message,
    Membership peer,
  ) async {
    final signed = SignedText.tryParse(message);
    if (signed == null) return _protocolError();
    if (!await signed.verify(SigningPurpose.message, peer.publicKey)) {
      return _reject(_errorSignature, RejectReason.signature);
    }
    final body = decodeJsonObject(signed.body);
    if (body == null) return _protocolError();
    if (body['from'] != peer.deviceId || body['to'] != identity.deviceId) {
      return _reject(_errorDevice, RejectReason.deviceId);
    }
    // A genuine signature that was not made for this place in this connection
    // is as good as none.
    if (body['nonceFrom'] != _peerNonce ||
        body['nonceTo'] != _ownNonce ||
        body['nr'] != ++_received) {
      return _reject(_errorSignature, RejectReason.signature);
    }
    if (body['type'] != 'ready') return _protocolError();
    return const HandshakeStep(result: Trusted());
  }

  HandshakeStep _onError(Object? reason) => HandshakeStep(
    result: switch (reason) {
      _errorCertificate ||
      _errorSignature ||
      _errorDevice ||
      _errorRejected => const Rejected(RejectReason.byPeer),
      _errorVersion => const IncompatibleVersion(),
      _ => const Unfinished('vom anderen Gerät beendet'),
    },
  );

  Future<Uint8List> _signed(String type) async {
    final signed = await SignedText.sign(
      SigningPurpose.message,
      jsonEncode({
        'type': type,
        'from': identity.deviceId,
        'to': _peer!.deviceId,
        'nonceFrom': _ownNonce,
        'nonceTo': _peerNonce,
        'nr': ++_sent,
      }),
      identity.keyPair,
    );
    return _encode(signed.toJson());
  }

  HandshakeStep _protocolError() =>
      _fail(_errorProtocol, const Unfinished('ungültige Nachricht'));

  HandshakeStep _reject(String error, RejectReason reason) =>
      _fail(error, Rejected(reason));

  HandshakeStep _fail(String error, HandshakeResult result) => HandshakeStep(
    send: [
      _encode({'type': 'error', 'reason': error}),
    ],
    result: result,
  );

  static Uint8List _encode(Map<String, Object?> message) =>
      utf8.encode(jsonEncode(message));
}

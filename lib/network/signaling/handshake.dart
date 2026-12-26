import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import '../discovery/service_txt.dart';
import 'handshake_result.dart';
import 'membership.dart';
import 'signaling_message.dart';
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
  const HandshakeStep({this.send = const [], this.result, this.message});

  final List<Uint8List> send;

  /// Set once the peer is trusted, and again if the connection has to end.
  final HandshakeResult? result;

  /// A verified message received after the peer was trusted.
  final SignalingMessage? message;
}

/// Mutual check of two devices (S-21, S-28). Works the same on both sides and
/// knows neither sockets nor time. Afterwards it signs and verifies the
/// messages that set up WebRTC.
class Handshake {
  Handshake({
    required this.identity,
    required this.checkDevice,
    this.isManual = _never,
    this.isRemoved = _never,
    this.version = protocolVersion,
    Random? random,
  }) : _ownNonce = _createNonce(random ?? Random.secure());

  final DeviceIdentity identity;

  final DeviceCheck Function(String deviceId) checkDevice;

  /// Whether the own user asked for the connection to this device (S-47).
  final bool Function(String deviceId) isManual;

  /// Whether the device is known to be removed from the household (S-07).
  final bool Function(String deviceId) isRemoved;
  final int version;

  final String _ownNonce;
  String? _peerNonce;
  Membership? _peer;
  SignedText? _peerCertificate;
  int _sent = 0;
  int _received = 0;
  bool _isTrusted = false;
  bool _isDone = false;

  static const _nonceLength = 32;

  // Values of `reason` in an error message.
  static const _errorCertificate = 'certificate';
  static const _errorSignature = 'signature';
  static const _errorDevice = 'device';
  static const _errorRejected = 'rejected';
  static const _errorVersion = 'version';
  static const _errorProtocol = 'protocol';

  static bool _never(String deviceId) => false;

  static String _createNonce(Random random) => base64Encode(
    List<int>.generate(_nonceLength, (_) => random.nextInt(256)),
  );

  /// First message of this side.
  Uint8List hello() => _encode({
    'type': 'hello',
    'v': version,
    'chain': [for (final link in identity.chain) link.toJson()],
    'nonce': _ownNonce,
  });

  /// Handles one received message. Must not be called again before the
  /// returned future completes. Messages after a failure are ignored.
  Future<HandshakeStep> receive(Uint8List payload) async {
    if (_isDone) return const HandshakeStep();
    final step = await _handle(payload);
    if (step.result case final result?) {
      result is Trusted ? _isTrusted = true : _isDone = true;
    }
    return step;
  }

  /// Signs [message] for the peer. Calls must not overlap, because the
  /// messages are numbered. Requires a trusted peer.
  Future<Uint8List> sign(SignalingMessage message) {
    if (!_isTrusted) throw StateError('The peer is not trusted');
    return _signed(message.type, message.data);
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
    final chain = parseChain(message['chain']);
    if (nonce is! String ||
        decodeBase64(nonce, length: _nonceLength) == null ||
        nonce == _ownNonce ||
        chain == null) {
      return _protocolError();
    }

    final peer = Membership.tryParse(chain.first);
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
    final isValid =
        await verifyChain(
          chain,
          founder: identity.founder,
          householdHash: identity.householdHash,
        ) !=
        null;
    if (!isValid || isRemoved(peer.deviceId)) {
      return _reject(_errorCertificate, RejectReason.certificate);
    }
    if (check == DeviceCheck.mismatch) {
      return _reject(_errorDevice, RejectReason.deviceId);
    }

    _peer = peer;
    _peerCertificate = chain.first;
    _peerNonce = nonce;
    return HandshakeStep(
      send: [
        await _signed('ready', {'manual': isManual(peer.deviceId)}),
      ],
    );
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
    if (!_isTrusted) {
      return switch (body) {
        {'type': 'ready', 'manual': final bool isManual} => HandshakeStep(
          result: Trusted(
            isManual: isManual,
            peer: peer,
            certificate: _peerCertificate,
          ),
        ),
        _ => _protocolError(),
      };
    }
    final content = SignalingMessage.tryParse(body);
    return content == null ? _protocolError() : HandshakeStep(message: content);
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

  Future<Uint8List> _signed(
    String type, [
    Map<String, Object?> data = const {},
  ]) async {
    final signed = await SignedText.sign(
      SigningPurpose.message,
      jsonEncode({
        ...data,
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

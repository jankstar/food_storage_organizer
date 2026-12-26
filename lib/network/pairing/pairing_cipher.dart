import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../signaling/signed_text.dart';

/// Encrypts the messages of one invitation (S-03): AES-256-GCM with a key of
/// its own for each direction, both derived from the secret with HKDF-SHA-256.
class PairingCipher {
  PairingCipher._(this._requestKey, this._replyKey);

  static final _aes = AesGcm.with256bits();
  static final _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);

  final SecretKey _requestKey;
  final SecretKey _replyKey;

  static Future<PairingCipher> create(List<int> secret) async {
    Future<SecretKey> derive(String info) =>
        _hkdf.deriveKey(secretKey: SecretKey(secret), info: utf8.encode(info));
    return PairingCipher._(
      await derive('fso/pair/1/request'),
      await derive('fso/pair/1/reply'),
    );
  }

  Future<Uint8List> sealRequest(SignedText message) =>
      _seal('pair_request', message, _requestKey);

  Future<SignedText?> openRequest(Map<String, Object?> envelope) =>
      _open(envelope, _requestKey);

  /// [type] is `pair_accept` or `pair_reject`.
  Future<Uint8List> sealReply(String type, SignedText message) =>
      _seal(type, message, _replyKey);

  Future<SignedText?> openReply(Map<String, Object?> envelope) =>
      _open(envelope, _replyKey);

  static Future<Uint8List> _seal(
    String type,
    SignedText message,
    SecretKey key,
  ) async {
    // The library draws a new random nonce for every call.
    final box = await _aes.encrypt(
      utf8.encode(jsonEncode(message.toJson())),
      secretKey: key,
    );
    return utf8.encode(
      jsonEncode({'type': type, 'box': base64Encode(box.concatenation())}),
    );
  }

  /// Returns null if the content was not encrypted with [key], or changed.
  static Future<SignedText?> _open(
    Map<String, Object?> envelope,
    SecretKey key,
  ) async {
    final text = envelope['box'];
    if (text is! String) return null;
    try {
      final box = SecretBox.fromConcatenation(
        base64Decode(text),
        nonceLength: _aes.nonceLength,
        macLength: _aes.macAlgorithm.macLength,
      );
      final clear = await _aes.decrypt(box, secretKey: key);
      return SignedText.tryParse(decodeJsonObject(utf8.decode(clear)));
    } on SecretBoxAuthenticationError {
      return null;
    } on FormatException {
      return null;
    } on ArgumentError {
      // Too short.
      return null;
    }
  }
}

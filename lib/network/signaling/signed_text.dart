import 'dart:convert';

import 'package:cryptography/cryptography.dart';

/// What a signature is made for. Keeps a signature of one kind from being
/// accepted as another (S-22).
enum SigningPurpose {
  message('fso/msg/1\n'),
  certificate('fso/cert/1\n');

  const SigningPurpose(this.prefix);

  final String prefix;
}

/// Text with an Ed25519 signature over exactly its bytes (S-22).
class SignedText {
  const SignedText(this.body, this.signature);

  /// The text as it was signed or received. Never rebuilt from parsed JSON.
  final String body;
  final List<int> signature;

  static final _algorithm = Ed25519();

  static List<int> _bytesOf(SigningPurpose purpose, String body) =>
      utf8.encode('${purpose.prefix}$body');

  static Future<SignedText> sign(
    SigningPurpose purpose,
    String body,
    SimpleKeyPair keyPair,
  ) async {
    final signature = await _algorithm.sign(
      _bytesOf(purpose, body),
      keyPair: keyPair,
    );
    return SignedText(body, signature.bytes);
  }

  Future<bool> verify(SigningPurpose purpose, SimplePublicKey key) async {
    // The library throws on wrong lengths.
    if (signature.length != 64 || key.bytes.length != 32) return false;
    return _algorithm.verify(
      _bytesOf(purpose, body),
      signature: Signature(signature, publicKey: key),
    );
  }

  Map<String, Object?> toJson() => {
    'body': body,
    'sig': base64Encode(signature),
  };

  /// Returns null if [json] does not have the expected form.
  static SignedText? tryParse(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final body = json['body'];
    final signature = decodeBase64(json['sig'], length: 64);
    if (body is! String || signature == null) return null;
    return SignedText(body, signature);
  }
}

/// Decodes [value], or returns null if it is not base64 of [length] bytes.
List<int>? decodeBase64(Object? value, {required int length}) {
  if (value is! String) return null;
  try {
    final bytes = base64Decode(value);
    return bytes.length == length ? bytes : null;
  } on FormatException {
    return null;
  }
}

/// Decodes [text] as a JSON object, or returns null.
Map<String, Object?>? decodeJsonObject(String text) {
  try {
    final json = jsonDecode(text);
    return json is Map<String, Object?> ? json : null;
  } on FormatException {
    return null;
  }
}

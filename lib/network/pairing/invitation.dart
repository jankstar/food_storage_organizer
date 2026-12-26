import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../../core/uuid.dart';

/// What the device that admits another one shows as QR code or text (S-01).
///
/// It contains a secret, so it must never reach the event log.
class Invitation {
  const Invitation({
    required this.householdId,
    required this.deviceId,
    required this.publicKey,
    required this.secret,
    required this.expiresAt,
  });

  /// Creates an invitation with a new secret.
  factory Invitation.create({
    required String householdId,
    required String deviceId,
    required SimplePublicKey publicKey,
    required DateTime expiresAt,
    Random? random,
  }) {
    final source = random ?? Random.secure();
    return Invitation(
      householdId: householdId,
      deviceId: deviceId,
      publicKey: publicKey,
      secret: List.unmodifiable([
        for (var i = 0; i < _secretLength; i++) source.nextInt(256),
      ]),
      expiresAt: expiresAt,
    );
  }

  static const _prefix = 'FSO1:';
  static const _version = 1;
  static const _idLength = 16;
  static const _keyLength = 32;
  static const _secretLength = 16;
  static const _length = 1 + 2 * _idLength + _keyLength + _secretLength + 4;

  final String householdId;

  /// The device that shows the invitation, and its public key.
  final String deviceId;
  final SimplePublicKey publicKey;

  /// 128 random bits. Whoever knows them may ask to be admitted.
  final List<int> secret;

  /// By the clock of the device that shows it, which decides (S-02).
  final DateTime expiresAt;

  String encode() {
    final bytes = BytesBuilder()
      ..addByte(_version)
      ..add(_bytesOf(householdId))
      ..add(_bytesOf(deviceId))
      ..add(publicKey.bytes)
      ..add(secret)
      ..add(
        (ByteData(4)..setUint32(0, expiresAt.millisecondsSinceEpoch ~/ 1000))
            .buffer
            .asUint8List(),
      );
    return _prefix + base64Url.encode(bytes.toBytes()).replaceAll('=', '');
  }

  /// Returns null if [text] is not an invitation this version can read. Line
  /// breaks and spaces, as added by some messengers, do not matter.
  static Invitation? tryParse(String text) {
    final compact = text.replaceAll(RegExp(r'\s+'), '');
    if (!compact.startsWith(_prefix)) return null;
    final Uint8List bytes;
    try {
      bytes = base64Url.decode(
        base64Url.normalize(compact.substring(_prefix.length)),
      );
    } on FormatException {
      return null;
    }
    if (bytes.length != _length || bytes.first != _version) return null;
    var offset = 1;
    Uint8List next(int length) =>
        Uint8List.sublistView(bytes, offset, offset += length);
    final householdId = _uuidOf(next(_idLength));
    final deviceId = _uuidOf(next(_idLength));
    if (!isUuid(householdId) || !isUuid(deviceId)) return null;
    return Invitation(
      householdId: householdId,
      deviceId: deviceId,
      publicKey: SimplePublicKey(next(_keyLength), type: KeyPairType.ed25519),
      secret: next(_secretLength),
      expiresAt: DateTime.fromMillisecondsSinceEpoch(
        ByteData.sublistView(next(4)).getUint32(0) * 1000,
      ),
    );
  }

  static List<int> _bytesOf(String uuid) {
    final hex = uuid.replaceAll('-', '');
    return [
      for (var i = 0; i < hex.length; i += 2)
        int.parse(hex.substring(i, i + 2), radix: 16),
    ];
  }

  static String _uuidOf(List<int> bytes) {
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20)}';
  }
}

/// Reading or writing the key failed. Says nothing about whether there is one.
class DeviceKeyException implements Exception {
  /// [code] names the cause and never contains a key.
  const DeviceKeyException(this.code);

  final String code;

  @override
  String toString() => 'DeviceKeyException($code)';
}

/// Keeps the private key of this device outside of the database (A-21).
abstract interface class DeviceKeyStore {
  /// The key stored for [deviceId]. Null only if there certainly is none; any
  /// doubt is a [DeviceKeyException] (A-23).
  Future<List<int>?> read(String deviceId);

  /// Stores the key of a device that has none yet. Never replaces one. Throws
  /// a [DeviceKeyException] if that fails.
  Future<void> create(String deviceId, List<int> privateKey);
}

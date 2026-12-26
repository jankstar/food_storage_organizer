import 'dart:async';
import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import '../../network/discovery/device_id.dart';
import '../repositories/settings_repository.dart';
import 'device_key_store.dart';

/// Finds or creates the key of this device (A-23).
class DeviceKeyLoader {
  const DeviceKeyLoader(
    this._settings,
    this._store, {
    this.timeout = const Duration(seconds: 10),
  });

  final SettingsRepository _settings;
  final DeviceKeyStore _store;

  /// The Mac may ask the user for permission. The app does not wait for ever.
  final Duration timeout;

  /// Returns null if the keychain cannot be read or written. Nothing is
  /// changed then.
  ///
  /// If the key is missing although there was one, the database comes from
  /// another device: this one gets a new device id. That is only possible
  /// before anything uses the id, so without [mayChangeDevice] it counts as an
  /// error.
  Future<SimpleKeyPair?> load({bool mayChangeDevice = true}) async {
    final deviceId = (await _settings.load()).deviceId;
    // Public key of the device, stored once the key was created.
    final known = await _settings.deviceKey();
    try {
      final stored = await _store.read(deviceId).timeout(timeout);
      if (stored != null) {
        if (stored.length != 32) return null;
        final keyPair = await Ed25519().newKeyPairFromSeed(stored);
        final publicKey = await _publicKeyOf(keyPair);
        if (known == null) {
          // The app ended right after creating the key.
          await _settings.setDeviceKey(publicKey);
        } else if (known != publicKey) {
          return null;
        }
        return keyPair;
      }
      if (known == null) {
        final keyPair = await _create(deviceId);
        await _settings.setDeviceKey(await _publicKeyOf(keyPair));
        return keyPair;
      }
      if (!mayChangeDevice) return null;
      final newId = generateDeviceId();
      // First the key, so that a failure leaves everything as it was.
      final keyPair = await _create(newId);
      await _settings.becomeNewDevice(newId, await _publicKeyOf(keyPair));
      return keyPair;
    } on DeviceKeyException {
      return null;
    } on TimeoutException {
      return null;
    }
  }

  Future<SimpleKeyPair> _create(String deviceId) async {
    final keyPair = await Ed25519().newKeyPair();
    final privateKey = await keyPair.extractPrivateKeyBytes();
    // If it is stored after all, the next start finds it.
    await _store.create(deviceId, privateKey).timeout(timeout);
    // Only a key that can be read again counts.
    final stored = await _store.read(deviceId).timeout(timeout);
    if (stored == null || base64Encode(stored) != base64Encode(privateKey)) {
      throw const DeviceKeyException('not stored');
    }
    return keyPair;
  }

  static Future<String> _publicKeyOf(SimpleKeyPair keyPair) async =>
      base64Encode((await keyPair.extractPublicKey()).bytes);
}

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'device_key_store.dart';

/// Stores the key in the keychain of iPhone and Mac.
class KeychainKeyStore implements DeviceKeyStore {
  const KeychainKeyStore([this._storage = const FlutterSecureStorage()]);

  static const _service = 'de.jankstar.foodStorageOrganizer.deviceKey';

  /// Bound to this device, so it is in no backup (A-21). Readable in the
  /// background once the device was unlocked.
  static const _ios = IOSOptions(
    accountName: _service,
    accessibility: KeychainAccessibility.first_unlock_this_device,
    synchronizable: false,
  );

  /// The classic keychain (A-24). It has no accessibility levels. With one, the
  /// plugin would also search with an access control, which only the other
  /// keychain knows.
  static const _mac = MacOsOptions(
    accountName: _service,
    accessibility: null,
    synchronizable: false,
    usesDataProtectionKeychain: false,
  );

  final FlutterSecureStorage _storage;

  @override
  Future<List<int>?> read(String deviceId) => _guard(() async {
    final text = await _storage.read(
      key: deviceId,
      iOptions: _ios,
      mOptions: _mac,
    );
    if (text != null) return base64Decode(text);
    // Errors of the keychain arrive as exceptions. But content that is not
    // text would arrive as null, like a missing entry.
    if (await _contains(deviceId)) throw const DeviceKeyException('unreadable');
    return null;
  });

  @override
  Future<void> create(String deviceId, List<int> privateKey) =>
      _guard(() async {
        // If replacing fails, the plugin deletes the old value.
        if (await _contains(deviceId)) throw const DeviceKeyException('exists');
        await _storage.write(
          key: deviceId,
          value: base64Encode(privateKey),
          iOptions: _ios,
          mOptions: _mac,
        );
      });

  Future<bool> _contains(String deviceId) =>
      _storage.containsKey(key: deviceId, iOptions: _ios, mOptions: _mac);

  /// The original error is dropped, because nothing guarantees what is in it.
  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DeviceKeyException {
      rethrow;
    } on PlatformException catch (error) {
      final details = error.details;
      throw DeviceKeyException(details is int ? '$details' : 'platform');
    } on FormatException {
      throw const DeviceKeyException('malformed');
    } catch (_) {
      throw const DeviceKeyException('unknown');
    }
  }
}

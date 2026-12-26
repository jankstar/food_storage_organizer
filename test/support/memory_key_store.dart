import 'dart:async';

import 'package:food_storage_organizer/data/keys/device_key_store.dart';

/// Keychain in memory, with the errors a test wants.
class MemoryKeyStore implements DeviceKeyStore {
  final Map<String, List<int>> keys = {};
  bool canRead = true;
  bool canWrite = true;

  /// Never answers, as while the Mac waits for the user.
  bool isSilent = false;

  /// The same, but only for new keys.
  bool isSilentOnCreate = false;

  @override
  Future<List<int>?> read(String deviceId) async {
    if (isSilent) return Completer<List<int>?>().future;
    if (!canRead) throw const DeviceKeyException('-25308');
    return keys[deviceId];
  }

  @override
  Future<void> create(String deviceId, List<int> privateKey) async {
    if (isSilentOnCreate) return Completer<void>().future;
    if (!canWrite) throw const DeviceKeyException('-61');
    if (keys.containsKey(deviceId)) throw const DeviceKeyException('exists');
    keys[deviceId] = List.of(privateKey);
  }
}

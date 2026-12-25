import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/network/discovery/local_network.dart';

void main() {
  test('tells local networks from other interfaces', () {
    for (final (name, address, isLocal) in [
      ('en0', '192.168.1.21', true),
      ('en12', '169.254.105.180', true),
      ('en0', 'fd00::1', true),
      ('en0', 'fe80::1', false),
      ('awdl0', 'fe80::1', false),
      ('lo0', '127.0.0.1', false),
      ('lo0', '::1', false),
      ('pdp_ip0', '10.20.30.40', false),
      ('utun3', '10.8.0.2', false),
    ]) {
      expect(
        isLocalNetwork(name, [InternetAddress(address)]),
        isLocal,
        reason: '$name $address',
      );
    }
    expect(isLocalNetwork('en0', const []), isFalse);
  });
}

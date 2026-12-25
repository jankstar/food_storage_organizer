import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/network/discovery/device_id.dart';
import 'package:food_storage_organizer/network/discovery/peer.dart';
import 'package:food_storage_organizer/network/discovery/service_txt.dart';

import '../../support/fakes.dart';

void main() {
  final valid = txt().toAttributes();

  test('writes and reads valid attributes', () {
    expect(valid.keys, unorderedEquals(['v', 'hh', 'dev', 'pf']));
    final parsed = ServiceTxt.tryParse(valid)!;
    expect(parsed.version, protocolVersion);
    expect(parsed.householdHash, household);
    expect(parsed.deviceId, peerId);
    expect(parsed.platform, PeerPlatform.ios);
    expect(parsed.serviceName, 'fso-3f2a0000');
  });

  test('ignores additional attributes', () {
    expect(ServiceTxt.tryParse({...valid, 'x': 'y'}), isNotNull);
  });

  test('rejects missing attributes', () {
    expect(ServiceTxt.tryParse({}), isNull);
    for (final key in valid.keys) {
      expect(
        ServiceTxt.tryParse({...valid}..remove(key)),
        isNull,
        reason: 'without $key',
      );
    }
  });

  test('rejects malformed attributes', () {
    const malformed = {
      'v': ['', 'x', '0', '-1', '1.0'],
      'hh': ['', '123', 'zzzzzzzzzzzzzzzz'],
      'dev': ['', '3f2', 'not-a-uuid'],
      'pf': ['', 'android', 'iOS'],
    };
    malformed.forEach((key, values) {
      for (final value in values) {
        expect(
          ServiceTxt.tryParse({...valid, key: value}),
          isNull,
          reason: '$key=$value',
        );
      }
    });
  });

  test('household hash is the start of SHA-256', () {
    // SHA-256("abc") = ba7816bf 8f01cfea ...
    expect(householdHashOf('abc'), 'ba7816bf8f01cfea');
  });

  test('generated device ids are valid and differ', () {
    final a = generateDeviceId();
    expect(a, isNot(generateDeviceId()));
    expect(ServiceTxt.tryParse({...valid, 'dev': a}), isNotNull);
  });
}

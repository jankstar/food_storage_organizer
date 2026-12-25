import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/test_household.dart';
import 'network/discovery/bonsoir_discovery_service.dart';
import 'network/discovery/device_id.dart';
import 'network/discovery/discovery_controller.dart';
import 'network/discovery/local_network.dart';
import 'network/discovery/peer.dart';
import 'network/discovery/service_txt.dart';
import 'network/signaling/connection.dart';
import 'network/signaling/handshake.dart';
import 'network/signaling/tcp_listener.dart';
import 'network/signaling/verification.dart';
import 'network/transport/flutter_rtc_connection.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final own = ServiceTxt(
    version: protocolVersion,
    householdHash: householdHashOf(testHouseholdId),
    // New on every start until stage 3 stores it, like the key pair.
    deviceId: generateDeviceId(),
    platform: defaultTargetPlatform == TargetPlatform.iOS
        ? PeerPlatform.ios
        : PeerPlatform.macos,
  );
  final identity = await createTestIdentity(
    deviceId: own.deviceId,
    householdHash: own.householdHash,
  );
  final issuers = await testIssuers();
  final controller = DiscoveryController(
    own: own,
    service: BonsoirDiscoveryService(),
    portListener: TcpPortListener(),
    dial: dialSocket,
    verify: (connection, checkDevice, isManual) => HandshakeVerification(
      connection,
      Handshake(
        identity: identity,
        issuers: issuers,
        checkDevice: checkDevice,
        isManual: isManual,
      ),
    ),
    createRtc: FlutterRtcConnection.create,
    hasLocalNetwork: hasLocalNetwork,
  );
  runApp(FoodStorageApp(controller: controller));
}

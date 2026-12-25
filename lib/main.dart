import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'app/start.dart';
import 'app/test_household.dart';
import 'data/db/app_database.dart';
import 'data/repositories/settings_repository.dart';
import 'network/discovery/bonsoir_discovery_service.dart';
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
  runApp(
    await createApp(
      executor: openDatabaseFile(),
      createController: _createController,
    ),
  );
}

Future<DiscoveryController> _createController(LocalSettings settings) async {
  final own = ServiceTxt(
    version: protocolVersion,
    householdHash: householdHashOf(testHouseholdId),
    deviceId: settings.deviceId,
    platform: defaultTargetPlatform == TargetPlatform.iOS
        ? PeerPlatform.ios
        : PeerPlatform.macos,
  );
  // The key pair is new on every start until stage 3.
  final identity = await createTestIdentity(
    deviceId: own.deviceId,
    householdHash: own.householdHash,
  );
  final issuers = await testIssuers();
  return DiscoveryController(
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
    connectMode: settings.connectMode,
  );
}

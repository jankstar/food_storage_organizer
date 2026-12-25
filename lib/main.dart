import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/test_household.dart';
import 'network/discovery/bonsoir_discovery_service.dart';
import 'network/discovery/device_id.dart';
import 'network/discovery/discovery_controller.dart';
import 'network/discovery/peer.dart';
import 'network/discovery/service_txt.dart';
import 'network/signaling/tcp_listener.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = DiscoveryController(
    own: ServiceTxt(
      version: protocolVersion,
      householdHash: householdHashOf(testHouseholdId),
      // New on every start until stage 3 stores it.
      deviceId: generateDeviceId(),
      platform: defaultTargetPlatform == TargetPlatform.iOS
          ? PeerPlatform.ios
          : PeerPlatform.macos,
    ),
    service: BonsoirDiscoveryService(),
    portListener: TcpPortListener(),
  );
  runApp(FoodStorageApp(controller: controller));
}

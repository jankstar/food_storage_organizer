import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app/app_services.dart';
import 'app/household_controller.dart';
import 'app/start.dart';
import 'data/db/app_database.dart';
import 'data/ean/open_food_facts.dart';
import 'data/images/product_images.dart';
import 'data/keys/keychain_key_store.dart';
import 'features/scanner/mobile_scan_camera.dart';
import 'network/discovery/bonsoir_discovery_service.dart';
import 'network/discovery/discovery_controller.dart';
import 'network/discovery/local_network.dart';
import 'network/discovery/peer.dart';
import 'network/signaling/connection.dart';
import 'network/signaling/tcp_listener.dart';
import 'network/transport/flutter_rtc_connection.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    await createApp(
      executor: openDatabaseFile(),
      keys: const KeychainKeyStore(),
      network: HouseholdNetwork(
        createSearch: BonsoirDiscoveryService.new,
        dial: dialSocket,
        createDiscovery: (own, verify, connectMode) => DiscoveryController(
          own: own,
          service: BonsoirDiscoveryService(),
          portListener: TcpPortListener(),
          dial: dialSocket,
          verify: verify,
          createRtc: FlutterRtcConnection.create,
          hasLocalNetwork: hasLocalNetwork,
          connectMode: connectMode,
        ),
      ),
      platform: defaultTargetPlatform == TargetPlatform.iOS
          ? PeerPlatform.ios
          : PeerPlatform.macos,
      services: AppServices(
        lookup: const OpenFoodFactsLookup(),
        images: StoredProductImages(
          folder: () async => Directory(
            '${(await getApplicationSupportDirectory()).path}/product_images',
          ),
        ),
        createCamera: MobileScanCamera.new,
        openLink: (url) => launchUrl(url, mode: LaunchMode.externalApplication),
      ),
    ),
  );
}

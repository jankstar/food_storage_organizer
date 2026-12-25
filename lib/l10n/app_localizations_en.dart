// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get areaShopping => 'Shopping';

  @override
  String get areaProducts => 'Products';

  @override
  String get areaHousehold => 'Household';

  @override
  String get shoppingEmpty => 'The shopping list is empty.';

  @override
  String get productsEmpty => 'There are no products yet.';

  @override
  String get appVersion => 'App version';

  @override
  String get diagnostics => 'Diagnostics';

  @override
  String get connectMode => 'Connection';

  @override
  String get connectModeAutomatic => 'Automatic';

  @override
  String get connectModeButton => 'Button';

  @override
  String get settingNotSaved => 'The setting could not be saved.';

  @override
  String get databaseErrorTitle => 'The database cannot be opened.';

  @override
  String get databaseErrorHint =>
      'Your data has not been changed or deleted. Quit the app and start it again. If that does not help, check whether a newer version of the app is available.';

  @override
  String databaseErrorVersion(int found, int supported) {
    return 'Database version $found is not supported (expected: $supported)';
  }

  @override
  String get ownDevice => 'This device';

  @override
  String get deviceId => 'Device ID';

  @override
  String get port => 'Port';

  @override
  String get search => 'Search';

  @override
  String get searchStopped => 'stopped';

  @override
  String get searchStarting => 'starting';

  @override
  String get searchRunning => 'running';

  @override
  String get searchFailed => 'failed';

  @override
  String get devices => 'Devices';

  @override
  String get removeOffline => 'Remove offline';

  @override
  String get noDevices => 'No devices found';

  @override
  String get events => 'Events';

  @override
  String get copy => 'Copy';

  @override
  String get eventLogCopied => 'Event log copied';

  @override
  String get noNetwork => 'No Wi-Fi. Changes will be synced later.';

  @override
  String get networkDenied =>
      'Syncing is not possible without access to the local network.';

  @override
  String get networkDeniedHint =>
      'Allow access: Settings > Privacy & Security > Local Network.\nThe Wi-Fi connection may also be missing.';

  @override
  String get deviceUnreachable =>
      'Device found but not reachable. The router may be isolating the devices from each other.';

  @override
  String get retry => 'Try again';

  @override
  String get connect => 'Connect';

  @override
  String get disconnect => 'Disconnect';

  @override
  String statusConnectedSince(String time) {
    return 'connected since $time';
  }

  @override
  String statusOfflineSince(String time) {
    return 'offline since $time';
  }

  @override
  String statusDisconnected(String reason) {
    return 'disconnected: $reason';
  }

  @override
  String statusRejected(String reason) {
    return 'rejected: $reason';
  }

  @override
  String get statusConnecting => 'connecting …';

  @override
  String get statusUnreachable => 'not reachable';

  @override
  String get statusTrusted => 'trusted';

  @override
  String get statusOnline => 'online';

  @override
  String get statusFound => 'found';

  @override
  String get updateRequired => 'Please update the app on all devices.';

  @override
  String get disconnectedByUser => 'disconnected by you';

  @override
  String get disconnectedByPeer => 'disconnected by the other device';

  @override
  String get disconnectedPaused => 'device paused';

  @override
  String get disconnectedSilence => 'no response';

  @override
  String get disconnectedLost => 'connection lost';

  @override
  String get disconnectedSetup => 'setup failed';

  @override
  String get rejectedCertificate => 'invalid certificate';

  @override
  String get rejectedSignature => 'invalid signature';

  @override
  String get rejectedDeviceId => 'device ID does not match';

  @override
  String get rejectedByPeer => 'rejected by the other device';

  @override
  String get testMessage => 'Test message';

  @override
  String get testSend => 'Send';

  @override
  String get testSendLarge => 'Send 16 KB';

  @override
  String testMessageResult(String result) {
    return 'Test message: $result';
  }

  @override
  String testMessageReceived(String text) {
    return 'Received: $text';
  }

  @override
  String get testPending => 'sent, waiting for confirmation';

  @override
  String get testUnchanged => 'arrived unchanged';

  @override
  String get testChanged => 'changed';

  @override
  String get testTooLong => 'too long, at most 16 KB';

  @override
  String get testFailed => 'not sent';
}

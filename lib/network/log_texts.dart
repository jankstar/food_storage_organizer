import 'signaling/connect_policy.dart';
import 'signaling/handshake_result.dart';
import 'transport/sync_transport.dart';
import 'transport/test_messages.dart';

// Texts for the event log, which stays German in every language (B-05). The
// user interface has its own texts in lib/l10n.

extension ConnectModeLogText on ConnectMode {
  String get logText => switch (this) {
    ConnectMode.automatic => 'Automatisch',
    ConnectMode.button => 'Button',
  };
}

extension RejectReasonLogText on RejectReason {
  String get logText => switch (this) {
    RejectReason.certificate => 'Ausweis ungültig',
    RejectReason.signature => 'Signatur ungültig',
    RejectReason.deviceId => 'Geräte-ID passt nicht',
    RejectReason.byPeer => 'Vom anderen Gerät abgewiesen',
  };
}

extension DisconnectReasonLogText on DisconnectReason {
  String get logText => switch (this) {
    DisconnectReason.user => 'von dir getrennt',
    DisconnectReason.peer => 'vom anderen Gerät getrennt',
    DisconnectReason.paused => 'Gerät pausiert',
    DisconnectReason.silence => 'keine Antwort',
    DisconnectReason.lost => 'Verbindung abgebrochen',
    DisconnectReason.setup => 'Aufbau fehlgeschlagen',
  };
}

extension TestResultLogText on TestResult {
  String get logText => switch (this) {
    TestResult.pending => 'gesendet, wartet auf Bestätigung',
    TestResult.unchanged => 'unverändert angekommen',
    TestResult.changed => 'verändert',
    TestResult.tooLong => 'zu lang, höchstens 16 KB',
    TestResult.failed => 'nicht gesendet',
  };
}

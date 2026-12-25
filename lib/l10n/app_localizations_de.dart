// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get areaShopping => 'Einkauf';

  @override
  String get areaProducts => 'Produkte';

  @override
  String get areaHousehold => 'Haushalt';

  @override
  String get shoppingEmpty => 'Die Einkaufsliste ist leer.';

  @override
  String get productsEmpty => 'Es gibt noch keine Produkte.';

  @override
  String get appVersion => 'App-Version';

  @override
  String get diagnostics => 'Diagnose';

  @override
  String get connectMode => 'Verbindung';

  @override
  String get connectModeAutomatic => 'Automatisch';

  @override
  String get connectModeButton => 'Button';

  @override
  String get settingNotSaved =>
      'Die Einstellung konnte nicht gespeichert werden.';

  @override
  String get databaseErrorTitle => 'Die Datenbank lässt sich nicht öffnen.';

  @override
  String get databaseErrorHint =>
      'Deine Daten wurden nicht verändert oder gelöscht. Beende die App und starte sie erneut. Hilft das nicht, prüfe, ob eine neuere Version der App verfügbar ist.';

  @override
  String databaseErrorVersion(int found, int supported) {
    return 'Datenbankversion $found wird nicht unterstützt (erwartet: $supported)';
  }

  @override
  String get ownDevice => 'Dieses Gerät';

  @override
  String get deviceId => 'Geräte-ID';

  @override
  String get port => 'Port';

  @override
  String get search => 'Suche';

  @override
  String get searchStopped => 'beendet';

  @override
  String get searchStarting => 'startet';

  @override
  String get searchRunning => 'läuft';

  @override
  String get searchFailed => 'fehlgeschlagen';

  @override
  String get devices => 'Geräte';

  @override
  String get removeOffline => 'Offline entfernen';

  @override
  String get noDevices => 'Keine Geräte gefunden';

  @override
  String get events => 'Ereignisse';

  @override
  String get copy => 'Kopieren';

  @override
  String get eventLogCopied => 'Ereignisprotokoll kopiert';

  @override
  String get noNetwork => 'Kein WLAN. Änderungen werden später abgeglichen.';

  @override
  String get networkDenied =>
      'Ohne Zugriff auf das lokale Netzwerk kann nicht abgeglichen werden.';

  @override
  String get networkDeniedHint =>
      'Zugriff erlauben: Einstellungen > Datenschutz & Sicherheit > Lokales Netzwerk.\nMöglicherweise fehlt auch die WLAN-Verbindung.';

  @override
  String get deviceUnreachable =>
      'Gerät gefunden, aber nicht erreichbar. Möglicherweise trennt der Router die Geräte voneinander.';

  @override
  String get retry => 'Erneut versuchen';

  @override
  String get connect => 'Verbinden';

  @override
  String get disconnect => 'Trennen';

  @override
  String statusConnectedSince(String time) {
    return 'verbunden seit $time';
  }

  @override
  String statusOfflineSince(String time) {
    return 'offline seit $time';
  }

  @override
  String statusDisconnected(String reason) {
    return 'getrennt: $reason';
  }

  @override
  String statusRejected(String reason) {
    return 'abgewiesen: $reason';
  }

  @override
  String get statusConnecting => 'verbindet …';

  @override
  String get statusUnreachable => 'nicht erreichbar';

  @override
  String get statusTrusted => 'vertraut';

  @override
  String get statusOnline => 'online';

  @override
  String get statusFound => 'gefunden';

  @override
  String get updateRequired => 'Bitte die App auf allen Geräten aktualisieren.';

  @override
  String get disconnectedByUser => 'von dir getrennt';

  @override
  String get disconnectedByPeer => 'vom anderen Gerät getrennt';

  @override
  String get disconnectedPaused => 'Gerät pausiert';

  @override
  String get disconnectedSilence => 'keine Antwort';

  @override
  String get disconnectedLost => 'Verbindung abgebrochen';

  @override
  String get disconnectedSetup => 'Aufbau fehlgeschlagen';

  @override
  String get rejectedCertificate => 'Ausweis ungültig';

  @override
  String get rejectedSignature => 'Signatur ungültig';

  @override
  String get rejectedDeviceId => 'Geräte-ID passt nicht';

  @override
  String get rejectedByPeer => 'Vom anderen Gerät abgewiesen';

  @override
  String get testMessage => 'Testnachricht';

  @override
  String get testSend => 'Senden';

  @override
  String get testSendLarge => '16 KB senden';

  @override
  String testMessageResult(String result) {
    return 'Testnachricht: $result';
  }

  @override
  String testMessageReceived(String text) {
    return 'Empfangen: $text';
  }

  @override
  String get testPending => 'gesendet, wartet auf Bestätigung';

  @override
  String get testUnchanged => 'unverändert angekommen';

  @override
  String get testChanged => 'verändert';

  @override
  String get testTooLong => 'zu lang, höchstens 16 KB';

  @override
  String get testFailed => 'nicht gesendet';
}

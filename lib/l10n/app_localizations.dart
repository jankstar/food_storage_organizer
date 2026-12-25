import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
  ];

  /// No description provided for @areaShopping.
  ///
  /// In de, this message translates to:
  /// **'Einkauf'**
  String get areaShopping;

  /// No description provided for @areaProducts.
  ///
  /// In de, this message translates to:
  /// **'Produkte'**
  String get areaProducts;

  /// No description provided for @areaHousehold.
  ///
  /// In de, this message translates to:
  /// **'Haushalt'**
  String get areaHousehold;

  /// No description provided for @shoppingEmpty.
  ///
  /// In de, this message translates to:
  /// **'Die Einkaufsliste ist leer.'**
  String get shoppingEmpty;

  /// No description provided for @productsEmpty.
  ///
  /// In de, this message translates to:
  /// **'Es gibt noch keine Produkte.'**
  String get productsEmpty;

  /// No description provided for @appVersion.
  ///
  /// In de, this message translates to:
  /// **'App-Version'**
  String get appVersion;

  /// No description provided for @diagnostics.
  ///
  /// In de, this message translates to:
  /// **'Diagnose'**
  String get diagnostics;

  /// No description provided for @connectMode.
  ///
  /// In de, this message translates to:
  /// **'Verbindung'**
  String get connectMode;

  /// No description provided for @connectModeAutomatic.
  ///
  /// In de, this message translates to:
  /// **'Automatisch'**
  String get connectModeAutomatic;

  /// No description provided for @connectModeButton.
  ///
  /// In de, this message translates to:
  /// **'Button'**
  String get connectModeButton;

  /// No description provided for @settingNotSaved.
  ///
  /// In de, this message translates to:
  /// **'Die Einstellung konnte nicht gespeichert werden.'**
  String get settingNotSaved;

  /// No description provided for @databaseErrorTitle.
  ///
  /// In de, this message translates to:
  /// **'Die Datenbank lässt sich nicht öffnen.'**
  String get databaseErrorTitle;

  /// No description provided for @databaseErrorHint.
  ///
  /// In de, this message translates to:
  /// **'Deine Daten wurden nicht verändert oder gelöscht. Beende die App und starte sie erneut. Hilft das nicht, prüfe, ob eine neuere Version der App verfügbar ist.'**
  String get databaseErrorHint;

  /// No description provided for @databaseErrorVersion.
  ///
  /// In de, this message translates to:
  /// **'Datenbankversion {found} wird nicht unterstützt (erwartet: {supported})'**
  String databaseErrorVersion(int found, int supported);

  /// No description provided for @ownDevice.
  ///
  /// In de, this message translates to:
  /// **'Dieses Gerät'**
  String get ownDevice;

  /// No description provided for @deviceId.
  ///
  /// In de, this message translates to:
  /// **'Geräte-ID'**
  String get deviceId;

  /// No description provided for @port.
  ///
  /// In de, this message translates to:
  /// **'Port'**
  String get port;

  /// No description provided for @search.
  ///
  /// In de, this message translates to:
  /// **'Suche'**
  String get search;

  /// No description provided for @searchStopped.
  ///
  /// In de, this message translates to:
  /// **'beendet'**
  String get searchStopped;

  /// No description provided for @searchStarting.
  ///
  /// In de, this message translates to:
  /// **'startet'**
  String get searchStarting;

  /// No description provided for @searchRunning.
  ///
  /// In de, this message translates to:
  /// **'läuft'**
  String get searchRunning;

  /// No description provided for @searchFailed.
  ///
  /// In de, this message translates to:
  /// **'fehlgeschlagen'**
  String get searchFailed;

  /// No description provided for @devices.
  ///
  /// In de, this message translates to:
  /// **'Geräte'**
  String get devices;

  /// No description provided for @removeOffline.
  ///
  /// In de, this message translates to:
  /// **'Offline entfernen'**
  String get removeOffline;

  /// No description provided for @noDevices.
  ///
  /// In de, this message translates to:
  /// **'Keine Geräte gefunden'**
  String get noDevices;

  /// No description provided for @events.
  ///
  /// In de, this message translates to:
  /// **'Ereignisse'**
  String get events;

  /// No description provided for @copy.
  ///
  /// In de, this message translates to:
  /// **'Kopieren'**
  String get copy;

  /// No description provided for @eventLogCopied.
  ///
  /// In de, this message translates to:
  /// **'Ereignisprotokoll kopiert'**
  String get eventLogCopied;

  /// No description provided for @noNetwork.
  ///
  /// In de, this message translates to:
  /// **'Kein WLAN. Änderungen werden später abgeglichen.'**
  String get noNetwork;

  /// No description provided for @networkDenied.
  ///
  /// In de, this message translates to:
  /// **'Ohne Zugriff auf das lokale Netzwerk kann nicht abgeglichen werden.'**
  String get networkDenied;

  /// No description provided for @networkDeniedHint.
  ///
  /// In de, this message translates to:
  /// **'Zugriff erlauben: Einstellungen > Datenschutz & Sicherheit > Lokales Netzwerk.\nMöglicherweise fehlt auch die WLAN-Verbindung.'**
  String get networkDeniedHint;

  /// No description provided for @deviceUnreachable.
  ///
  /// In de, this message translates to:
  /// **'Gerät gefunden, aber nicht erreichbar. Möglicherweise trennt der Router die Geräte voneinander.'**
  String get deviceUnreachable;

  /// No description provided for @retry.
  ///
  /// In de, this message translates to:
  /// **'Erneut versuchen'**
  String get retry;

  /// No description provided for @connect.
  ///
  /// In de, this message translates to:
  /// **'Verbinden'**
  String get connect;

  /// No description provided for @disconnect.
  ///
  /// In de, this message translates to:
  /// **'Trennen'**
  String get disconnect;

  /// No description provided for @statusConnectedSince.
  ///
  /// In de, this message translates to:
  /// **'verbunden seit {time}'**
  String statusConnectedSince(String time);

  /// No description provided for @statusOfflineSince.
  ///
  /// In de, this message translates to:
  /// **'offline seit {time}'**
  String statusOfflineSince(String time);

  /// No description provided for @statusDisconnected.
  ///
  /// In de, this message translates to:
  /// **'getrennt: {reason}'**
  String statusDisconnected(String reason);

  /// No description provided for @statusRejected.
  ///
  /// In de, this message translates to:
  /// **'abgewiesen: {reason}'**
  String statusRejected(String reason);

  /// No description provided for @statusConnecting.
  ///
  /// In de, this message translates to:
  /// **'verbindet …'**
  String get statusConnecting;

  /// No description provided for @statusUnreachable.
  ///
  /// In de, this message translates to:
  /// **'nicht erreichbar'**
  String get statusUnreachable;

  /// No description provided for @statusTrusted.
  ///
  /// In de, this message translates to:
  /// **'vertraut'**
  String get statusTrusted;

  /// No description provided for @statusOnline.
  ///
  /// In de, this message translates to:
  /// **'online'**
  String get statusOnline;

  /// No description provided for @statusFound.
  ///
  /// In de, this message translates to:
  /// **'gefunden'**
  String get statusFound;

  /// No description provided for @updateRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte die App auf allen Geräten aktualisieren.'**
  String get updateRequired;

  /// No description provided for @disconnectedByUser.
  ///
  /// In de, this message translates to:
  /// **'von dir getrennt'**
  String get disconnectedByUser;

  /// No description provided for @disconnectedByPeer.
  ///
  /// In de, this message translates to:
  /// **'vom anderen Gerät getrennt'**
  String get disconnectedByPeer;

  /// No description provided for @disconnectedPaused.
  ///
  /// In de, this message translates to:
  /// **'Gerät pausiert'**
  String get disconnectedPaused;

  /// No description provided for @disconnectedSilence.
  ///
  /// In de, this message translates to:
  /// **'keine Antwort'**
  String get disconnectedSilence;

  /// No description provided for @disconnectedLost.
  ///
  /// In de, this message translates to:
  /// **'Verbindung abgebrochen'**
  String get disconnectedLost;

  /// No description provided for @disconnectedSetup.
  ///
  /// In de, this message translates to:
  /// **'Aufbau fehlgeschlagen'**
  String get disconnectedSetup;

  /// No description provided for @rejectedCertificate.
  ///
  /// In de, this message translates to:
  /// **'Ausweis ungültig'**
  String get rejectedCertificate;

  /// No description provided for @rejectedSignature.
  ///
  /// In de, this message translates to:
  /// **'Signatur ungültig'**
  String get rejectedSignature;

  /// No description provided for @rejectedDeviceId.
  ///
  /// In de, this message translates to:
  /// **'Geräte-ID passt nicht'**
  String get rejectedDeviceId;

  /// No description provided for @rejectedByPeer.
  ///
  /// In de, this message translates to:
  /// **'Vom anderen Gerät abgewiesen'**
  String get rejectedByPeer;

  /// No description provided for @testMessage.
  ///
  /// In de, this message translates to:
  /// **'Testnachricht'**
  String get testMessage;

  /// No description provided for @testSend.
  ///
  /// In de, this message translates to:
  /// **'Senden'**
  String get testSend;

  /// No description provided for @testSendLarge.
  ///
  /// In de, this message translates to:
  /// **'16 KB senden'**
  String get testSendLarge;

  /// No description provided for @testMessageResult.
  ///
  /// In de, this message translates to:
  /// **'Testnachricht: {result}'**
  String testMessageResult(String result);

  /// No description provided for @testMessageReceived.
  ///
  /// In de, this message translates to:
  /// **'Empfangen: {text}'**
  String testMessageReceived(String text);

  /// No description provided for @testPending.
  ///
  /// In de, this message translates to:
  /// **'gesendet, wartet auf Bestätigung'**
  String get testPending;

  /// No description provided for @testUnchanged.
  ///
  /// In de, this message translates to:
  /// **'unverändert angekommen'**
  String get testUnchanged;

  /// No description provided for @testChanged.
  ///
  /// In de, this message translates to:
  /// **'verändert'**
  String get testChanged;

  /// No description provided for @testTooLong.
  ///
  /// In de, this message translates to:
  /// **'zu lang, höchstens 16 KB'**
  String get testTooLong;

  /// No description provided for @testFailed.
  ///
  /// In de, this message translates to:
  /// **'nicht gesendet'**
  String get testFailed;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}

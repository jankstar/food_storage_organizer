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

  /// No description provided for @shoppingInput.
  ///
  /// In de, this message translates to:
  /// **'Was brauchst du?'**
  String get shoppingInput;

  /// No description provided for @shoppingAdd.
  ///
  /// In de, this message translates to:
  /// **'Hinzufügen'**
  String get shoppingAdd;

  /// No description provided for @shoppingModeAdd.
  ///
  /// In de, this message translates to:
  /// **'Einfügen'**
  String get shoppingModeAdd;

  /// No description provided for @shoppingModeSearch.
  ///
  /// In de, this message translates to:
  /// **'Suchen'**
  String get shoppingModeSearch;

  /// No description provided for @shoppingSearch.
  ///
  /// In de, this message translates to:
  /// **'Auf der Liste suchen'**
  String get shoppingSearch;

  /// No description provided for @shoppingNotFound.
  ///
  /// In de, this message translates to:
  /// **'Nicht auf der Liste'**
  String get shoppingNotFound;

  /// No description provided for @shoppingPut.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ auf die Liste setzen'**
  String shoppingPut(String name);

  /// No description provided for @keyboardHide.
  ///
  /// In de, this message translates to:
  /// **'Tastatur schließen'**
  String get keyboardHide;

  /// No description provided for @shoppingEmptyHint.
  ///
  /// In de, this message translates to:
  /// **'Tippe oben ein, was du brauchst, und bestätige mit der Eingabetaste.'**
  String get shoppingEmptyHint;

  /// No description provided for @itemAdded.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ hinzugefügt'**
  String itemAdded(String name);

  /// No description provided for @itemIncreased.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ erhöht auf {quantity}'**
  String itemIncreased(String name, String quantity);

  /// No description provided for @itemDeleted.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ gelöscht'**
  String itemDeleted(String name);

  /// No description provided for @itemNotSaved.
  ///
  /// In de, this message translates to:
  /// **'Der Eintrag konnte nicht gespeichert werden.'**
  String get itemNotSaved;

  /// No description provided for @undoImpossible.
  ///
  /// In de, this message translates to:
  /// **'Das geht nicht mehr, der Eintrag wurde inzwischen geändert.'**
  String get undoImpossible;

  /// No description provided for @sort.
  ///
  /// In de, this message translates to:
  /// **'Sortierung'**
  String get sort;

  /// No description provided for @sortCategory.
  ///
  /// In de, this message translates to:
  /// **'Kategorie'**
  String get sortCategory;

  /// No description provided for @sortName.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get sortName;

  /// No description provided for @sortRecent.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt hinzugefügt'**
  String get sortRecent;

  /// No description provided for @inCart.
  ///
  /// In de, this message translates to:
  /// **'Im Wagen'**
  String get inCart;

  /// No description provided for @toCart.
  ///
  /// In de, this message translates to:
  /// **'In den Wagen'**
  String get toCart;

  /// No description provided for @toList.
  ///
  /// In de, this message translates to:
  /// **'Zurück auf die Liste'**
  String get toList;

  /// No description provided for @completeShopping.
  ///
  /// In de, this message translates to:
  /// **'Einkauf abschließen'**
  String get completeShopping;

  /// No description provided for @shoppingCompleted.
  ///
  /// In de, this message translates to:
  /// **'Einkauf abgeschlossen'**
  String get shoppingCompleted;

  /// No description provided for @quantityMore.
  ///
  /// In de, this message translates to:
  /// **'Menge erhöhen'**
  String get quantityMore;

  /// No description provided for @quantityLess.
  ///
  /// In de, this message translates to:
  /// **'Menge verringern'**
  String get quantityLess;

  /// No description provided for @itemDetails.
  ///
  /// In de, this message translates to:
  /// **'Einzelheiten'**
  String get itemDetails;

  /// No description provided for @itemText.
  ///
  /// In de, this message translates to:
  /// **'Text'**
  String get itemText;

  /// No description provided for @itemTextMissing.
  ///
  /// In de, this message translates to:
  /// **'Bitte einen Text eingeben.'**
  String get itemTextMissing;

  /// No description provided for @itemQuantity.
  ///
  /// In de, this message translates to:
  /// **'Menge'**
  String get itemQuantity;

  /// No description provided for @itemQuantityZero.
  ///
  /// In de, this message translates to:
  /// **'Die Menge muss größer als 0 sein.'**
  String get itemQuantityZero;

  /// No description provided for @itemNote.
  ///
  /// In de, this message translates to:
  /// **'Notiz'**
  String get itemNote;

  /// No description provided for @itemMissing.
  ///
  /// In de, this message translates to:
  /// **'Dieser Eintrag steht nicht mehr auf der Liste.'**
  String get itemMissing;

  /// No description provided for @createProduct.
  ///
  /// In de, this message translates to:
  /// **'Als Produkt anlegen'**
  String get createProduct;

  /// No description provided for @openProduct.
  ///
  /// In de, this message translates to:
  /// **'Produkt öffnen'**
  String get openProduct;

  /// No description provided for @productUnknown.
  ///
  /// In de, this message translates to:
  /// **'Unbekanntes Produkt'**
  String get productUnknown;

  /// No description provided for @openEntries.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 offener Eintrag} other{{count} offene Einträge}}'**
  String openEntries(int count);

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

  /// No description provided for @language.
  ///
  /// In de, this message translates to:
  /// **'Sprache'**
  String get language;

  /// No description provided for @languageSystem.
  ///
  /// In de, this message translates to:
  /// **'System'**
  String get languageSystem;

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

  /// No description provided for @productNew.
  ///
  /// In de, this message translates to:
  /// **'Neues Produkt'**
  String get productNew;

  /// No description provided for @productEdit.
  ///
  /// In de, this message translates to:
  /// **'Produkt bearbeiten'**
  String get productEdit;

  /// No description provided for @productsSearch.
  ///
  /// In de, this message translates to:
  /// **'Name oder EAN suchen'**
  String get productsSearch;

  /// No description provided for @searchClear.
  ///
  /// In de, this message translates to:
  /// **'Suche leeren'**
  String get searchClear;

  /// No description provided for @productsDeleted.
  ///
  /// In de, this message translates to:
  /// **'Gelöschte'**
  String get productsDeleted;

  /// No description provided for @productsNotFound.
  ///
  /// In de, this message translates to:
  /// **'Kein passendes Produkt gefunden.'**
  String get productsNotFound;

  /// No description provided for @productsNoneDeleted.
  ///
  /// In de, this message translates to:
  /// **'Es gibt keine gelöschten Produkte.'**
  String get productsNoneDeleted;

  /// No description provided for @productName.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get productName;

  /// No description provided for @productCategory.
  ///
  /// In de, this message translates to:
  /// **'Kategorie'**
  String get productCategory;

  /// No description provided for @productUnit.
  ///
  /// In de, this message translates to:
  /// **'Einheit'**
  String get productUnit;

  /// No description provided for @productPackage.
  ///
  /// In de, this message translates to:
  /// **'Inhalt je Packung'**
  String get productPackage;

  /// No description provided for @productPackageHint.
  ///
  /// In de, this message translates to:
  /// **'z. B. 500'**
  String get productPackageHint;

  /// No description provided for @productPackageUnit.
  ///
  /// In de, this message translates to:
  /// **'Einheit der Packung'**
  String get productPackageUnit;

  /// No description provided for @productEan.
  ///
  /// In de, this message translates to:
  /// **'EAN'**
  String get productEan;

  /// No description provided for @productStocked.
  ///
  /// In de, this message translates to:
  /// **'Lagerhaltung'**
  String get productStocked;

  /// No description provided for @productMinStock.
  ///
  /// In de, this message translates to:
  /// **'Mindestbestand'**
  String get productMinStock;

  /// No description provided for @productMaxStock.
  ///
  /// In de, this message translates to:
  /// **'Höchstbestand'**
  String get productMaxStock;

  /// No description provided for @maxStockTooSmall.
  ///
  /// In de, this message translates to:
  /// **'Darf nicht kleiner als der Mindestbestand sein.'**
  String get maxStockTooSmall;

  /// No description provided for @productLocation.
  ///
  /// In de, this message translates to:
  /// **'Standard-Lagerort'**
  String get productLocation;

  /// No description provided for @productMissing.
  ///
  /// In de, this message translates to:
  /// **'Dieses Produkt gibt es nicht mehr.'**
  String get productMissing;

  /// No description provided for @productNotSaved.
  ///
  /// In de, this message translates to:
  /// **'Das Produkt konnte nicht gespeichert werden.'**
  String get productNotSaved;

  /// No description provided for @productNotDeleted.
  ///
  /// In de, this message translates to:
  /// **'Das Produkt konnte nicht gelöscht werden.'**
  String get productNotDeleted;

  /// No description provided for @productDeleted.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ gelöscht'**
  String productDeleted(String name);

  /// No description provided for @productInUseTitle.
  ///
  /// In de, this message translates to:
  /// **'Produkt wird noch verwendet'**
  String get productInUseTitle;

  /// No description provided for @productInUseText.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ kann nicht gelöscht werden. Es wird noch verwendet: {places}.'**
  String productInUseText(String name, String places);

  /// No description provided for @usedOnShoppingList.
  ///
  /// In de, this message translates to:
  /// **'Einkaufsliste'**
  String get usedOnShoppingList;

  /// No description provided for @usedInStorage.
  ///
  /// In de, this message translates to:
  /// **'Lager'**
  String get usedInStorage;

  /// No description provided for @loadFailed.
  ///
  /// In de, this message translates to:
  /// **'Die Daten konnten nicht geladen werden.'**
  String get loadFailed;

  /// No description provided for @none.
  ///
  /// In de, this message translates to:
  /// **'Keine Angabe'**
  String get none;

  /// No description provided for @save.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get save;

  /// No description provided for @delete.
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get delete;

  /// No description provided for @undo.
  ///
  /// In de, this message translates to:
  /// **'Rückgängig'**
  String get undo;

  /// No description provided for @restore.
  ///
  /// In de, this message translates to:
  /// **'Wiederherstellen'**
  String get restore;

  /// No description provided for @cancel.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get cancel;

  /// No description provided for @ok.
  ///
  /// In de, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @open.
  ///
  /// In de, this message translates to:
  /// **'Öffnen'**
  String get open;

  /// No description provided for @discardTitle.
  ///
  /// In de, this message translates to:
  /// **'Änderungen verwerfen?'**
  String get discardTitle;

  /// No description provided for @discardText.
  ///
  /// In de, this message translates to:
  /// **'Deine Eingaben sind noch nicht gespeichert.'**
  String get discardText;

  /// No description provided for @discardCancel.
  ///
  /// In de, this message translates to:
  /// **'Weiter bearbeiten'**
  String get discardCancel;

  /// No description provided for @discard.
  ///
  /// In de, this message translates to:
  /// **'Verwerfen'**
  String get discard;

  /// No description provided for @nameMissing.
  ///
  /// In de, this message translates to:
  /// **'Bitte einen Namen eingeben.'**
  String get nameMissing;

  /// No description provided for @nameTooLong.
  ///
  /// In de, this message translates to:
  /// **'Höchstens {max} Zeichen.'**
  String nameTooLong(int max);

  /// No description provided for @nameExistsTitle.
  ///
  /// In de, this message translates to:
  /// **'Produkt schon vorhanden'**
  String get nameExistsTitle;

  /// No description provided for @nameExistsText.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ gibt es schon. Möchtest du das vorhandene Produkt verwenden? Deine Eingaben werden dann verworfen.'**
  String nameExistsText(String name);

  /// No description provided for @nameExistsOpen.
  ///
  /// In de, this message translates to:
  /// **'Vorhandenes verwenden'**
  String get nameExistsOpen;

  /// No description provided for @nameExistsCreate.
  ///
  /// In de, this message translates to:
  /// **'Trotzdem anlegen'**
  String get nameExistsCreate;

  /// No description provided for @nameExistsRenameText.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ gibt es schon. Möchtest du das vorhandene Produkt öffnen? Deine Eingaben werden dann verworfen.'**
  String nameExistsRenameText(String name);

  /// No description provided for @nameExistsRenameOpen.
  ///
  /// In de, this message translates to:
  /// **'Vorhandenes öffnen'**
  String get nameExistsRenameOpen;

  /// No description provided for @nameExistsRename.
  ///
  /// In de, this message translates to:
  /// **'Namen trotzdem verwenden'**
  String get nameExistsRename;

  /// No description provided for @nameDeletedTitle.
  ///
  /// In de, this message translates to:
  /// **'Gelöschtes Produkt vorhanden'**
  String get nameDeletedTitle;

  /// No description provided for @nameDeletedText.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ gibt es als gelöschtes Produkt. Beim Wiederherstellen öffnet es sich mit seinen bisherigen Angaben. Deine neuen Eingaben werden nicht übernommen.'**
  String nameDeletedText(String name);

  /// No description provided for @nameDeletedCreate.
  ///
  /// In de, this message translates to:
  /// **'Neu anlegen'**
  String get nameDeletedCreate;

  /// No description provided for @eanAdd.
  ///
  /// In de, this message translates to:
  /// **'EAN hinzufügen'**
  String get eanAdd;

  /// No description provided for @eanRemove.
  ///
  /// In de, this message translates to:
  /// **'EAN {ean} entfernen'**
  String eanRemove(String ean);

  /// No description provided for @eanMissing.
  ///
  /// In de, this message translates to:
  /// **'Bitte eine EAN eingeben.'**
  String get eanMissing;

  /// No description provided for @eanInvalid.
  ///
  /// In de, this message translates to:
  /// **'Eine EAN hat 8 oder 13 Ziffern.'**
  String get eanInvalid;

  /// No description provided for @eanCheckDigit.
  ///
  /// In de, this message translates to:
  /// **'Die Prüfziffer stimmt nicht. Bitte die EAN prüfen.'**
  String get eanCheckDigit;

  /// No description provided for @eanTakenTitle.
  ///
  /// In de, this message translates to:
  /// **'EAN schon vergeben'**
  String get eanTakenTitle;

  /// No description provided for @eanTakenText.
  ///
  /// In de, this message translates to:
  /// **'Die EAN {ean} gehört zu „{name}“.'**
  String eanTakenText(String ean, String name);

  /// No description provided for @eanMove.
  ///
  /// In de, this message translates to:
  /// **'EAN umhängen'**
  String get eanMove;

  /// No description provided for @quantityMissing.
  ///
  /// In de, this message translates to:
  /// **'Bitte eine Menge eingeben.'**
  String get quantityMissing;

  /// No description provided for @quantityInvalid.
  ///
  /// In de, this message translates to:
  /// **'Bitte eine Zahl eingeben.'**
  String get quantityInvalid;

  /// No description provided for @quantityNegative.
  ///
  /// In de, this message translates to:
  /// **'Die Menge darf nicht negativ sein.'**
  String get quantityNegative;

  /// No description provided for @quantityAmbiguous.
  ///
  /// In de, this message translates to:
  /// **'Mehrdeutig. Bitte ohne Tausendertrennung eingeben.'**
  String get quantityAmbiguous;

  /// No description provided for @quantityTooManyDecimals.
  ///
  /// In de, this message translates to:
  /// **'Höchstens drei Nachkommastellen.'**
  String get quantityTooManyDecimals;

  /// No description provided for @quantityTooLarge.
  ///
  /// In de, this message translates to:
  /// **'Die Menge ist zu groß.'**
  String get quantityTooLarge;

  /// No description provided for @unitMissing.
  ///
  /// In de, this message translates to:
  /// **'Bitte eine Einheit wählen.'**
  String get unitMissing;

  /// No description provided for @unitPiece.
  ///
  /// In de, this message translates to:
  /// **'Stück'**
  String get unitPiece;

  /// No description provided for @unitLitre.
  ///
  /// In de, this message translates to:
  /// **'Liter'**
  String get unitLitre;

  /// No description provided for @unitMillilitre.
  ///
  /// In de, this message translates to:
  /// **'Milliliter'**
  String get unitMillilitre;

  /// No description provided for @unitKilogram.
  ///
  /// In de, this message translates to:
  /// **'Kilogramm'**
  String get unitKilogram;

  /// No description provided for @unitGram.
  ///
  /// In de, this message translates to:
  /// **'Gramm'**
  String get unitGram;

  /// No description provided for @unitBottle.
  ///
  /// In de, this message translates to:
  /// **'Flasche'**
  String get unitBottle;

  /// No description provided for @unitCan.
  ///
  /// In de, this message translates to:
  /// **'Dose'**
  String get unitCan;

  /// No description provided for @unitJar.
  ///
  /// In de, this message translates to:
  /// **'Glas'**
  String get unitJar;

  /// No description provided for @unitBag.
  ///
  /// In de, this message translates to:
  /// **'Tüte'**
  String get unitBag;

  /// No description provided for @unitBox.
  ///
  /// In de, this message translates to:
  /// **'Schachtel'**
  String get unitBox;

  /// No description provided for @unitNet.
  ///
  /// In de, this message translates to:
  /// **'Netz'**
  String get unitNet;

  /// No description provided for @unitsPiece.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{Stück} other{Stück}}'**
  String unitsPiece(num count);

  /// No description provided for @unitsBottle.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{Flasche} other{Flaschen}}'**
  String unitsBottle(num count);

  /// No description provided for @unitsCan.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{Dose} other{Dosen}}'**
  String unitsCan(num count);

  /// No description provided for @unitsJar.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{Glas} other{Gläser}}'**
  String unitsJar(num count);

  /// No description provided for @unitsBag.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{Tüte} other{Tüten}}'**
  String unitsBag(num count);

  /// No description provided for @unitsBox.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{Schachtel} other{Schachteln}}'**
  String unitsBox(num count);

  /// No description provided for @unitsNet.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{Netz} other{Netze}}'**
  String unitsNet(num count);

  /// No description provided for @locationCellar.
  ///
  /// In de, this message translates to:
  /// **'Keller'**
  String get locationCellar;

  /// No description provided for @locationKitchen.
  ///
  /// In de, this message translates to:
  /// **'Küche'**
  String get locationKitchen;

  /// No description provided for @locationFridge.
  ///
  /// In de, this message translates to:
  /// **'Kühlschrank'**
  String get locationFridge;

  /// No description provided for @locationColdRoom.
  ///
  /// In de, this message translates to:
  /// **'Kühlraum'**
  String get locationColdRoom;

  /// No description provided for @locationOther.
  ///
  /// In de, this message translates to:
  /// **'Sonstiges'**
  String get locationOther;

  /// No description provided for @locationUnknown.
  ///
  /// In de, this message translates to:
  /// **'Unbekannter Lagerort'**
  String get locationUnknown;

  /// No description provided for @categoryAll.
  ///
  /// In de, this message translates to:
  /// **'Alle Kategorien'**
  String get categoryAll;

  /// No description provided for @categoryNone.
  ///
  /// In de, this message translates to:
  /// **'Ohne Kategorie'**
  String get categoryNone;

  /// No description provided for @categoryUnknown.
  ///
  /// In de, this message translates to:
  /// **'Unbekannte Kategorie'**
  String get categoryUnknown;

  /// No description provided for @categorySpices.
  ///
  /// In de, this message translates to:
  /// **'Gewürze/Salz/Zucker'**
  String get categorySpices;

  /// No description provided for @categoryStaples.
  ///
  /// In de, this message translates to:
  /// **'Mehl/Reis/Hülsenfrüchte'**
  String get categoryStaples;

  /// No description provided for @categoryBakery.
  ///
  /// In de, this message translates to:
  /// **'Brot/Backwaren'**
  String get categoryBakery;

  /// No description provided for @categoryBreakfast.
  ///
  /// In de, this message translates to:
  /// **'Frühstück/Aufstriche'**
  String get categoryBreakfast;

  /// No description provided for @categoryProduce.
  ///
  /// In de, this message translates to:
  /// **'Kartoffeln/Gemüse/Obst'**
  String get categoryProduce;

  /// No description provided for @categoryMeatFish.
  ///
  /// In de, this message translates to:
  /// **'Fleisch/Wurst/Fisch'**
  String get categoryMeatFish;

  /// No description provided for @categoryDairyVegan.
  ///
  /// In de, this message translates to:
  /// **'Käse/Milchprodukte/Vegan'**
  String get categoryDairyVegan;

  /// No description provided for @categoryEggs.
  ///
  /// In de, this message translates to:
  /// **'Eier'**
  String get categoryEggs;

  /// No description provided for @categoryFrozen.
  ///
  /// In de, this message translates to:
  /// **'Tiefkühlprodukte/Eis'**
  String get categoryFrozen;

  /// No description provided for @categoryDrinks.
  ///
  /// In de, this message translates to:
  /// **'Getränke'**
  String get categoryDrinks;

  /// No description provided for @categoryCoffeeTea.
  ///
  /// In de, this message translates to:
  /// **'Kaffee/Tee'**
  String get categoryCoffeeTea;

  /// No description provided for @categoryOilsFats.
  ///
  /// In de, this message translates to:
  /// **'Speiseöl/-fett/Margarine'**
  String get categoryOilsFats;

  /// No description provided for @categorySnacks.
  ///
  /// In de, this message translates to:
  /// **'Snacks/Dauergebäck'**
  String get categorySnacks;

  /// No description provided for @categoryCannedSoups.
  ///
  /// In de, this message translates to:
  /// **'Suppen/Konserven/Fertiggerichte'**
  String get categoryCannedSoups;

  /// No description provided for @categorySweets.
  ///
  /// In de, this message translates to:
  /// **'Süßwaren'**
  String get categorySweets;

  /// No description provided for @categoryCutlery.
  ///
  /// In de, this message translates to:
  /// **'Messer/Besteck'**
  String get categoryCutlery;

  /// No description provided for @categoryCleaning.
  ///
  /// In de, this message translates to:
  /// **'Reinigung/Waschmittel/Haushaltspapier'**
  String get categoryCleaning;

  /// No description provided for @categoryTextiles.
  ///
  /// In de, this message translates to:
  /// **'Textilien/Schuhe/Taschen'**
  String get categoryTextiles;

  /// No description provided for @categoryPackaging.
  ///
  /// In de, this message translates to:
  /// **'Verpackung/Lagerung'**
  String get categoryPackaging;

  /// No description provided for @categoryPets.
  ///
  /// In de, this message translates to:
  /// **'Tierbedarf'**
  String get categoryPets;

  /// No description provided for @categoryGarden.
  ///
  /// In de, this message translates to:
  /// **'Garten/Balkon'**
  String get categoryGarden;

  /// No description provided for @categorySeasonal.
  ///
  /// In de, this message translates to:
  /// **'Saison/Deko/Party'**
  String get categorySeasonal;

  /// No description provided for @categoryCosmetics.
  ///
  /// In de, this message translates to:
  /// **'Kosmetik/Körperpflege'**
  String get categoryCosmetics;

  /// No description provided for @categoryDrugs.
  ///
  /// In de, this message translates to:
  /// **'Arzneimittel/Verbandsstoffe/Vitamine'**
  String get categoryDrugs;

  /// No description provided for @categoryOfficeSupplies.
  ///
  /// In de, this message translates to:
  /// **'Schreibwaren/Bürobedarf'**
  String get categoryOfficeSupplies;

  /// No description provided for @categoryFuels.
  ///
  /// In de, this message translates to:
  /// **'Treibstoffe/Brennstoffe'**
  String get categoryFuels;

  /// No description provided for @categoryAppliances.
  ///
  /// In de, this message translates to:
  /// **'Elektrogeräte/Zubehör'**
  String get categoryAppliances;

  /// No description provided for @categoryVehicles.
  ///
  /// In de, this message translates to:
  /// **'Fahrrad/Auto/Zubehör'**
  String get categoryVehicles;

  /// No description provided for @categoryTools.
  ///
  /// In de, this message translates to:
  /// **'Werkzeug/Baumarkt'**
  String get categoryTools;

  /// No description provided for @categoryMisc.
  ///
  /// In de, this message translates to:
  /// **'Sonstiges/Unsortiert'**
  String get categoryMisc;

  /// No description provided for @scan.
  ///
  /// In de, this message translates to:
  /// **'Scannen'**
  String get scan;

  /// No description provided for @scanHint.
  ///
  /// In de, this message translates to:
  /// **'Halte den Barcode vor die Kamera.'**
  String get scanHint;

  /// No description provided for @torchOn.
  ///
  /// In de, this message translates to:
  /// **'Taschenlampe einschalten'**
  String get torchOn;

  /// No description provided for @torchOff.
  ///
  /// In de, this message translates to:
  /// **'Taschenlampe ausschalten'**
  String get torchOff;

  /// No description provided for @cameraStarting.
  ///
  /// In de, this message translates to:
  /// **'Kamera startet …'**
  String get cameraStarting;

  /// No description provided for @cameraDenied.
  ///
  /// In de, this message translates to:
  /// **'Die App darf die Kamera nicht verwenden.'**
  String get cameraDenied;

  /// No description provided for @cameraDeniedHint.
  ///
  /// In de, this message translates to:
  /// **'Zugriff erlauben: Einstellungen > Datenschutz & Sicherheit > Kamera. Du kannst die EAN auch oben eintippen.'**
  String get cameraDeniedHint;

  /// No description provided for @cameraMissing.
  ///
  /// In de, this message translates to:
  /// **'Es wurde keine Kamera gefunden.'**
  String get cameraMissing;

  /// No description provided for @cameraMissingHint.
  ///
  /// In de, this message translates to:
  /// **'Du kannst die EAN oben eintippen.'**
  String get cameraMissingHint;

  /// No description provided for @cameraFailed.
  ///
  /// In de, this message translates to:
  /// **'Die Kamera lässt sich nicht starten.'**
  String get cameraFailed;

  /// No description provided for @eanType.
  ///
  /// In de, this message translates to:
  /// **'EAN eintippen'**
  String get eanType;

  /// No description provided for @eanUse.
  ///
  /// In de, this message translates to:
  /// **'EAN übernehmen'**
  String get eanUse;

  /// No description provided for @eanDeletedText.
  ///
  /// In de, this message translates to:
  /// **'Die EAN {ean} gehört zum gelöschten Produkt „{name}“. Möchtest du es wiederherstellen oder ein neues Produkt anlegen?'**
  String eanDeletedText(String ean, String name);

  /// No description provided for @lookupRunning.
  ///
  /// In de, this message translates to:
  /// **'Suche bei Open Food Facts …'**
  String get lookupRunning;

  /// No description provided for @lookupFound.
  ///
  /// In de, this message translates to:
  /// **'Angaben von Open Food Facts. Sie stammen von Freiwilligen, bitte prüfe sie.'**
  String get lookupFound;

  /// No description provided for @lookupSource.
  ///
  /// In de, this message translates to:
  /// **'Produkt bei Open Food Facts ansehen'**
  String get lookupSource;

  /// No description provided for @lookupUnknown.
  ///
  /// In de, this message translates to:
  /// **'Open Food Facts kennt diese EAN nicht. Bitte gib den Namen selbst ein.'**
  String get lookupUnknown;

  /// No description provided for @lookupOffline.
  ///
  /// In de, this message translates to:
  /// **'Keine Internetverbindung. Bitte gib den Namen selbst ein.'**
  String get lookupOffline;

  /// No description provided for @lookupTimeout.
  ///
  /// In de, this message translates to:
  /// **'Open Food Facts antwortet nicht rechtzeitig. Bitte gib den Namen selbst ein.'**
  String get lookupTimeout;

  /// No description provided for @lookupBusy.
  ///
  /// In de, this message translates to:
  /// **'Open Food Facts ist gerade überlastet. Bitte gib den Namen selbst ein.'**
  String get lookupBusy;

  /// No description provided for @lookupFailed.
  ///
  /// In de, this message translates to:
  /// **'Die Suche bei Open Food Facts ist fehlgeschlagen. Bitte gib den Namen selbst ein.'**
  String get lookupFailed;

  /// No description provided for @searchInternet.
  ///
  /// In de, this message translates to:
  /// **'Im Internet suchen'**
  String get searchInternet;

  /// No description provided for @linkNotOpened.
  ///
  /// In de, this message translates to:
  /// **'Der Browser lässt sich nicht öffnen.'**
  String get linkNotOpened;

  /// No description provided for @loadImages.
  ///
  /// In de, this message translates to:
  /// **'Bilder aus dem Internet laden'**
  String get loadImages;

  /// No description provided for @dataSources.
  ///
  /// In de, this message translates to:
  /// **'Datenquellen'**
  String get dataSources;

  /// No description provided for @openFoodFacts.
  ///
  /// In de, this message translates to:
  /// **'Open Food Facts'**
  String get openFoodFacts;

  /// No description provided for @openFoodFactsText.
  ///
  /// In de, this message translates to:
  /// **'Produktdaten und Bilder, dazu Open Beauty Facts, Open Products Facts und Open Pet Food Facts'**
  String get openFoodFactsText;

  /// No description provided for @licenseDatabase.
  ///
  /// In de, this message translates to:
  /// **'Datenbank'**
  String get licenseDatabase;

  /// No description provided for @licenseDatabaseText.
  ///
  /// In de, this message translates to:
  /// **'Open Database License (ODbL)'**
  String get licenseDatabaseText;

  /// No description provided for @licenseContents.
  ///
  /// In de, this message translates to:
  /// **'Inhalte der Datenbank'**
  String get licenseContents;

  /// No description provided for @licenseContentsText.
  ///
  /// In de, this message translates to:
  /// **'Database Contents License (DbCL)'**
  String get licenseContentsText;

  /// No description provided for @licenseImages.
  ///
  /// In de, this message translates to:
  /// **'Bilder'**
  String get licenseImages;

  /// No description provided for @licenseImagesText.
  ///
  /// In de, this message translates to:
  /// **'Creative Commons Namensnennung – Weitergabe unter gleichen Bedingungen (CC BY-SA)'**
  String get licenseImagesText;

  /// No description provided for @itemScanned.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ hinzugefügt, jetzt {quantity}'**
  String itemScanned(String name, String quantity);

  /// No description provided for @householdNone.
  ///
  /// In de, this message translates to:
  /// **'Dieses Gerät gehört noch zu keinem Haushalt. Einkauf und Produkte funktionieren auch ohne.'**
  String get householdNone;

  /// No description provided for @householdCreate.
  ///
  /// In de, this message translates to:
  /// **'Haushalt anlegen'**
  String get householdCreate;

  /// No description provided for @householdJoin.
  ///
  /// In de, this message translates to:
  /// **'Haushalt beitreten'**
  String get householdJoin;

  /// No description provided for @householdReadmission.
  ///
  /// In de, this message translates to:
  /// **'Die Daten stammen von einem anderen Gerät. Dieses Gerät muss deshalb erneut in den Haushalt aufgenommen werden. Deine Daten sind noch da.'**
  String get householdReadmission;

  /// No description provided for @householdCreateHint.
  ///
  /// In de, this message translates to:
  /// **'Alle Produkte und Einträge auf diesem Gerät bleiben erhalten und gehören dann zum Haushalt.'**
  String get householdCreateHint;

  /// No description provided for @householdNotSaved.
  ///
  /// In de, this message translates to:
  /// **'Der Haushalt konnte nicht angelegt werden. Es wurde nichts geändert.'**
  String get householdNotSaved;

  /// No description provided for @householdNotLoaded.
  ///
  /// In de, this message translates to:
  /// **'Der Haushalt konnte nicht geladen werden.'**
  String get householdNotLoaded;

  /// No description provided for @keyUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Der Schlüssel dieses Geräts lässt sich nicht lesen.'**
  String get keyUnavailable;

  /// No description provided for @keyUnavailableHint.
  ///
  /// In de, this message translates to:
  /// **'Die Verbindung zu anderen Geräten ist aus, alles andere funktioniert. Hilft ein neuer Versuch nicht, beende die App und öffne sie erneut.'**
  String get keyUnavailableHint;

  /// No description provided for @members.
  ///
  /// In de, this message translates to:
  /// **'Mitglieder'**
  String get members;

  /// No description provided for @withoutMember.
  ///
  /// In de, this message translates to:
  /// **'Noch keinem Mitglied zugeordnet'**
  String get withoutMember;

  /// No description provided for @unknownDevice.
  ///
  /// In de, this message translates to:
  /// **'Unbekanntes Gerät'**
  String get unknownDevice;

  /// No description provided for @deviceAdmit.
  ///
  /// In de, this message translates to:
  /// **'Gerät aufnehmen'**
  String get deviceAdmit;

  /// No description provided for @ownName.
  ///
  /// In de, this message translates to:
  /// **'Dein Name'**
  String get ownName;

  /// No description provided for @deviceName.
  ///
  /// In de, this message translates to:
  /// **'Gerätename'**
  String get deviceName;

  /// No description provided for @inviteHint.
  ///
  /// In de, this message translates to:
  /// **'Öffne auf dem anderen Gerät „Haushalt beitreten“. Lies dort diesen Code oder füge die kopierte Einladung ein.'**
  String get inviteHint;

  /// No description provided for @inviteCode.
  ///
  /// In de, this message translates to:
  /// **'QR-Code der Einladung'**
  String get inviteCode;

  /// No description provided for @inviteCopy.
  ///
  /// In de, this message translates to:
  /// **'Einladung kopieren'**
  String get inviteCopy;

  /// No description provided for @inviteCopied.
  ///
  /// In de, this message translates to:
  /// **'Einladung kopiert'**
  String get inviteCopied;

  /// No description provided for @inviteRemaining.
  ///
  /// In de, this message translates to:
  /// **'Noch {time} gültig'**
  String inviteRemaining(String time);

  /// No description provided for @inviteNew.
  ///
  /// In de, this message translates to:
  /// **'Neue Einladung'**
  String get inviteNew;

  /// No description provided for @inviteExpired.
  ///
  /// In de, this message translates to:
  /// **'Die Einladung ist nicht mehr gültig.'**
  String get inviteExpired;

  /// No description provided for @inviteLocked.
  ///
  /// In de, this message translates to:
  /// **'Die Einladung wurde nach zu vielen Fehlversuchen beendet.'**
  String get inviteLocked;

  /// No description provided for @inviteImpossible.
  ///
  /// In de, this message translates to:
  /// **'Dieses Gerät kann keine weiteren aufnehmen. Nimm das neue Gerät mit einem anderen Gerät des Haushalts auf.'**
  String get inviteImpossible;

  /// No description provided for @admitQuestion.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ möchte beitreten.'**
  String admitQuestion(String name);

  /// No description provided for @admitOwner.
  ///
  /// In de, this message translates to:
  /// **'Wem gehört das Gerät?'**
  String get admitOwner;

  /// No description provided for @admitOwn.
  ///
  /// In de, this message translates to:
  /// **'Mein Gerät'**
  String get admitOwn;

  /// No description provided for @admitNewMember.
  ///
  /// In de, this message translates to:
  /// **'Neues Mitglied'**
  String get admitNewMember;

  /// No description provided for @memberName.
  ///
  /// In de, this message translates to:
  /// **'Name des Mitglieds'**
  String get memberName;

  /// No description provided for @admit.
  ///
  /// In de, this message translates to:
  /// **'Aufnehmen'**
  String get admit;

  /// No description provided for @admitDecline.
  ///
  /// In de, this message translates to:
  /// **'Ablehnen'**
  String get admitDecline;

  /// No description provided for @deviceAdmitted.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ gehört jetzt zum Haushalt.'**
  String deviceAdmitted(String name);

  /// No description provided for @deviceNotAdmitted.
  ///
  /// In de, this message translates to:
  /// **'Das Gerät konnte nicht gespeichert werden.'**
  String get deviceNotAdmitted;

  /// No description provided for @invitation.
  ///
  /// In de, this message translates to:
  /// **'Einladung'**
  String get invitation;

  /// No description provided for @invitationHint.
  ///
  /// In de, this message translates to:
  /// **'Lies den QR-Code auf dem anderen Gerät oder füge die Einladung als Text ein.'**
  String get invitationHint;

  /// No description provided for @invitationScan.
  ///
  /// In de, this message translates to:
  /// **'QR-Code lesen'**
  String get invitationScan;

  /// No description provided for @invitationPaste.
  ///
  /// In de, this message translates to:
  /// **'Einladung einfügen'**
  String get invitationPaste;

  /// No description provided for @join.
  ///
  /// In de, this message translates to:
  /// **'Beitreten'**
  String get join;

  /// No description provided for @joinSearching.
  ///
  /// In de, this message translates to:
  /// **'Das andere Gerät wird gesucht …'**
  String get joinSearching;

  /// No description provided for @joinSearchingHint.
  ///
  /// In de, this message translates to:
  /// **'Food Storage muss dort geöffnet sein, im selben WLAN.'**
  String get joinSearchingHint;

  /// No description provided for @joinAsking.
  ///
  /// In de, this message translates to:
  /// **'Bitte auf dem anderen Gerät bestätigen'**
  String get joinAsking;

  /// No description provided for @joinInvalid.
  ///
  /// In de, this message translates to:
  /// **'Das ist keine gültige Einladung.'**
  String get joinInvalid;

  /// No description provided for @joinExpired.
  ///
  /// In de, this message translates to:
  /// **'Die Einladung ist abgelaufen. Erstelle auf dem anderen Gerät eine neue.'**
  String get joinExpired;

  /// No description provided for @joinUsed.
  ///
  /// In de, this message translates to:
  /// **'Die Einladung wurde schon verwendet. Erstelle auf dem anderen Gerät eine neue.'**
  String get joinUsed;

  /// No description provided for @joinDeclined.
  ///
  /// In de, this message translates to:
  /// **'Die Aufnahme wurde auf dem anderen Gerät abgelehnt.'**
  String get joinDeclined;

  /// No description provided for @joinNotFound.
  ///
  /// In de, this message translates to:
  /// **'Das andere Gerät wurde nicht gefunden. Food Storage muss dort geöffnet sein, im selben WLAN.'**
  String get joinNotFound;

  /// No description provided for @joinBackupFailed.
  ///
  /// In de, this message translates to:
  /// **'Die Sicherungskopie konnte nicht angelegt werden. Es wurde nichts geändert. Ist genug Speicher frei?'**
  String get joinBackupFailed;

  /// No description provided for @joinNotSaved.
  ///
  /// In de, this message translates to:
  /// **'Der Beitritt konnte nicht gespeichert werden. Es wurde nichts geändert. Bitte versuche es mit einer neuen Einladung.'**
  String get joinNotSaved;

  /// No description provided for @joined.
  ///
  /// In de, this message translates to:
  /// **'Dieses Gerät gehört jetzt zum Haushalt.'**
  String get joined;

  /// No description provided for @joinDataTitle.
  ///
  /// In de, this message translates to:
  /// **'Was soll mit deinen Daten geschehen?'**
  String get joinDataTitle;

  /// No description provided for @joinDataText.
  ///
  /// In de, this message translates to:
  /// **'Auf diesem Gerät gibt es {products} und {entries}. „Übernehmen“ macht sie zum Teil des Haushalts. „Leer beginnen“ löscht sie, sobald dieses Gerät aufgenommen ist.'**
  String joinDataText(String products, String entries);

  /// No description provided for @joinDataProducts.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Produkt} other{{count} Produkte}}'**
  String joinDataProducts(int count);

  /// No description provided for @joinDataEntries.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Eintrag auf der Einkaufsliste} other{{count} Einträge auf der Einkaufsliste}}'**
  String joinDataEntries(int count);

  /// No description provided for @joinKeep.
  ///
  /// In de, this message translates to:
  /// **'Übernehmen'**
  String get joinKeep;

  /// No description provided for @joinEmpty.
  ///
  /// In de, this message translates to:
  /// **'Leer beginnen'**
  String get joinEmpty;

  /// No description provided for @scanInvitationHint.
  ///
  /// In de, this message translates to:
  /// **'Halte den QR-Code der Einladung vor die Kamera.'**
  String get scanInvitationHint;

  /// No description provided for @scanNoInvitation.
  ///
  /// In de, this message translates to:
  /// **'Dieser QR-Code ist keine gültige Einladung.'**
  String get scanNoInvitation;

  /// No description provided for @cameraInvitationHint.
  ///
  /// In de, this message translates to:
  /// **'Du kannst die Einladung auch als Text einfügen.'**
  String get cameraInvitationHint;

  /// No description provided for @cameraAllowHint.
  ///
  /// In de, this message translates to:
  /// **'Zugriff erlauben: Einstellungen > Datenschutz & Sicherheit > Kamera.'**
  String get cameraAllowHint;

  /// No description provided for @searchWithoutHousehold.
  ///
  /// In de, this message translates to:
  /// **'Ohne Haushalt wird nicht nach Geräten gesucht.'**
  String get searchWithoutHousehold;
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

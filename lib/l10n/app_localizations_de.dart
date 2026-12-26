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
  String get shoppingInput => 'Was brauchst du?';

  @override
  String get shoppingAdd => 'Hinzufügen';

  @override
  String get shoppingModeAdd => 'Einfügen';

  @override
  String get shoppingModeSearch => 'Suchen';

  @override
  String get shoppingSearch => 'Auf der Liste suchen';

  @override
  String get shoppingNotFound => 'Nicht auf der Liste';

  @override
  String shoppingPut(String name) {
    return '„$name“ auf die Liste setzen';
  }

  @override
  String get keyboardHide => 'Tastatur schließen';

  @override
  String get shoppingEmptyHint =>
      'Tippe oben ein, was du brauchst, und bestätige mit der Eingabetaste.';

  @override
  String itemAdded(String name) {
    return '„$name“ hinzugefügt';
  }

  @override
  String itemIncreased(String name, String quantity) {
    return '„$name“ erhöht auf $quantity';
  }

  @override
  String itemDeleted(String name) {
    return '„$name“ gelöscht';
  }

  @override
  String get itemNotSaved => 'Der Eintrag konnte nicht gespeichert werden.';

  @override
  String get undoImpossible =>
      'Das geht nicht mehr, der Eintrag wurde inzwischen geändert.';

  @override
  String get sort => 'Sortierung';

  @override
  String get sortCategory => 'Kategorie';

  @override
  String get sortName => 'Name';

  @override
  String get sortRecent => 'Zuletzt hinzugefügt';

  @override
  String get inCart => 'Im Wagen';

  @override
  String get toCart => 'In den Wagen';

  @override
  String get toList => 'Zurück auf die Liste';

  @override
  String get completeShopping => 'Einkauf abschließen';

  @override
  String get shoppingCompleted => 'Einkauf abgeschlossen';

  @override
  String get quantityMore => 'Menge erhöhen';

  @override
  String get quantityLess => 'Menge verringern';

  @override
  String get itemDetails => 'Einzelheiten';

  @override
  String get itemText => 'Text';

  @override
  String get itemTextMissing => 'Bitte einen Text eingeben.';

  @override
  String get itemQuantity => 'Menge';

  @override
  String get itemQuantityZero => 'Die Menge muss größer als 0 sein.';

  @override
  String get itemNote => 'Notiz';

  @override
  String get itemMissing => 'Dieser Eintrag steht nicht mehr auf der Liste.';

  @override
  String get createProduct => 'Als Produkt anlegen';

  @override
  String get openProduct => 'Produkt öffnen';

  @override
  String get productUnknown => 'Unbekanntes Produkt';

  @override
  String openEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count offene Einträge',
      one: '1 offener Eintrag',
    );
    return '$_temp0';
  }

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
  String get language => 'Sprache';

  @override
  String get languageSystem => 'System';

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

  @override
  String get productNew => 'Neues Produkt';

  @override
  String get productEdit => 'Produkt bearbeiten';

  @override
  String get productsSearch => 'Name oder EAN suchen';

  @override
  String get searchClear => 'Suche leeren';

  @override
  String get productsDeleted => 'Gelöschte';

  @override
  String get productsNotFound => 'Kein passendes Produkt gefunden.';

  @override
  String get productsNoneDeleted => 'Es gibt keine gelöschten Produkte.';

  @override
  String get productName => 'Name';

  @override
  String get productCategory => 'Kategorie';

  @override
  String get productUnit => 'Einheit';

  @override
  String get productPackage => 'Inhalt je Packung';

  @override
  String get productPackageHint => 'z. B. 500';

  @override
  String get productPackageUnit => 'Einheit der Packung';

  @override
  String get productEan => 'EAN';

  @override
  String get productStocked => 'Lagerhaltung';

  @override
  String get productMinStock => 'Mindestbestand';

  @override
  String get productMaxStock => 'Höchstbestand';

  @override
  String get maxStockTooSmall =>
      'Darf nicht kleiner als der Mindestbestand sein.';

  @override
  String get productLocation => 'Standard-Lagerort';

  @override
  String get productMissing => 'Dieses Produkt gibt es nicht mehr.';

  @override
  String get productNotSaved => 'Das Produkt konnte nicht gespeichert werden.';

  @override
  String get productNotDeleted => 'Das Produkt konnte nicht gelöscht werden.';

  @override
  String productDeleted(String name) {
    return '„$name“ gelöscht';
  }

  @override
  String get productInUseTitle => 'Produkt wird noch verwendet';

  @override
  String productInUseText(String name, String places) {
    return '„$name“ kann nicht gelöscht werden. Es wird noch verwendet: $places.';
  }

  @override
  String get usedOnShoppingList => 'Einkaufsliste';

  @override
  String get usedInStorage => 'Lager';

  @override
  String get loadFailed => 'Die Daten konnten nicht geladen werden.';

  @override
  String get none => 'Keine Angabe';

  @override
  String get save => 'Speichern';

  @override
  String get delete => 'Löschen';

  @override
  String get undo => 'Rückgängig';

  @override
  String get restore => 'Wiederherstellen';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get ok => 'OK';

  @override
  String get open => 'Öffnen';

  @override
  String get discardTitle => 'Änderungen verwerfen?';

  @override
  String get discardText => 'Deine Eingaben sind noch nicht gespeichert.';

  @override
  String get discardCancel => 'Weiter bearbeiten';

  @override
  String get discard => 'Verwerfen';

  @override
  String get nameMissing => 'Bitte einen Namen eingeben.';

  @override
  String nameTooLong(int max) {
    return 'Höchstens $max Zeichen.';
  }

  @override
  String get nameExistsTitle => 'Produkt schon vorhanden';

  @override
  String nameExistsText(String name) {
    return '„$name“ gibt es schon. Möchtest du das vorhandene Produkt verwenden? Deine Eingaben werden dann verworfen.';
  }

  @override
  String get nameExistsOpen => 'Vorhandenes verwenden';

  @override
  String get nameExistsCreate => 'Trotzdem anlegen';

  @override
  String nameExistsRenameText(String name) {
    return '„$name“ gibt es schon. Möchtest du das vorhandene Produkt öffnen? Deine Eingaben werden dann verworfen.';
  }

  @override
  String get nameExistsRenameOpen => 'Vorhandenes öffnen';

  @override
  String get nameExistsRename => 'Namen trotzdem verwenden';

  @override
  String get nameDeletedTitle => 'Gelöschtes Produkt vorhanden';

  @override
  String nameDeletedText(String name) {
    return '„$name“ gibt es als gelöschtes Produkt. Beim Wiederherstellen öffnet es sich mit seinen bisherigen Angaben. Deine neuen Eingaben werden nicht übernommen.';
  }

  @override
  String get nameDeletedCreate => 'Neu anlegen';

  @override
  String get eanAdd => 'EAN hinzufügen';

  @override
  String eanRemove(String ean) {
    return 'EAN $ean entfernen';
  }

  @override
  String get eanMissing => 'Bitte eine EAN eingeben.';

  @override
  String get eanInvalid => 'Eine EAN hat 8 oder 13 Ziffern.';

  @override
  String get eanCheckDigit =>
      'Die Prüfziffer stimmt nicht. Bitte die EAN prüfen.';

  @override
  String get eanTakenTitle => 'EAN schon vergeben';

  @override
  String eanTakenText(String ean, String name) {
    return 'Die EAN $ean gehört zu „$name“.';
  }

  @override
  String get eanMove => 'EAN umhängen';

  @override
  String get quantityMissing => 'Bitte eine Menge eingeben.';

  @override
  String get quantityInvalid => 'Bitte eine Zahl eingeben.';

  @override
  String get quantityNegative => 'Die Menge darf nicht negativ sein.';

  @override
  String get quantityAmbiguous =>
      'Mehrdeutig. Bitte ohne Tausendertrennung eingeben.';

  @override
  String get quantityTooManyDecimals => 'Höchstens drei Nachkommastellen.';

  @override
  String get quantityTooLarge => 'Die Menge ist zu groß.';

  @override
  String get unitMissing => 'Bitte eine Einheit wählen.';

  @override
  String get unitPiece => 'Stück';

  @override
  String get unitLitre => 'Liter';

  @override
  String get unitMillilitre => 'Milliliter';

  @override
  String get unitKilogram => 'Kilogramm';

  @override
  String get unitGram => 'Gramm';

  @override
  String get unitBottle => 'Flasche';

  @override
  String get unitCan => 'Dose';

  @override
  String get unitJar => 'Glas';

  @override
  String get unitBag => 'Tüte';

  @override
  String get unitBox => 'Schachtel';

  @override
  String get unitNet => 'Netz';

  @override
  String unitsPiece(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Stück',
      one: 'Stück',
    );
    return '$_temp0';
  }

  @override
  String unitsBottle(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Flaschen',
      one: 'Flasche',
    );
    return '$_temp0';
  }

  @override
  String unitsCan(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Dosen',
      one: 'Dose',
    );
    return '$_temp0';
  }

  @override
  String unitsJar(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Gläser',
      one: 'Glas',
    );
    return '$_temp0';
  }

  @override
  String unitsBag(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tüten',
      one: 'Tüte',
    );
    return '$_temp0';
  }

  @override
  String unitsBox(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Schachteln',
      one: 'Schachtel',
    );
    return '$_temp0';
  }

  @override
  String unitsNet(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Netze',
      one: 'Netz',
    );
    return '$_temp0';
  }

  @override
  String get locationCellar => 'Keller';

  @override
  String get locationKitchen => 'Küche';

  @override
  String get locationFridge => 'Kühlschrank';

  @override
  String get locationColdRoom => 'Kühlraum';

  @override
  String get locationOther => 'Sonstiges';

  @override
  String get locationUnknown => 'Unbekannter Lagerort';

  @override
  String get categoryAll => 'Alle Kategorien';

  @override
  String get categoryNone => 'Ohne Kategorie';

  @override
  String get categoryUnknown => 'Unbekannte Kategorie';

  @override
  String get categorySpices => 'Gewürze/Salz/Zucker';

  @override
  String get categoryStaples => 'Mehl/Reis/Hülsenfrüchte';

  @override
  String get categoryBakery => 'Brot/Backwaren';

  @override
  String get categoryBreakfast => 'Frühstück/Aufstriche';

  @override
  String get categoryProduce => 'Kartoffeln/Gemüse/Obst';

  @override
  String get categoryMeatFish => 'Fleisch/Wurst/Fisch';

  @override
  String get categoryDairyVegan => 'Käse/Milchprodukte/Vegan';

  @override
  String get categoryEggs => 'Eier';

  @override
  String get categoryFrozen => 'Tiefkühlprodukte/Eis';

  @override
  String get categoryDrinks => 'Getränke';

  @override
  String get categoryCoffeeTea => 'Kaffee/Tee';

  @override
  String get categoryOilsFats => 'Speiseöl/-fett/Margarine';

  @override
  String get categorySnacks => 'Snacks/Dauergebäck';

  @override
  String get categoryCannedSoups => 'Suppen/Konserven/Fertiggerichte';

  @override
  String get categorySweets => 'Süßwaren';

  @override
  String get categoryCutlery => 'Messer/Besteck';

  @override
  String get categoryCleaning => 'Reinigung/Waschmittel/Haushaltspapier';

  @override
  String get categoryTextiles => 'Textilien/Schuhe/Taschen';

  @override
  String get categoryPackaging => 'Verpackung/Lagerung';

  @override
  String get categoryPets => 'Tierbedarf';

  @override
  String get categoryGarden => 'Garten/Balkon';

  @override
  String get categorySeasonal => 'Saison/Deko/Party';

  @override
  String get categoryCosmetics => 'Kosmetik/Körperpflege';

  @override
  String get categoryDrugs => 'Arzneimittel/Verbandsstoffe/Vitamine';

  @override
  String get categoryOfficeSupplies => 'Schreibwaren/Bürobedarf';

  @override
  String get categoryFuels => 'Treibstoffe/Brennstoffe';

  @override
  String get categoryAppliances => 'Elektrogeräte/Zubehör';

  @override
  String get categoryVehicles => 'Fahrrad/Auto/Zubehör';

  @override
  String get categoryTools => 'Werkzeug/Baumarkt';

  @override
  String get categoryMisc => 'Sonstiges/Unsortiert';

  @override
  String get scan => 'Scannen';

  @override
  String get scanHint => 'Halte den Barcode vor die Kamera.';

  @override
  String get torchOn => 'Taschenlampe einschalten';

  @override
  String get torchOff => 'Taschenlampe ausschalten';

  @override
  String get cameraStarting => 'Kamera startet …';

  @override
  String get cameraDenied => 'Die App darf die Kamera nicht verwenden.';

  @override
  String get cameraDeniedHint =>
      'Zugriff erlauben: Einstellungen > Datenschutz & Sicherheit > Kamera. Du kannst die EAN auch oben eintippen.';

  @override
  String get cameraMissing => 'Es wurde keine Kamera gefunden.';

  @override
  String get cameraMissingHint => 'Du kannst die EAN oben eintippen.';

  @override
  String get cameraFailed => 'Die Kamera lässt sich nicht starten.';

  @override
  String get eanType => 'EAN eintippen';

  @override
  String get eanUse => 'EAN übernehmen';

  @override
  String eanDeletedText(String ean, String name) {
    return 'Die EAN $ean gehört zum gelöschten Produkt „$name“. Möchtest du es wiederherstellen oder ein neues Produkt anlegen?';
  }

  @override
  String get lookupRunning => 'Suche bei Open Food Facts …';

  @override
  String get lookupFound =>
      'Angaben von Open Food Facts. Sie stammen von Freiwilligen, bitte prüfe sie.';

  @override
  String get lookupSource => 'Produkt bei Open Food Facts ansehen';

  @override
  String get lookupUnknown =>
      'Open Food Facts kennt diese EAN nicht. Bitte gib den Namen selbst ein.';

  @override
  String get lookupOffline =>
      'Keine Internetverbindung. Bitte gib den Namen selbst ein.';

  @override
  String get lookupTimeout =>
      'Open Food Facts antwortet nicht rechtzeitig. Bitte gib den Namen selbst ein.';

  @override
  String get lookupBusy =>
      'Open Food Facts ist gerade überlastet. Bitte gib den Namen selbst ein.';

  @override
  String get lookupFailed =>
      'Die Suche bei Open Food Facts ist fehlgeschlagen. Bitte gib den Namen selbst ein.';

  @override
  String get searchInternet => 'Im Internet suchen';

  @override
  String get linkNotOpened => 'Der Browser lässt sich nicht öffnen.';

  @override
  String get loadImages => 'Bilder aus dem Internet laden';

  @override
  String get dataSources => 'Datenquellen';

  @override
  String get openFoodFacts => 'Open Food Facts';

  @override
  String get openFoodFactsText =>
      'Produktdaten und Bilder, dazu Open Beauty Facts, Open Products Facts und Open Pet Food Facts';

  @override
  String get licenseDatabase => 'Datenbank';

  @override
  String get licenseDatabaseText => 'Open Database License (ODbL)';

  @override
  String get licenseContents => 'Inhalte der Datenbank';

  @override
  String get licenseContentsText => 'Database Contents License (DbCL)';

  @override
  String get licenseImages => 'Bilder';

  @override
  String get licenseImagesText =>
      'Creative Commons Namensnennung – Weitergabe unter gleichen Bedingungen (CC BY-SA)';

  @override
  String itemScanned(String name, String quantity) {
    return '„$name“ hinzugefügt, jetzt $quantity';
  }

  @override
  String get householdNone =>
      'Dieses Gerät gehört noch zu keinem Haushalt. Einkauf und Produkte funktionieren auch ohne.';

  @override
  String get householdCreate => 'Haushalt anlegen';

  @override
  String get householdJoin => 'Haushalt beitreten';

  @override
  String get householdReadmission =>
      'Die Daten stammen von einem anderen Gerät. Dieses Gerät muss deshalb erneut in den Haushalt aufgenommen werden. Deine Daten sind noch da.';

  @override
  String get householdCreateHint =>
      'Alle Produkte und Einträge auf diesem Gerät bleiben erhalten und gehören dann zum Haushalt.';

  @override
  String get householdNotSaved =>
      'Der Haushalt konnte nicht angelegt werden. Es wurde nichts geändert.';

  @override
  String get householdNotLoaded => 'Der Haushalt konnte nicht geladen werden.';

  @override
  String get keyUnavailable =>
      'Der Schlüssel dieses Geräts lässt sich nicht lesen.';

  @override
  String get keyUnavailableHint =>
      'Die Verbindung zu anderen Geräten ist aus, alles andere funktioniert. Hilft ein neuer Versuch nicht, beende die App und öffne sie erneut.';

  @override
  String get members => 'Mitglieder';

  @override
  String get withoutMember => 'Noch keinem Mitglied zugeordnet';

  @override
  String get unknownDevice => 'Unbekanntes Gerät';

  @override
  String get deviceAdmit => 'Gerät aufnehmen';

  @override
  String get ownName => 'Dein Name';

  @override
  String get deviceName => 'Gerätename';

  @override
  String get inviteHint =>
      'Öffne auf dem anderen Gerät „Haushalt beitreten“. Lies dort diesen Code oder füge die kopierte Einladung ein.';

  @override
  String get inviteCode => 'QR-Code der Einladung';

  @override
  String get inviteCopy => 'Einladung kopieren';

  @override
  String get inviteCopied => 'Einladung kopiert';

  @override
  String inviteRemaining(String time) {
    return 'Noch $time gültig';
  }

  @override
  String get inviteNew => 'Neue Einladung';

  @override
  String get inviteExpired => 'Die Einladung ist nicht mehr gültig.';

  @override
  String get inviteLocked =>
      'Die Einladung wurde nach zu vielen Fehlversuchen beendet.';

  @override
  String get inviteImpossible =>
      'Dieses Gerät kann keine weiteren aufnehmen. Nimm das neue Gerät mit einem anderen Gerät des Haushalts auf.';

  @override
  String admitQuestion(String name) {
    return '„$name“ möchte beitreten.';
  }

  @override
  String get admitOwner => 'Wem gehört das Gerät?';

  @override
  String get admitOwn => 'Mein Gerät';

  @override
  String get admitNewMember => 'Neues Mitglied';

  @override
  String get memberName => 'Name des Mitglieds';

  @override
  String get admit => 'Aufnehmen';

  @override
  String get admitDecline => 'Ablehnen';

  @override
  String deviceAdmitted(String name) {
    return '„$name“ gehört jetzt zum Haushalt.';
  }

  @override
  String get deviceNotAdmitted => 'Das Gerät konnte nicht gespeichert werden.';

  @override
  String get invitation => 'Einladung';

  @override
  String get invitationHint =>
      'Lies den QR-Code auf dem anderen Gerät oder füge die Einladung als Text ein.';

  @override
  String get invitationScan => 'QR-Code lesen';

  @override
  String get invitationPaste => 'Einladung einfügen';

  @override
  String get join => 'Beitreten';

  @override
  String get joinSearching => 'Das andere Gerät wird gesucht …';

  @override
  String get joinSearchingHint =>
      'Food Storage muss dort geöffnet sein, im selben WLAN.';

  @override
  String get joinAsking => 'Bitte auf dem anderen Gerät bestätigen';

  @override
  String get joinInvalid => 'Das ist keine gültige Einladung.';

  @override
  String get joinExpired =>
      'Die Einladung ist abgelaufen. Erstelle auf dem anderen Gerät eine neue.';

  @override
  String get joinUsed =>
      'Die Einladung wurde schon verwendet. Erstelle auf dem anderen Gerät eine neue.';

  @override
  String get joinDeclined =>
      'Die Aufnahme wurde auf dem anderen Gerät abgelehnt.';

  @override
  String get joinNotFound =>
      'Das andere Gerät wurde nicht gefunden. Food Storage muss dort geöffnet sein, im selben WLAN.';

  @override
  String get joinBackupFailed =>
      'Die Sicherungskopie konnte nicht angelegt werden. Es wurde nichts geändert. Ist genug Speicher frei?';

  @override
  String get joinNotSaved =>
      'Der Beitritt konnte nicht gespeichert werden. Es wurde nichts geändert. Bitte versuche es mit einer neuen Einladung.';

  @override
  String get joined => 'Dieses Gerät gehört jetzt zum Haushalt.';

  @override
  String get joinDataTitle => 'Was soll mit deinen Daten geschehen?';

  @override
  String joinDataText(String products, String entries) {
    return 'Auf diesem Gerät gibt es $products und $entries. „Übernehmen“ macht sie zum Teil des Haushalts. „Leer beginnen“ löscht sie, sobald dieses Gerät aufgenommen ist.';
  }

  @override
  String joinDataProducts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Produkte',
      one: '1 Produkt',
    );
    return '$_temp0';
  }

  @override
  String joinDataEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Einträge auf der Einkaufsliste',
      one: '1 Eintrag auf der Einkaufsliste',
    );
    return '$_temp0';
  }

  @override
  String get joinKeep => 'Übernehmen';

  @override
  String get joinEmpty => 'Leer beginnen';

  @override
  String get scanInvitationHint =>
      'Halte den QR-Code der Einladung vor die Kamera.';

  @override
  String get scanNoInvitation => 'Dieser QR-Code ist keine gültige Einladung.';

  @override
  String get cameraInvitationHint =>
      'Du kannst die Einladung auch als Text einfügen.';

  @override
  String get cameraAllowHint =>
      'Zugriff erlauben: Einstellungen > Datenschutz & Sicherheit > Kamera.';

  @override
  String get searchWithoutHousehold =>
      'Ohne Haushalt wird nicht nach Geräten gesucht.';
}

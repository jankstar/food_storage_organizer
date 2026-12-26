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
  String get shoppingInput => 'What do you need?';

  @override
  String get shoppingAdd => 'Add';

  @override
  String get shoppingEmptyHint =>
      'Type what you need at the top and press Enter.';

  @override
  String itemAdded(String name) {
    return '“$name” added';
  }

  @override
  String itemIncreased(String name, String quantity) {
    return '“$name” increased to $quantity';
  }

  @override
  String itemDeleted(String name) {
    return '“$name” deleted';
  }

  @override
  String get itemNotSaved => 'The entry could not be saved.';

  @override
  String get undoImpossible =>
      'This is no longer possible, the entry has changed since then.';

  @override
  String get sort => 'Sort by';

  @override
  String get sortCategory => 'Category';

  @override
  String get sortName => 'Name';

  @override
  String get sortRecent => 'Recently added';

  @override
  String get inCart => 'In the cart';

  @override
  String get toCart => 'Put into cart';

  @override
  String get toList => 'Back to the list';

  @override
  String get completeShopping => 'Complete shopping';

  @override
  String get shoppingCompleted => 'Shopping completed';

  @override
  String get quantityMore => 'Increase quantity';

  @override
  String get quantityLess => 'Decrease quantity';

  @override
  String get itemDetails => 'Details';

  @override
  String get itemText => 'Text';

  @override
  String get itemTextMissing => 'Please enter a text.';

  @override
  String get itemQuantity => 'Quantity';

  @override
  String get itemQuantityZero => 'The quantity must be greater than 0.';

  @override
  String get itemNote => 'Note';

  @override
  String get itemMissing => 'This entry is no longer on the list.';

  @override
  String get createProduct => 'Create as product';

  @override
  String get openProduct => 'Open product';

  @override
  String get productUnknown => 'Unknown product';

  @override
  String openEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count open entries',
      one: '1 open entry',
    );
    return '$_temp0';
  }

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
  String get language => 'Language';

  @override
  String get languageSystem => 'System';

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

  @override
  String get productNew => 'New product';

  @override
  String get productEdit => 'Edit product';

  @override
  String get productsSearch => 'Search name or EAN';

  @override
  String get searchClear => 'Clear search';

  @override
  String get productsDeleted => 'Deleted';

  @override
  String get productsNotFound => 'No matching product found.';

  @override
  String get productsNoneDeleted => 'There are no deleted products.';

  @override
  String get productName => 'Name';

  @override
  String get productCategory => 'Category';

  @override
  String get productUnit => 'Unit';

  @override
  String get productPackage => 'Contents per package';

  @override
  String get productPackageHint => 'e.g. 500';

  @override
  String get productPackageUnit => 'Package unit';

  @override
  String get productEan => 'EAN';

  @override
  String get productStocked => 'Keep in storage';

  @override
  String get productMinStock => 'Minimum stock';

  @override
  String get productMaxStock => 'Maximum stock';

  @override
  String get maxStockTooSmall => 'Must not be less than the minimum stock.';

  @override
  String get productLocation => 'Default storage location';

  @override
  String get productMissing => 'This product no longer exists.';

  @override
  String get productNotSaved => 'The product could not be saved.';

  @override
  String get productNotDeleted => 'The product could not be deleted.';

  @override
  String productDeleted(String name) {
    return '“$name” deleted';
  }

  @override
  String get productInUseTitle => 'Product is still in use';

  @override
  String productInUseText(String name, String places) {
    return '“$name” cannot be deleted. It is still in use: $places.';
  }

  @override
  String get usedOnShoppingList => 'shopping list';

  @override
  String get usedInStorage => 'storage';

  @override
  String get loadFailed => 'The data could not be loaded.';

  @override
  String get none => 'Not specified';

  @override
  String get save => 'Save';

  @override
  String get delete => 'Delete';

  @override
  String get undo => 'Undo';

  @override
  String get restore => 'Restore';

  @override
  String get cancel => 'Cancel';

  @override
  String get ok => 'OK';

  @override
  String get open => 'Open';

  @override
  String get discardTitle => 'Discard changes?';

  @override
  String get discardText => 'Your input has not been saved yet.';

  @override
  String get discardCancel => 'Keep editing';

  @override
  String get discard => 'Discard';

  @override
  String get nameMissing => 'Please enter a name.';

  @override
  String nameTooLong(int max) {
    return 'At most $max characters.';
  }

  @override
  String get nameExistsTitle => 'Product already exists';

  @override
  String nameExistsText(String name) {
    return '“$name” already exists. Do you want to use the existing product? Your input will then be discarded.';
  }

  @override
  String get nameExistsOpen => 'Use existing';

  @override
  String get nameExistsCreate => 'Create anyway';

  @override
  String nameExistsRenameText(String name) {
    return '“$name” already exists. Do you want to open the existing product? Your input will then be discarded.';
  }

  @override
  String get nameExistsRenameOpen => 'Open existing';

  @override
  String get nameExistsRename => 'Use name anyway';

  @override
  String get nameDeletedTitle => 'Deleted product found';

  @override
  String nameDeletedText(String name) {
    return '“$name” exists as a deleted product. If you restore it, it opens with its previous details. Your new input will not be kept.';
  }

  @override
  String get nameDeletedCreate => 'Create new';

  @override
  String get eanAdd => 'Add EAN';

  @override
  String eanRemove(String ean) {
    return 'Remove EAN $ean';
  }

  @override
  String get eanMissing => 'Please enter an EAN.';

  @override
  String get eanInvalid => 'An EAN has 8 or 13 digits.';

  @override
  String get eanCheckDigit => 'The check digit is wrong. Please check the EAN.';

  @override
  String get eanTakenTitle => 'EAN already in use';

  @override
  String eanTakenText(String ean, String name) {
    return 'The EAN $ean belongs to “$name”.';
  }

  @override
  String get eanMove => 'Move EAN';

  @override
  String get quantityMissing => 'Please enter a quantity.';

  @override
  String get quantityInvalid => 'Please enter a number.';

  @override
  String get quantityNegative => 'The quantity must not be negative.';

  @override
  String get quantityAmbiguous =>
      'Ambiguous. Please enter it without thousands separators.';

  @override
  String get quantityTooManyDecimals => 'At most three decimal places.';

  @override
  String get quantityTooLarge => 'The quantity is too large.';

  @override
  String get unitMissing => 'Please choose a unit.';

  @override
  String get unitPiece => 'Piece';

  @override
  String get unitLitre => 'Litre';

  @override
  String get unitMillilitre => 'Millilitre';

  @override
  String get unitKilogram => 'Kilogram';

  @override
  String get unitGram => 'Gram';

  @override
  String get unitBottle => 'Bottle';

  @override
  String get unitCan => 'Can';

  @override
  String get unitJar => 'Jar';

  @override
  String get unitBag => 'Bag';

  @override
  String get unitNet => 'Net bag';

  @override
  String get locationCellar => 'Cellar';

  @override
  String get locationKitchen => 'Kitchen';

  @override
  String get locationFridge => 'Fridge';

  @override
  String get locationColdRoom => 'Cold room';

  @override
  String get locationOther => 'Other';

  @override
  String get locationUnknown => 'Unknown storage location';

  @override
  String get categoryAll => 'All categories';

  @override
  String get categoryNone => 'No category';

  @override
  String get categoryOther => 'Other';

  @override
  String get categorySpices => 'Spices/salt/sugar';

  @override
  String get categoryStaples => 'Flour/rice/pulses';

  @override
  String get categoryProduce => 'Potatoes/vegetables/fruit';

  @override
  String get categoryMeatFish => 'Meat/sausage/fish';

  @override
  String get categoryDairyVegan => 'Cheese/dairy/vegan';

  @override
  String get categoryDrinks => 'Drinks';

  @override
  String get categoryOilsFats => 'Cooking oil/fat/margarine';

  @override
  String get categorySnacks => 'Snacks/biscuits';

  @override
  String get categoryCannedSoups => 'Soups/sauces/canned food';

  @override
  String get categorySweets => 'Sweets';

  @override
  String get categoryCutlery => 'Knives/cutlery';

  @override
  String get categoryCleaning => 'Cleaning/care';

  @override
  String get categoryTextiles => 'Textiles/shoes/bags';

  @override
  String get categoryPackaging => 'Packaging/storage';

  @override
  String get categoryCosmetics => 'Cosmetics/personal care';

  @override
  String get categoryDrugs => 'Medicines';

  @override
  String get categoryOfficeSupplies => 'Stationery/furniture';

  @override
  String get categoryFuels => 'Fuel/gas/petrol';

  @override
  String get categoryAppliances => 'Electrical appliances';

  @override
  String get categoryVehicles => 'Bicycle/car/accessories';
}

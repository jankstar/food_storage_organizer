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
  String get shoppingModeAdd => 'Add';

  @override
  String get shoppingModeSearch => 'Search';

  @override
  String get shoppingSearch => 'Search the list';

  @override
  String get shoppingNotFound => 'Not on the list';

  @override
  String shoppingPut(String name) {
    return 'Put “$name” on the list';
  }

  @override
  String get keyboardHide => 'Hide keyboard';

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
  String get unitBox => 'Box';

  @override
  String get unitNet => 'Net bag';

  @override
  String unitsPiece(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Pieces',
      one: 'Piece',
    );
    return '$_temp0';
  }

  @override
  String unitsBottle(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Bottles',
      one: 'Bottle',
    );
    return '$_temp0';
  }

  @override
  String unitsCan(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cans',
      one: 'Can',
    );
    return '$_temp0';
  }

  @override
  String unitsJar(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Jars',
      one: 'Jar',
    );
    return '$_temp0';
  }

  @override
  String unitsBag(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Bags',
      one: 'Bag',
    );
    return '$_temp0';
  }

  @override
  String unitsBox(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Boxes',
      one: 'Box',
    );
    return '$_temp0';
  }

  @override
  String unitsNet(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Net bags',
      one: 'Net bag',
    );
    return '$_temp0';
  }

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
  String get categoryUnknown => 'Unknown category';

  @override
  String get categorySpices => 'Spices/salt/sugar';

  @override
  String get categoryStaples => 'Flour/rice/pulses';

  @override
  String get categoryBakery => 'Bread/bakery';

  @override
  String get categoryBreakfast => 'Breakfast/spreads';

  @override
  String get categoryProduce => 'Potatoes/vegetables/fruit';

  @override
  String get categoryMeatFish => 'Meat/sausage/fish';

  @override
  String get categoryDairyVegan => 'Cheese/dairy/vegan';

  @override
  String get categoryEggs => 'Eggs';

  @override
  String get categoryFrozen => 'Frozen food/ice cream';

  @override
  String get categoryDrinks => 'Drinks';

  @override
  String get categoryCoffeeTea => 'Coffee/tea';

  @override
  String get categoryOilsFats => 'Cooking oil/fat/margarine';

  @override
  String get categorySnacks => 'Snacks/biscuits';

  @override
  String get categoryCannedSoups => 'Soups/canned food/ready meals';

  @override
  String get categorySweets => 'Sweets';

  @override
  String get categoryCutlery => 'Knives/cutlery';

  @override
  String get categoryCleaning => 'Cleaning/laundry/household paper';

  @override
  String get categoryTextiles => 'Textiles/shoes/bags';

  @override
  String get categoryPackaging => 'Packaging/storage';

  @override
  String get categoryPets => 'Pet supplies';

  @override
  String get categoryGarden => 'Garden/balcony';

  @override
  String get categorySeasonal => 'Seasonal/decoration/party';

  @override
  String get categoryCosmetics => 'Cosmetics/personal care';

  @override
  String get categoryDrugs => 'Medicines/dressings/vitamins';

  @override
  String get categoryOfficeSupplies => 'Stationery/office supplies';

  @override
  String get categoryFuels => 'Motor fuels/heating fuels';

  @override
  String get categoryAppliances => 'Electrical appliances/accessories';

  @override
  String get categoryVehicles => 'Bicycle/car/accessories';

  @override
  String get categoryTools => 'Tools/hardware store';

  @override
  String get categoryMisc => 'Miscellaneous/unsorted';

  @override
  String get scan => 'Scan';

  @override
  String get scanHint => 'Hold the barcode in front of the camera.';

  @override
  String get torchOn => 'Turn on torch';

  @override
  String get torchOff => 'Turn off torch';

  @override
  String get cameraStarting => 'Starting camera …';

  @override
  String get cameraDenied => 'The app is not allowed to use the camera.';

  @override
  String get cameraDeniedHint =>
      'Allow access: Settings > Privacy & Security > Camera. You can also type the EAN above.';

  @override
  String get cameraMissing => 'No camera was found.';

  @override
  String get cameraMissingHint => 'You can type the EAN above.';

  @override
  String get cameraFailed => 'The camera could not be started.';

  @override
  String get eanType => 'Type EAN';

  @override
  String get eanUse => 'Use EAN';

  @override
  String eanDeletedText(String ean, String name) {
    return 'The EAN $ean belongs to the deleted product “$name”. Do you want to restore it or create a new product?';
  }

  @override
  String get lookupRunning => 'Searching Open Food Facts …';

  @override
  String get lookupFound =>
      'Data from Open Food Facts. It comes from volunteers, so please check it.';

  @override
  String get lookupSource => 'View product at Open Food Facts';

  @override
  String get lookupUnknown =>
      'Open Food Facts does not know this EAN. Please enter the name yourself.';

  @override
  String get lookupOffline =>
      'No internet connection. Please enter the name yourself.';

  @override
  String get lookupTimeout =>
      'Open Food Facts did not answer in time. Please enter the name yourself.';

  @override
  String get lookupBusy =>
      'Open Food Facts is overloaded right now. Please enter the name yourself.';

  @override
  String get lookupFailed =>
      'The search at Open Food Facts failed. Please enter the name yourself.';

  @override
  String get searchInternet => 'Search the internet';

  @override
  String get linkNotOpened => 'The browser could not be opened.';

  @override
  String get loadImages => 'Load pictures from the internet';

  @override
  String get dataSources => 'Data sources';

  @override
  String get openFoodFacts => 'Open Food Facts';

  @override
  String get openFoodFactsText =>
      'Product data and pictures, together with Open Beauty Facts, Open Products Facts and Open Pet Food Facts';

  @override
  String get licenseDatabase => 'Database';

  @override
  String get licenseDatabaseText => 'Open Database License (ODbL)';

  @override
  String get licenseContents => 'Contents of the database';

  @override
  String get licenseContentsText => 'Database Contents License (DbCL)';

  @override
  String get licenseImages => 'Pictures';

  @override
  String get licenseImagesText =>
      'Creative Commons Attribution-ShareAlike (CC BY-SA)';

  @override
  String itemScanned(String name, String quantity) {
    return '“$name” added, now $quantity';
  }
}

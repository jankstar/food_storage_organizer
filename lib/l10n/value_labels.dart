import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_language.dart';
import '../core/category.dart';
import '../core/ean.dart';
import '../core/quantity.dart';
import '../core/shopping_sort.dart';
import '../core/unit.dart';
import '../data/repositories/product_usage.dart';
import '../data/repositories/shopping_item.dart';
import '../data/repositories/storage_location_repository.dart';
import '../network/discovery/discovery_controller.dart';
import '../network/pairing/pairing_joiner.dart';
import '../network/signaling/connect_policy.dart';
import '../network/signaling/handshake_result.dart';
import '../network/transport/sync_transport.dart';
import '../network/transport/test_messages.dart';
import 'app_localizations.dart';

// Translates values of the other layers for the user interface. The event log
// has its own texts.

extension ConnectModeLabel on ConnectMode {
  String label(AppLocalizations l10n) => switch (this) {
    ConnectMode.automatic => l10n.connectModeAutomatic,
    ConnectMode.button => l10n.connectModeButton,
  };
}

extension AppLanguageLabel on AppLanguage {
  /// Languages are always named in their own language (B-07).
  String label(AppLocalizations l10n) => switch (this) {
    AppLanguage.system => l10n.languageSystem,
    AppLanguage.german => 'Deutsch',
    AppLanguage.english => 'English',
  };
}

extension SearchStateLabel on SearchState {
  String label(AppLocalizations l10n) => switch (this) {
    SearchState.stopped => l10n.searchStopped,
    SearchState.starting => l10n.searchStarting,
    SearchState.running => l10n.searchRunning,
    SearchState.failed => l10n.searchFailed,
  };
}

extension RejectReasonLabel on RejectReason {
  String label(AppLocalizations l10n) => switch (this) {
    RejectReason.certificate => l10n.rejectedCertificate,
    RejectReason.signature => l10n.rejectedSignature,
    RejectReason.deviceId => l10n.rejectedDeviceId,
    RejectReason.byPeer => l10n.rejectedByPeer,
  };
}

extension JoinFailureLabel on JoinFailure {
  String label(AppLocalizations l10n) => switch (this) {
    JoinFailure.invalid => l10n.joinInvalid,
    JoinFailure.expired => l10n.joinExpired,
    JoinFailure.used => l10n.joinUsed,
    JoinFailure.declined => l10n.joinDeclined,
    JoinFailure.notFound => l10n.joinNotFound,
    JoinFailure.incompatible => l10n.updateRequired,
    JoinFailure.backup => l10n.joinBackupFailed,
    JoinFailure.notSaved => l10n.joinNotSaved,
  };
}

extension DisconnectReasonLabel on DisconnectReason {
  String label(AppLocalizations l10n) => switch (this) {
    DisconnectReason.user => l10n.disconnectedByUser,
    DisconnectReason.peer => l10n.disconnectedByPeer,
    DisconnectReason.paused => l10n.disconnectedPaused,
    DisconnectReason.silence => l10n.disconnectedSilence,
    DisconnectReason.lost => l10n.disconnectedLost,
    DisconnectReason.setup => l10n.disconnectedSetup,
  };
}

extension TestResultLabel on TestResult {
  String label(AppLocalizations l10n) => switch (this) {
    TestResult.pending => l10n.testPending,
    TestResult.unchanged => l10n.testUnchanged,
    TestResult.changed => l10n.testChanged,
    TestResult.tooLong => l10n.testTooLong,
    TestResult.failed => l10n.testFailed,
  };
}

extension ProductCategoryLabel on ProductCategory {
  String label(AppLocalizations l10n) => switch (this) {
    ProductCategory.spices => l10n.categorySpices,
    ProductCategory.staples => l10n.categoryStaples,
    ProductCategory.bakery => l10n.categoryBakery,
    ProductCategory.breakfast => l10n.categoryBreakfast,
    ProductCategory.produce => l10n.categoryProduce,
    ProductCategory.meatFish => l10n.categoryMeatFish,
    ProductCategory.dairyVegan => l10n.categoryDairyVegan,
    ProductCategory.eggs => l10n.categoryEggs,
    ProductCategory.frozen => l10n.categoryFrozen,
    ProductCategory.drinks => l10n.categoryDrinks,
    ProductCategory.coffeeTea => l10n.categoryCoffeeTea,
    ProductCategory.oilsFats => l10n.categoryOilsFats,
    ProductCategory.snacks => l10n.categorySnacks,
    ProductCategory.cannedSoups => l10n.categoryCannedSoups,
    ProductCategory.sweets => l10n.categorySweets,
    ProductCategory.cutlery => l10n.categoryCutlery,
    ProductCategory.cleaning => l10n.categoryCleaning,
    ProductCategory.textiles => l10n.categoryTextiles,
    ProductCategory.packaging => l10n.categoryPackaging,
    ProductCategory.pets => l10n.categoryPets,
    ProductCategory.garden => l10n.categoryGarden,
    ProductCategory.seasonal => l10n.categorySeasonal,
    ProductCategory.cosmetics => l10n.categoryCosmetics,
    ProductCategory.drugs => l10n.categoryDrugs,
    ProductCategory.officeSupplies => l10n.categoryOfficeSupplies,
    ProductCategory.fuels => l10n.categoryFuels,
    ProductCategory.appliances => l10n.categoryAppliances,
    ProductCategory.vehicles => l10n.categoryVehicles,
    ProductCategory.tools => l10n.categoryTools,
    ProductCategory.misc => l10n.categoryMisc,
  };
}

/// Label of a stored category code, which this version may not know.
String categoryLabel(AppLocalizations l10n, String? code) => code == null
    ? l10n.categoryNone
    : ProductCategory.tryParse(code)?.label(l10n) ?? l10n.categoryUnknown;

extension UnitLabel on Unit {
  String label(AppLocalizations l10n) => switch (this) {
    Unit.piece => l10n.unitPiece,
    Unit.l => l10n.unitLitre,
    Unit.ml => l10n.unitMillilitre,
    Unit.kg => l10n.unitKilogram,
    Unit.g => l10n.unitGram,
    Unit.bottle => l10n.unitBottle,
    Unit.can => l10n.unitCan,
    Unit.jar => l10n.unitJar,
    Unit.bag => l10n.unitBag,
    Unit.box => l10n.unitBox,
    Unit.net => l10n.unitNet,
  };
}

/// Label of a stored unit code. An unknown one is shown as it is.
String unitLabel(AppLocalizations l10n, String code) =>
    Unit.tryParse(code)?.label(l10n) ?? code;

/// All units to choose from, plus [stored] if this version does not know it.
List<DropdownMenuItem<String>> unitItems(
  AppLocalizations l10n,
  String? stored,
) => [
  for (final code in {for (final unit in Unit.values) unit.code, ?stored})
    DropdownMenuItem(value: code, child: Text(unitLabel(l10n, code))),
];

/// Quantity with unit, such as "1.5 kg" or "2 × Bottle".
String quantityLabel(AppLocalizations l10n, int quantity, String unit) {
  final number = formatQuantity(quantity, l10n.localeName);
  return switch (Unit.tryParse(unit)) {
    // Their codes are the usual symbols.
    Unit.l || Unit.ml || Unit.kg || Unit.g => '$number $unit',
    _ => '$number × ${unitLabel(l10n, unit)}',
  };
}

/// Quantity of an entry with what one package holds, such as
/// "2 × Bottle (750 ml)" (B-26).
String entryQuantityLabel(AppLocalizations l10n, ShoppingEntry entry) {
  final label = quantityLabel(l10n, entry.quantity, entry.unit);
  final package = entry.package;
  if (package == null) return label;
  final number = formatQuantity(package.quantity, l10n.localeName);
  final count = package.quantity / 1000;
  final unit = switch (Unit.tryParse(package.unit)) {
    Unit.piece => l10n.unitsPiece(count),
    Unit.bottle => l10n.unitsBottle(count),
    Unit.can => l10n.unitsCan(count),
    Unit.jar => l10n.unitsJar(count),
    Unit.bag => l10n.unitsBag(count),
    Unit.box => l10n.unitsBox(count),
    Unit.net => l10n.unitsNet(count),
    // Symbols, and codes of newer versions.
    Unit.l || Unit.ml || Unit.kg || Unit.g || null => package.unit,
  };
  return '$label ($number $unit)';
}

extension ShoppingSortLabel on ShoppingSort {
  String label(AppLocalizations l10n) => switch (this) {
    ShoppingSort.category => l10n.sortCategory,
    ShoppingSort.name => l10n.sortName,
    ShoppingSort.recent => l10n.sortRecent,
  };
}

/// The product may not have arrived from another device yet.
String entryName(AppLocalizations l10n, ShoppingEntry entry) =>
    entry.name ?? l10n.productUnknown;

extension QuantityErrorLabel on QuantityError {
  String label(AppLocalizations l10n) => switch (this) {
    QuantityError.empty => l10n.quantityMissing,
    QuantityError.invalid => l10n.quantityInvalid,
    QuantityError.negative => l10n.quantityNegative,
    QuantityError.ambiguous => l10n.quantityAmbiguous,
    QuantityError.tooManyDecimals => l10n.quantityTooManyDecimals,
    QuantityError.tooLarge => l10n.quantityTooLarge,
  };
}

extension EanErrorLabel on EanError {
  String label(AppLocalizations l10n) => switch (this) {
    EanError.empty => l10n.eanMissing,
    EanError.invalid => l10n.eanInvalid,
    EanError.checkDigit => l10n.eanCheckDigit,
  };
}

extension ProductUsePlaceLabel on ProductUsePlace {
  String label(AppLocalizations l10n) => switch (this) {
    ProductUsePlace.shoppingList => l10n.usedOnShoppingList,
    ProductUsePlace.storage => l10n.usedInStorage,
  };
}

extension StorageLocationLabel on StorageLocation {
  /// Names given by the user stay as they are.
  String label(AppLocalizations l10n) => switch (defaultSymbol) {
    'cellar' => l10n.locationCellar,
    'kitchen' => l10n.locationKitchen,
    'fridge' => l10n.locationFridge,
    'cold_room' => l10n.locationColdRoom,
    'other' => l10n.locationOther,
    _ => name,
  };
}

/// Local time such as "17:42" or "5:42 PM", as set in the system.
String formatTime(BuildContext context, DateTime time) {
  final locale = AppLocalizations.of(context).localeName;
  final format = MediaQuery.alwaysUse24HourFormatOf(context)
      ? DateFormat.Hm(locale)
      : DateFormat.jm(locale);
  return format.format(time.toLocal());
}

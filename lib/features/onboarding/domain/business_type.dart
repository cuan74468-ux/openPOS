import 'package:pos_app/l10n/pos_locale.dart';
import 'package:pos_app/core/providers/feature_flags.dart';

/// "What kind of business?" — the first setup step. Stored as its [name]
/// under the settings key `business_type`; read back only through
/// [parseBusinessType].
enum BusinessType {
  foodTruck('food truck or stand'),
  cafe('cafe or counter'),
  restaurant('restaurant with tables'),
  retail('retail shop'),
  marketStall('market stall or craft seller'),
  services('services'),
  other('something else');

  const BusinessType(this.usageLabel);

  /// Shown in setup.
  String get label => switch (this) {
        BusinessType.foodTruck => posStrings.foodTruckOrStand,
        BusinessType.cafe => posStrings.cafOrCounterService,
        BusinessType.restaurant => posStrings.restaurantWithTables,
        BusinessType.retail => posStrings.retailShop,
        BusinessType.marketStall => posStrings.marketStallOrCraftSeller,
        BusinessType.services => posStrings.servicesSalonRepair,
        BusinessType.other => posStrings.somethingElse,
      };

  /// The fixed lowercase text of the usage summary's "Business type:" line.
  final String usageLabel;
}

/// The stored value, or null for a missing or unknown one.
BusinessType? parseBusinessType(Object? raw) =>
    raw is String ? BusinessType.values.asNameMap()[raw] : null;

/// On in EVERY preset, the minimal ones and "Start minimal" included
/// (owner decision).
const kAlwaysSuggested = {
  Feature.reviewReminder,
  Feature.usageCounting,
  Feature.whatsNew,
  Feature.themeToggle,
  Feature.guides,
};

/// The non-minimal presets also print automatically.
const _app = {...kAlwaysSuggested, Feature.autoPrint};

/// What setup suggests for each business type. Anything not listed is off.
/// Something else is minimal: [kAlwaysSuggested] only. Market stall is
/// minimal plus End-of-day close (a cash-heavy day that ends with a count).
/// A preset only sets switches: it never touches data.
const Map<BusinessType, Set<Feature>> kPresets = {
  BusinessType.foodTruck: {
    ..._app,
    Feature.tips,
    Feature.endOfDay,
    Feature.heldTickets,
    Feature.discounts,
    Feature.taxes,
    Feature.dashboardExtras,
  },
  BusinessType.cafe: {
    ..._app,
    Feature.tips,
    Feature.endOfDay,
    Feature.heldTickets,
    Feature.discounts,
    Feature.taxes,
    Feature.customers,
    Feature.loyalty,
    Feature.dashboardExtras,
  },
  BusinessType.restaurant: {
    ..._app,
    Feature.tips,
    Feature.endOfDay,
    Feature.tables,
    Feature.heldTickets,
    Feature.discounts,
    Feature.taxes,
    Feature.dashboardExtras,
  },
  BusinessType.retail: {
    ..._app,
    Feature.stockTracking,
    Feature.customers,
    Feature.discounts,
    Feature.taxes,
    Feature.units,
    Feature.bundles,
    Feature.costProfit,
    Feature.expenses,
    Feature.csvImportExport,
    Feature.dashboardExtras,
  },
  BusinessType.marketStall: {...kAlwaysSuggested, Feature.endOfDay},
  BusinessType.services: {
    ..._app,
    Feature.tips,
    Feature.customers,
    Feature.discounts,
    Feature.taxes,
    Feature.expenses,
  },
  BusinessType.other: kAlwaysSuggested,
};

// Keep persisted feature names and all existing shop settings intact.
// Local templates affect new shops only. Optional modules remain in Fitur.
Set<Feature> _localPreset(BusinessType type) => {
      Feature.themeToggle,
      Feature.guides,
      Feature.endOfDay,
      Feature.expenses,
      Feature.discounts,
      Feature.dashboardExtras,
      if (type == BusinessType.restaurant) Feature.tables,
      if (const {
        BusinessType.foodTruck,
        BusinessType.cafe,
        BusinessType.restaurant,
        BusinessType.services
      }.contains(type))
        Feature.heldTickets,
      // Warung makan dan gerobak berbagi pilihan foodTruck.
      if (const {
        BusinessType.foodTruck,
        BusinessType.restaurant,
        BusinessType.cafe,
        BusinessType.retail,
      }.contains(type)) ...{
        Feature.stockTracking,
        Feature.units,
        Feature.costProfit,
      },
      if (type == BusinessType.retail) Feature.csvImportExport,
      if (type == BusinessType.services) Feature.customers,
    };

/// Every switch as [type]'s preset sets it.
Map<Feature, bool> presetSwitches(BusinessType type) {
  final enabled = indonesiaOnly ? _localPreset(type) : kPresets[type]!;
  return {for (final f in Feature.values) f: enabled.contains(f)};
}

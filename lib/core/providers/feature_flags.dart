import 'package:pos_app/l10n/pos_locale.dart';
import 'package:flutter/foundation.dart' show immutable, listEquals;

import 'package:pos_app/core/build_flags.dart' show cloudBackupAvailable;

/// Every optional part of the app that the shopkeeper can switch off in
/// Features, so the app stays as small as their shop needs.
///
/// Everything not listed here is always on (catalogue, cart, cash and card
/// payment, receipts, order history, refunds, core reports, backup, printer
/// setup and manual print, audit log, settings, help).
///
/// Order matters: it is the order of the Features screen, and a child is
/// listed straight after its parent.
///
enum Feature {
  customers(),
  loyalty(
      label: 'Loyalty points',
      description: 'Customers earn points on sales and spend them at payment.',
      parent: Feature.customers),
  heldTickets(),
  tables(parent: Feature.heldTickets),
  discounts(),
  taxes(),
  tips(defaultOn: false),
  endOfDay(defaultOn: false),
  stockTracking(
      label: 'Stock tracking',
      description:
          'Count stock, take it off on each sale, and show low-stock badges.'),
  bundles(parent: Feature.stockTracking),
  units(
      label: 'Units',
      description:
          'Sell a product in a second unit too, like a box or a dozen.'),
  costProfit(),
  expenses(),
  dashboardExtras(),
  csvImportExport(),
  autoPrint(),
  reviewReminder(),
  usageCounting(),
  whatsNew(),
  themeToggle(),
  guides(),
  // Exists only in a cloud build on a device with store purchases (see
  // [available]); never in a preset or kAlwaysSuggested.
  cloudBackup(
      label: 'Cloud backup',
      description:
          'Keeps a copy of your shop on our server. Optional and paid. Not '
          'encrypted by the app.',
      defaultOn: false);

  const Feature({
    String label = '',
    String description = '',
    this.parent,
    this.defaultOn = true,
  })  : _label = label,
        _description = description;

  /// Name on the Features screen.
  final String _label;
  String get label => switch (this) {
        Feature.customers => posStrings.customers,
        Feature.heldTickets => posStrings.heldTickets,
        Feature.tables => posStrings.tables,
        Feature.discounts => posStrings.discounts,
        Feature.taxes => posStrings.taxes,
        Feature.tips => posStrings.tips,
        Feature.endOfDay => posStrings.endOfDayClose,
        Feature.bundles => posStrings.bundles,
        Feature.costProfit => posStrings.costAndProfit,
        Feature.expenses => posStrings.expenses,
        Feature.dashboardExtras => posStrings.dashboardExtras,
        Feature.csvImportExport => posStrings.csvImportAndExport,
        Feature.autoPrint => posStrings.autoPrintReceipts,
        Feature.reviewReminder => posStrings.reviewReminder,
        Feature.usageCounting => posStrings.usageCounting,
        Feature.whatsNew => posStrings.showWhatSNewAfterUpdates,
        Feature.themeToggle => posStrings.dayNightButton,
        Feature.guides => posStrings.guides,
        Feature.loyalty when indonesiaOnly => 'Poin pelanggan',
        Feature.stockTracking when indonesiaOnly => 'Pencatatan stok',
        Feature.units when indonesiaOnly => 'Satuan jual',
        _ => _label,
      };

  /// One plain line on what it does.
  final String _description;
  String get description => switch (this) {
        Feature.customers => posStrings.keepACustomerListAndAddA,
        Feature.heldTickets => posStrings.saveACartAsATicketAnd,
        Feature.tables => posStrings.giveATicketATableForTable,
        Feature.discounts => posStrings.takeAnAmountOrAPercentageOff,
        Feature.taxes => posStrings.addTaxToSalesAndKeepA,
        Feature.tips => posStrings.addATipAtPaymentAndTrack,
        Feature.endOfDay => posStrings.countTheCashDrawerCloseTheDay,
        Feature.bundles => posStrings.sellAProductMadeOfOtherProducts,
        Feature.costProfit => posStrings.recordPurchasePricesAndSeeCostOf,
        Feature.expenses => posStrings.recordShopExpensesAndTakeThemOff,
        Feature.dashboardExtras =>
          posStrings.salesChartPaymentMixAndTopProducts,
        Feature.csvImportExport =>
          posStrings.moveProductsCustomersExpensesAndOrdersIn,
        Feature.autoPrint => posStrings.printTheReceiptAsSoonAsA,
        Feature.reviewReminder => posStrings.nowAndThenAfterASaleAsk,
        Feature.usageCounting => posStrings.countWhichFeaturesYouUseTheCounts,
        Feature.whatsNew => posStrings.afterABigUpdateShowWhatChanged,
        Feature.themeToggle => posStrings.aSunMoonButtonAtTheTop,
        Feature.guides => posStrings.learnATaskByFollowingTheOrange,
        Feature.loyalty when indonesiaOnly =>
          'Pelanggan mendapat poin belanja dan bisa menukarnya saat membayar.',
        Feature.stockTracking when indonesiaOnly =>
          'Stok berkurang saat terjual. Produk yang hampir habis diberi tanda.',
        Feature.units when indonesiaOnly =>
          'Jual satu produk dalam dua satuan, misalnya botol dan dus.',
        _ => _description,
      };

  /// The feature this one needs: it is off whenever its parent is off.
  final Feature? parent;

  /// The value when nothing is stored yet (an upgrade, or a skipped setup):
  /// on for every feature that existed before, off for a later one that
  /// must not appear by itself (Tips).
  final bool defaultOn;

  /// Whether this feature exists on this install. Every feature does,
  /// except [cloudBackup] outside a cloud build with store purchases: then
  /// it has no row anywhere and is always off.
  bool get available {
    if (indonesiaOnly &&
        const {
          Feature.reviewReminder,
          Feature.usageCounting,
          Feature.whatsNew,
          Feature.cloudBackup,
        }.contains(this)) {
      return false;
    }
    return this != Feature.cloudBackup || cloudBackupAvailable;
  }

  /// The features that exist on this install ([available]), in order: what
  /// the Features screen and the setup suggestions list.
  static List<Feature> get shown => [
        for (final f in Feature.values)
          if (f.available) f
      ];
}

/// Settings-box key of the stored switches: a map of [Feature.name] → bool.
/// Loyalty is not in it: `kLoyaltyEnabled` stays its source of truth.
const kFeaturesKey = 'features_v1';

/// The feature switches, read once from the settings box with the rest of
/// `AppSettings`.
///
/// [stored] is what each switch says; the getters ([isOn], [customers], …)
/// are the EFFECTIVE values — the own switch AND every parent's. A child's
/// stored value survives its parent being switched off, so turning
/// Customers back on brings Loyalty back as it was.
@immutable
class FeatureFlags {
  FeatureFlags._(this._own) : _on = _effective(_own);

  /// Every feature at its default.
  factory FeatureFlags.defaults({bool loyalty = false}) =>
      FeatureFlags.fromStored(const {}, loyalty: loyalty);

  /// From the `features_v1` map (anything not a bool, or missing, is the
  /// default) and the loyalty switch.
  factory FeatureFlags.fromStored(Map<Object?, Object?> raw,
          {required bool loyalty}) =>
      FeatureFlags._(List.unmodifiable([
        for (final f in Feature.values)
          if (f == Feature.loyalty)
            loyalty
          else
            switch (raw[f.name]) { final bool v => v, _ => f.defaultOn },
      ]));

  /// Every switch exactly as given; features left out are off.
  factory FeatureFlags.only(Set<Feature> on) => FeatureFlags._(
      List.unmodifiable([for (final f in Feature.values) on.contains(f)]));

  final List<bool> _own;
  final List<bool> _on;

  static List<bool> _effective(List<bool> own) {
    final on = List<bool>.filled(own.length, false);
    // Parents are declared before their children, so one pass is enough.
    for (final f in Feature.values) {
      final p = f.parent;
      on[f.index] = own[f.index] && (p == null || on[p.index]) && f.available;
    }
    return List.unmodifiable(on);
  }

  /// What [f]'s own switch says, whatever its parent says.
  bool stored(Feature f) => _own[f.index];

  /// Whether [f] is on: its own switch and its parent's.
  bool isOn(Feature f) => _on[f.index];

  /// A copy with [f]'s own switch set to [on].
  FeatureFlags withStored(Feature f, bool on) =>
      FeatureFlags._(List.unmodifiable([..._own]..[f.index] = on));

  /// The `features_v1` map to store: every switch but loyalty.
  Map<String, bool> toStored() => {
        for (final f in Feature.values)
          if (f != Feature.loyalty) f.name: _own[f.index],
      };

  bool get customers => isOn(Feature.customers);
  bool get loyalty => isOn(Feature.loyalty);
  bool get heldTickets => isOn(Feature.heldTickets);
  bool get tables => isOn(Feature.tables);
  bool get discounts => isOn(Feature.discounts);
  bool get taxes => isOn(Feature.taxes);
  bool get tips => isOn(Feature.tips);
  bool get endOfDay => isOn(Feature.endOfDay);
  bool get stockTracking => isOn(Feature.stockTracking);
  bool get bundles => isOn(Feature.bundles);
  bool get units => isOn(Feature.units);
  bool get costProfit => isOn(Feature.costProfit);
  bool get expenses => isOn(Feature.expenses);
  bool get dashboardExtras => isOn(Feature.dashboardExtras);
  bool get csvImportExport => isOn(Feature.csvImportExport);
  bool get autoPrint => isOn(Feature.autoPrint);
  bool get reviewReminder => isOn(Feature.reviewReminder);
  bool get usageCounting => isOn(Feature.usageCounting);
  bool get guides => isOn(Feature.guides);
  bool get cloudBackup => isOn(Feature.cloudBackup);

  @override
  bool operator ==(Object other) =>
      other is FeatureFlags && listEquals(other._own, _own);

  @override
  int get hashCode => Object.hashAll(_own);

  @override
  String toString() => 'FeatureFlags(${[
        for (final f in Feature.values)
          if (isOn(f)) f.name
      ].join(', ')})';
}

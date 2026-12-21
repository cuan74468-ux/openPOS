import 'package:pos_app/l10n/pos_locale.dart';
import 'package:flutter/material.dart';
import 'package:pos_app/features/guides/presentation/guides_section.dart';
import 'package:pos_app/features/help/presentation/article_detail_screen.dart';
import 'package:pos_app/features/side_nav/presentation/side_nav.dart';

class LearnScreen extends StatelessWidget {
  const LearnScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Scaffold(
      drawer: const PosDrawer(),
      appBar: AppBar(title: Text(posStrings.learn)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Guides, when switched on: learn a task by doing it.
          const GuidesSection(),
          for (final a in _articles)
            _ArticleCard(
              category: a.category,
              title: a.title,
              description: a.description,
              readTime: a.readTime,
              icon: a.icon,
              cs: cs,
              tt: tt,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ArticleDetailScreen(
                    category: a.category,
                    title: a.title,
                    icon: a.icon,
                    readTime: a.readTime,
                    sections: a.sections,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Article data ──────────────────────────────────────────────────────────────

class _Article {
  const _Article({
    required this.category,
    required this.title,
    required this.description,
    required this.readTime,
    required this.icon,
    required this.sections,
  });
  final String category;
  final String title;
  final String description;
  final String readTime;
  final IconData icon;
  final List<ArticleSection> sections;
}

final _articles = <_Article>[
  _Article(
    category: posStrings.gettingStarted,
    title: posStrings.settingUpYourStore,
    description: posStrings.setYourStoreNameCurrencyAndTax,
    readTime: posStrings.min,
    icon: Icons.store_outlined,
    sections: [
      ArticleSection(
        heading: posStrings.openStoreSettings,
        steps: [
          posStrings.tapTheMenuInTheTopLeft,
          posStrings.selectSettingsFromTheNavigationDrawer,
          posStrings.tapTheStoreProfileCardToOpen,
        ],
      ),
      ArticleSection(
        heading: posStrings.configureYourStore,
        steps: [
          posStrings.enterYourBusinessNameThisAppearsOn,
          posStrings.optionallyAddATaglineTaxRegistrationNumber,
          posStrings.backInSettingsTapCurrencyInThe,
        ],
        tip: posStrings.youCanChangeTheseDetailsAnyTime,
      ),
      ArticleSection(
        heading: posStrings.setYourTaxRates,
        steps: [
          posStrings.taxesMustBeOnTurnOnTaxes,
          posStrings.theCountryYouChoseDuringSetupGives,
          posStrings.openTaxFromTheSidebarToSee,
          posStrings.chooseTheInclusionTypeFromTheDropdown,
          posStrings.taxesAreAddedSideBySideEach,
          posStrings.eachRateHasASwitchOnThe,
          posStrings.aProductCanHaveItsOwnRates,
        ],
        tip: posStrings.onlyProductsWithApplyTaxSwitchedOn,
      ),
    ],
  ),
  _Article(
    category: posStrings.gettingStarted,
    title: posStrings.turningFeaturesOnOrOff,
    description: posStrings.switchOffThePartsOfTheApp,
    readTime: posStrings.min611,
    icon: Icons.toggle_on_outlined,
    sections: [
      ArticleSection(
        heading: posStrings.theFeaturesScreen,
        steps: [
          posStrings.openTheSidebarAndTapFeaturesUnder,
          posStrings.eachFeatureHasItsOwnSwitchA,
          posStrings.switchingAFeatureOffNeverDeletesData,
          posStrings.someFeaturesNeedAnotherOneWhileThe,
          posStrings.turningTaxesOffAsksYouToConfirm,
          posStrings.aFactoryResetReturnsEverySwitchTo,
        ],
      ),
    ],
  ),
  _Article(
    category: posStrings.gettingStarted,
    title: posStrings.addingYourFirstProduct,
    description: posStrings.createProductsWithAPriceCategoryTax,
    readTime: posStrings.min621,
    icon: Icons.inventory_2_outlined,
    sections: [
      ArticleSection(
        heading: posStrings.createAProduct,
        steps: [
          posStrings.goToProductsFromTheSidebarMenu,
          posStrings.tapTheAddProductButton,
          posStrings.enterTheProductNameAndSellingPrice,
          posStrings.optionallyAddASkuBarcodeOneIs,
          posStrings.chooseACategoryToOrganiseYourCatalog,
          posStrings.tapAddProductAtTheBottomTo,
        ],
      ),
      ArticleSection(
        heading: posStrings.taxCostStock,
        steps: [
          posStrings.switchOnApplyTaxToIncludeThe,
          posStrings.enterAPurchasePriceToSeeCost,
          'In the "Inventory" section, switch on "Track stock" and enter the stock quantity (turn on Stock tracking in Features).',
          'The stock count automatically decreases with each sale.',
        ],
      ),
      ArticleSection(
        heading: 'Units',
        steps: [
          'Every product has a main unit (e.g. pcs). Stock and price are per main unit.',
          'To also sell in bulk, add a secondary unit (e.g. box, dozen) and its conversion (turn on Units in Features).',
        ],
        tip: posStrings.switchOnHideInPosToKeep,
      ),
    ],
  ),
  _Article(
    category: posStrings.sales,
    title: posStrings.makingASale,
    description: posStrings.walkThroughACompleteSaleAddTo,
    readTime: posStrings.min621,
    icon: Icons.point_of_sale_outlined,
    sections: [
      ArticleSection(
        heading: posStrings.addItemsToCart,
        steps: [
          posStrings.fromThePosScreenBrowseTheProduct,
          posStrings.tapAProductToAddItTo642,
          'For a product with a second unit, long-press it and pick the unit (turn on Units in Features).',
        ],
      ),
      ArticleSection(
        heading: posStrings.applyADiscount,
        steps: [
          posStrings.openTheCartScreenAndTapAdd,
          posStrings.chooseFlatAmountOrPercentageEnterThe,
          posStrings.theDiscountAppliesToTheWholeOrder,
        ],
      ),
      ArticleSection(
        heading: posStrings.checkoutPayment,
        steps: [
          posStrings.tapTheCartButtonCartIconAnd,
          posStrings.reviewTheOrderSummaryItemsSubtotalDiscount,
          posStrings.tapCheckoutTotalAtTheBottom,
          posStrings.selectAPaymentMethodCashOrCard,
          posStrings.forCashPaymentsEnterTheAmountReceived,
          posStrings.toAddATipPickAPercentage,
          posStrings.tapConfirmChargeTotalToCompleteThe,
        ],
      ),
      ArticleSection(
        heading: posStrings.afterTheSale,
        steps: [
          posStrings.aDigitalReceiptIsShownOnScreen,
          posStrings.ifAPrinterIsSavedInSettings,
          posStrings.theSaleIsRecordedInYourOrder,
        ],
        tip: posStrings.allSalesAreStoredLocallyOnYour,
      ),
    ],
  ),
  _Article(
    category: posStrings.sales,
    title: posStrings.heldTickets,
    description: posStrings.parkASaleAndComeBackTo,
    readTime: posStrings.min,
    icon: Icons.bookmark_border_rounded,
    sections: [
      ArticleSection(
        heading: posStrings.saveATicket,
        steps: [
          posStrings.heldTicketsMustBeOnTurnOn,
          posStrings.addItemsToTheCartAsUsual,
          posStrings.tapSavePauseIconInTheBottom,
          posStrings.theCartIsSavedAsATicket,
        ],
        tip: posStrings.youCanHoldMultipleTicketsAtThe,
      ),
      ArticleSection(
        heading: posStrings.resumeATicket,
        steps: [
          posStrings.tapTheBannerAboveTheBottomBar,
          posStrings.aListOfActiveTicketsAppearsWith,
          posStrings.toGiveATicketYourOwnName,
          posStrings.tapATicketToLoadItBack,
        ],
      ),
      ArticleSection(
        heading: posStrings.archiveDeleteTickets,
        steps: [
          posStrings.tapTheArchiveIconOnAnActive,
          posStrings.inTheArchivedTabRestoreATicket,
        ],
        tip: posStrings.heldTicketsStayEvenIfYouClose,
      ),
    ],
  ),
  _Article(
    category: posStrings.sales,
    title: posStrings.closingTheDay,
    description: posStrings.countTheCashDrawerAndSaveA,
    readTime: posStrings.min,
    icon: Icons.lock_clock_outlined,
    sections: [
      ArticleSection(
        heading: posStrings.openTheTill,
        steps: [
          posStrings.endOfDayCloseMustBeOn,
          posStrings.openCloseDayFromTheSidebar,
          posStrings.enterTheOpeningCashAndTapOpen,
          posStrings.sellingNeverWaitsForThisOnceA,
        ],
      ),
      ArticleSection(
        heading: posStrings.closeTheDay684,
        steps: [
          posStrings.theScreenShowsNetSalesOrdersAnd,
          posStrings.enterAnyCashPaidOutOfThe,
          posStrings.addANoteIfYouLikeTap,
          posStrings.theSummaryIsSavedAsItWas,
        ],
        tip: posStrings.importedOrdersAreHistoryNotTillActivity,
      ),
      ArticleSection(
        heading: posStrings.pastCloses,
        steps: [
          posStrings.tapHistoryOnTheCloseDayScreen,
          posStrings.ifTheTillWasClosedForA,
          posStrings.closesAreStoredOnYourDeviceLike,
        ],
      ),
    ],
  ),
  _Article(
    category: 'Inventory',
    title: 'Stock tracking',
    description: 'Set stock levels, adjust them, and spot low stock.',
    readTime: posStrings.min621,
    icon: Icons.warehouse_outlined,
    sections: [
      const ArticleSection(
        heading: 'Enable Stock Tracking',
        steps: [
          'Stock tracking must be on (turn on Stock tracking in Features).',
          'Open any product and scroll to the "Inventory" section.',
          'Switch on "Track stock" and enter the stock quantity (e.g. 50 units).',
          'Save the product — stock tracking is now active for this item.',
        ],
      ),
      const ArticleSection(
        heading: 'How Stock Decreases',
        steps: [
          'Every time this product is sold, the stock count is reduced automatically.',
          'If a sale is voided, or refunded with "Restock items" switched on, the stock it took is added back.',
          'A product with "Track stock" switched off isn\'t restocked by a void or refund; its stock can be corrected in Inventory.',
        ],
      ),
      const ArticleSection(
        heading: 'Adjust Stock Manually',
        steps: [
          'Go to Inventory from the sidebar.',
          'Use the − / + buttons on a product card to change its stock by one.',
          'Or tap the quantity, type a new stock quantity, and tap "Set".',
          'The ⋮ menu on a card can mark a product out of stock, back in stock, or stop tracking it.',
        ],
      ),
      const ArticleSection(
        heading: 'Low-Stock Alerts',
        steps: [
          'Set one shop-wide "Low Stock Threshold" in Settings → Inventory (e.g. 5 units).',
          'When a product\'s stock is at or below the threshold, a low-stock badge appears on it.',
          'Use the "Low" and "Out" filters on the Inventory screen to see those products.',
        ],
      ),
    ],
  ),
  _Article(
    category: 'Inventory',
    title: posStrings.compositeBundleProducts,
    description: posStrings.buildProductBundlesThatDeductStockFrom,
    readTime: posStrings.min,
    icon: Icons.workspaces_outlined,
    sections: [
      ArticleSection(
        heading: posStrings.whatAreBundles,
        steps: [
          posStrings.aBundleIsASingleProductMade,
          posStrings.exampleABreakfastComboMightIncludeCoffee,
          posStrings.whenTheBundleIsSoldStockIs,
        ],
      ),
      ArticleSection(
        heading: posStrings.createABundleProduct,
        steps: [
          posStrings.goToProductsTapAddProduct,
          posStrings.switchOnCompositeBundle,
          posStrings.tapAddComponentPickAProductAnd,
          posStrings.setTheBundleSellingPriceThisCan,
          posStrings.saveTheProductItNowAppearsIn,
        ],
        tip: posStrings.bundlePricingLetsYouOfferDiscountsOn,
      ),
      const ArticleSection(
        heading: 'How Bundle Stock Works',
        steps: [
          'The bundle itself doesn\'t track its own stock.',
          'When the bundle is sold, each component\'s stock is deducted at checkout.',
        ],
      ),
    ],
  ),
  _Article(
    category: posStrings.reports,
    title: posStrings.understandingYourReports,
    description: posStrings.revenueTaxProfitAndTopSellingProducts,
    readTime: posStrings.min,
    icon: Icons.bar_chart_rounded,
    sections: [
      ArticleSection(
        heading: posStrings.chooseAPeriod,
        steps: [
          posStrings.openReportsFromTheSidebarMenu,
          posStrings.chooseTodayWeekMonthOrYearOr,
        ],
      ),
      ArticleSection(
        heading: posStrings.summaryCards,
        steps: [
          posStrings.revenueTaxCollectedShownWithYourShop,
          posStrings.costOfGoodsAndNetProfitTurn,
          posStrings.expensesTurnOnExpensesInFeaturesRecord,
          posStrings.theSummaryAlsoShowsTheAverageOrder,
        ],
        tip: posStrings.setAPurchasePriceOnYourProducts,
      ),
      ArticleSection(
        heading: posStrings.chartPaymentMixTopProducts,
        steps: [
          posStrings.turnOnDashboardExtrasInFeaturesTo,
          posStrings.theSalesChartShowsSalesOverThe,
          posStrings.thePaymentMixShowsTheOrdersAnd,
          posStrings.topProductsAreRankedByUnitsSold,
        ],
      ),
      ArticleSection(
        heading: posStrings.exportYourData,
        steps: [
          posStrings.goToSettingsBackupRestore,
          posStrings.exportProductsCustomersExpensesOrOrderHistory,
          posStrings.orBackUpEverythingIntoOneZip,
        ],
        tip: posStrings.allReportsAreWorkedOutOnYour,
      ),
    ],
  ),
];

// ── Widgets ───────────────────────────────────────────────────────────────────

class _ArticleCard extends StatelessWidget {
  const _ArticleCard({
    required this.category,
    required this.title,
    required this.description,
    required this.readTime,
    required this.icon,
    required this.cs,
    required this.tt,
    required this.onTap,
  });
  final String category;
  final String title;
  final String description;
  final String readTime;
  final IconData icon;
  final ColorScheme cs;
  final TextTheme tt;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: cs.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 20, color: cs.onPrimaryContainer),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        category.toUpperCase(),
                        style: tt.labelSmall?.copyWith(
                          color: cs.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        title,
                        style: tt.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        description,
                        style:
                            tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.schedule_rounded,
                              size: 13, color: cs.onSurfaceVariant),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              posStrings.read((readTime).toString()),
                              style: tt.labelSmall
                                  ?.copyWith(color: cs.onSurfaceVariant),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

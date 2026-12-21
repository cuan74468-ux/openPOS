/// Every empty-screen title, sentence and button label in one place, so the
/// wording is cheap to change. Global wording, sentence case for buttons.
///
/// The Cloud backup strings live in `lib/features/cloud_backup` instead:
/// that module must stay compiled out of the offline build and nothing
/// outside it may import it.
library;

import 'package:pos_app/l10n/pos_locale.dart';

/// Route extra for Customers, Tables and Tax when a cart row opens them: the
/// screen then shows a back button (the cart is kept) instead of the menu.
const kBackToCartExtra = 'back-to-cart';

// ── Buttons ──────────────────────────────────────────────────────────────────
final kAddProduct = posStrings.addProduct;
final kAddCategory = posStrings.addCategory;
final kAddCustomer = posStrings.addCustomer1418;
final kAddExpense = posStrings.addExpense1419;
final kAddTaxRate = posStrings.addTaxRate;
final kAddTable = posStrings.addTable1340;
final kStartSale = posStrings.startASale;
final kBrowseProducts = posStrings.browseProducts;
final kCloseDayButton = posStrings.closeDay1276;
final kBackUpEverything = posStrings.backUpEverything;
final kTurnOn = posStrings.turnOn;
final kClearSearch = posStrings.clearSearch;
final kClearFilter = posStrings.clearFilter;
final kClearFilters = posStrings.clearFilters;

// ── Sales ────────────────────────────────────────────────────────────────────
final kEmptySalesTitle = posStrings.noProductsYet;
final kEmptySalesBody = posStrings.addAProductToMakeYourFirst;

// ── Products ─────────────────────────────────────────────────────────────────
final kEmptyProductsTitle = posStrings.noProductsYet;
final kEmptyProductsBody = posStrings.everythingYouSellIsListedHere;

// ── Inventory ────────────────────────────────────────────────────────────────
final kEmptyInventoryTitle = posStrings.noProductsYet;
final kEmptyInventoryBody = posStrings.localSeeHowMuchOfEachProductYou;
final kEmptyInventoryNoneTrackedTitle = posStrings.localNoStockTrackedYet;

// ── Categories ───────────────────────────────────────────────────────────────
final kEmptyCategoriesTitle = posStrings.noCategoriesYet;
final kEmptyCategoriesBody = posStrings.groupYourProductsSoTheyAreFaster;

// ── Customers ────────────────────────────────────────────────────────────────
final kEmptyCustomersTitle = posStrings.noCustomersYet;
final kEmptyCustomersBody = posStrings.keepYourRegularCustomersDetailsHere;

// ── Orders ───────────────────────────────────────────────────────────────────
final kEmptyOrdersTitle = posStrings.noOrdersYet;
final kEmptyOrdersBody = posStrings.everySaleYouCompleteIsSavedHere;

// ── Expenses ─────────────────────────────────────────────────────────────────
final kEmptyExpensesTitle = posStrings.noExpensesYet;
final kEmptyExpensesBody = posStrings.recordWhatYouSpendToRunYour;

// ── Tax ──────────────────────────────────────────────────────────────────────
final kEmptyTaxTitle = posStrings.noTaxRatesYet;
final kEmptyTaxBody = posStrings.addTheTaxesYouChargeOnSales;

// ── Tables ───────────────────────────────────────────────────────────────────
final kEmptyTablesTitle = posStrings.noTablesYet;
final kEmptyTablesBody = posStrings.keepTrackOfWhichTableEachOrder;

// ── Cart ─────────────────────────────────────────────────────────────────────
final kEmptyCartTitle = posStrings.yourCartIsEmpty;
final kEmptyCartBody = posStrings.itemsYouAddToThisSaleAppear;

// ── Reports ──────────────────────────────────────────────────────────────────
String emptyReportsTitle(String period) =>
    posStrings.noSalesFor((period).toString());
final kEmptyReportsNeverSoldBody =
    posStrings.yourSalesTotalsForThisPeriodAppear;

// ── Past closes ──────────────────────────────────────────────────────────────
final kEmptyClosesTitle = posStrings.noClosedDaysYet;
final kEmptyClosesBody = posStrings.eachDayYouCloseIsSavedHere;

// ── Held tickets ─────────────────────────────────────────────────────────────
final kEmptyHeldTitle = posStrings.noHeldTickets;
final kEmptyHeldBody = posStrings.saveASaleToFinishItLater;
final kEmptyArchivedTitle = posStrings.noArchivedTickets;
final kEmptyArchivedBody = posStrings.ticketsYouArchiveAreKeptHere;

// ── Audit log ────────────────────────────────────────────────────────────────
final kEmptyAuditTitle = posStrings.noActivityYet;
final kEmptyAuditBody = posStrings.importantActionsInYourShopAreRecorded;

// ── Device backups ───────────────────────────────────────────────────────────
final kEmptyDeviceBackupsTitle = posStrings.noAutomaticBackupsYet;
final kEmptyDeviceBackupsBody = posStrings.onceYourShopHasDataABackup;
final kEmptyDeviceBackupsOffTitle = posStrings.automaticBackupsAreOff;
final kEmptyDeviceBackupsOffBody = posStrings.turnThemOnToKeepACopy;
final kEmptyDeviceBackupsSampleTitle = posStrings.automaticBackupsArePaused;
final kEmptyDeviceBackupsSampleBody =
    posStrings.theyResumeWhenYouLeaveTheSample;

// ── Bundle components ────────────────────────────────────────────────────────
final kEmptyComponentsTitle = posStrings.noComponentsAddedYet;
final kEmptyComponentsBody = posStrings.addTheProductsThatMakeUpThis;
final kPickerNoProducts = posStrings.noProductsYet;
final kPickerNoMatch = posStrings.noProductsMatchYourSearch;

// ── No search or filter results (no teaching sentence) ───────────────────────
// Says "search" only when a search is all that is set.
final kNoFavoritesHint = posStrings.noFavoritesYetTapTheStarOn;
final kNoResults = posStrings.noResults;
final kNoProductsMatchSearch = posStrings.noProductsMatchYourSearch;
final kNoProductsMatchFilter = posStrings.noProductsMatchThisFilter;
final kNoCustomersMatch = posStrings.noCustomersMatchYourSearch;
final kNoExpensesInCategory = posStrings.noExpensesInThisCategory;
String noOrdersMatch(String query) =>
    posStrings.noOrdersMatch((query).toString());

// ── Dead-end rows and pickers on the cart ────────────────────────────────────
final kNoTablesDefined = posStrings.noTablesDefined;
final kNoTaxRatesConfigured = posStrings.noTaxRatesConfigured;

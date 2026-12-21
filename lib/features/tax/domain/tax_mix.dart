import 'package:pos_app/l10n/pos_locale.dart';
import 'package:pos_app/core/database/app_database.dart' show TaxRate;

/// One line of text when [rates] cannot be charged together, else null.
///
/// The only such mix is an inclusive rate charged on top of other taxes
/// with an exclusive side-by-side rate: the price would already hold tax on
/// a charge that is only added later. (The engine ignores the inclusive
/// on-top rate if it ever meets that mix.)
String? taxMixProblem(Iterable<TaxRate> rates) {
  final inclusiveOnTop = rates
      .where((r) => r.isCompound && r.inclusionType == 'inclusive')
      .firstOrNull;
  final exclusiveSide = rates
      .where((r) => !r.isCompound && r.inclusionType != 'inclusive')
      .firstOrNull;
  if (inclusiveOnTop == null || exclusiveSide == null) return null;
  return posStrings.isInThePriceAndOnTop(
      (inclusiveOnTop.name).toString(), (exclusiveSide.name).toString());
}

/// "Exclusive", "Inclusive · on top", … for lists of rates.
String taxRateKindLabel(TaxRate r) =>
    '${r.inclusionType == 'inclusive' ? posStrings.inclusive : posStrings.exclusive}'
    '${r.isCompound ? posStrings.onTop1344 : ''}';

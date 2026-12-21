import 'package:pos_app/l10n/pos_locale.dart';
import 'package:intl/intl.dart';

import 'package:pos_app/core/database/daos/shifts_dao.dart';
import 'package:pos_app/core/utils/currency_formatter.dart';
import 'package:pos_app/core/utils/money.dart';
import 'package:pos_app/core/utils/percent.dart';

/// Receipt columns for a paper width: 58mm prints 32, 80mm prints 48.
int summaryColumnsFor(int paperMm) => paperMm == 58 ? 32 : 48;

/// Why net sales or tax can be below zero. Shown on the close screen and
/// written into the frozen summary's NOTES.
final kBelowZeroNote = posStrings.netIsBelowZeroBecauseASale;

/// Shown in place of an amount when the drawer was not counted.
final kNotCounted = posStrings.notCounted;

/// "Over", "Short" or "Balanced" for an over/short in whole cents.
String overShortLabel(int cents) => cents > 0
    ? posStrings.over
    : (cents < 0 ? posStrings.short : posStrings.balanced);

/// "10 Jun 2026 09:30" — unambiguous in any locale.
String summaryTime(DateTime t) =>
    DateFormat(isIndonesian ? 'dd/MM/yyyy HH:mm' : 'd MMM yyyy HH:mm')
        .format(t);

/// "10 Jun 2026, 09:00 to 21:30" on one day, else both full dates.
String summaryRange(DateTime from, DateTime to) {
  final sameDay =
      from.year == to.year && from.month == to.month && from.day == to.day;
  if (sameDay) {
    return posStrings.posTo(
        (DateFormat(isIndonesian ? 'dd/MM/yyyy, HH:mm' : 'd MMM yyyy, HH:mm')
                .format(from))
            .toString(),
        (DateFormat('HH:mm').format(to)).toString());
  }
  return posStrings.posTo(
      (summaryTime(from)).toString(), (summaryTime(to)).toString());
}

/// A per-rate tax row's name: "CGST 9%", "VAT 13% incl.", or
/// "Tax (unnamed)" for tax on orders that carry no rate rows.
String shiftTaxRateLabel(ShiftTaxRate r) => r.isUnnamed
    ? posStrings.taxUnnamed
    : '${r.name} ${formatRatePercent(r.percent)}'
        '${r.isInclusive ? posStrings.incl1114 : ''}';

/// The plain-text end-of-day summary, at most [columns] wide (32 or 48).
/// Pure: called once inside `ShiftsDao.closeShift` and stored; it is never
/// rebuilt for a closed day.
///
/// Tax note: the "(net)" tax here is the DAO's net tax (per payment method
/// and per refund, rounded by the window query). The dashboard's VAT rounds
/// per order (ROUND(tax_total * kept, 2)) and books a refund to the day of
/// the original sale, so for the same day the two can differ by a cent or
/// two. Not aligned: the day close books money by event time.
///
/// Money is shown with the shop's own symbol ([fmt]). The tax line is
/// named after the one rate the day charged, "Tax" with one "(net)" row
/// per rate under it when it charged several, and [taxName] when it
/// charged none. Amounts that come back out of the totals or the drawer are
/// shown negative.
String buildShiftSummary(
  ShiftClose close, {
  required String shopName,
  required String taxName,
  required CurrencyFormatter fmt,
  int columns = 32,
  String? notes,
}) {
  final f = close.figures;
  final out = <String>[];
  String money(double v) => fmt.format(v == 0 ? 0.0 : v);
  String neg(double v) => money(v == 0 ? 0.0 : -v);

  void rule([String ch = '-']) => out.add(ch * columns);
  void row(String label, String value) => out.add(_row(label, value, columns));
  void centre(String text) {
    for (final l in _wrap(text, columns)) {
      out.add(' ' * ((columns - l.length) ~/ 2) + l);
    }
  }

  centre(shopName.trim().isEmpty ? posStrings.myStore : shopName.trim());
  centre(posStrings.endOfDay);
  rule('=');
  out
    ..add(posStrings.from((summaryTime(f.from)).toString()))
    ..add(posStrings.posTo1248((summaryTime(f.to)).toString()));
  rule();

  row(posStrings.sales, money(f.grossSales));
  row(posStrings.refunds, neg(f.refunds.amount));
  row(posStrings.voids, neg(f.voids.amount));
  row(posStrings.netSales, money(f.netSales));
  {
    // Keep "(net)" when a long tax name has to be cut.
    void taxRow(String label, double value) {
      final taxValue = money(value);
      final room = columns - taxValue.length - 1 - posStrings.net.length;
      final name = label.length <= room
          ? label
          : (room > 0 ? label.substring(0, room) : '');
      row(posStrings.net1253((name).toString()), taxValue);
    }

    // The day's own tax: one rate charged → its name; several → "Tax",
    // with a row per rate under it; none → the shop's name for its tax.
    final rates = f.taxByRate;
    final label = rates.length >= 2
        ? posStrings.tax
        : (rates.length == 1 && !rates.single.isUnnamed
            ? rates.single.name
            : taxName);
    taxRow(label, f.netTax);
    if (rates.length >= 2) {
      for (final r in rates) {
        taxRow(shiftTaxRateLabel(r), r.net);
      }
    }
  }
  // Tips already taken are money in the drawer whatever the Tips switch
  // says now, so the line shows whenever the window has any.
  if (f.tipsCollected != 0 || f.tipsReturned != 0) {
    row(posStrings.tipsNet, money(f.netTips));
  }
  row(posStrings.orders, '${f.sales.count}');
  rule();

  out.add(posStrings.byPaymentMethod);
  final methods = {
    ...f.sales.byMethod.keys,
    ...f.refunds.byMethod.keys,
    ...f.voids.byMethod.keys,
  }.toList()
    ..sort((a, b) => a == 'cash' ? -1 : (b == 'cash' ? 1 : a.compareTo(b)));
  if (methods.isEmpty) out.add(posStrings.none);
  for (final m in methods) {
    final net =
        roundMoney(f.sales[m].total - f.refunds[m].total - f.voids[m].total);
    row(paymentText(m, capitalize: true), money(net));
  }
  rule();

  out.add(posStrings.cashDrawer);
  row(posStrings.openingCash, money(close.openingCash));
  row(posStrings.cashSales, money(f.cashSales));
  if (f.cashTips != 0) row(posStrings.cashTips, money(f.cashTips));
  // Refunds and voids tip-free, as in the sales block above; the tips they
  // handed back are their own line, so every line adds up.
  row(posStrings.cashRefunds, neg(f.refunds.cash.amount));
  row(posStrings.cashVoids, neg(f.voids.cash.amount));
  if (f.cashTipsReturned != 0) {
    row(posStrings.cashTipsReturned, neg(f.cashTipsReturned));
  }
  row(posStrings.paidOut, neg(close.paidOut));
  row(posStrings.expectedCash, money(close.expectedCash));
  final counted = close.countedCash;
  final cents = close.overShortCents;
  if (counted == null || cents == null) {
    // Not counted: there is nothing to be over or short against.
    row(posStrings.countedCash, kNotCounted);
  } else {
    row(posStrings.countedCash, money(counted));
    row(overShortLabel(cents), cents == 0 ? '' : money(close.overShort!.abs()));
  }

  final note = notes?.trim() ?? '';
  final belowZero = f.netSales < 0 || f.netTax < 0;
  if (note.isNotEmpty || belowZero) {
    rule();
    out.add(posStrings.notes);
    if (belowZero) out.addAll(_wrap(kBelowZeroNote, columns));
    if (note.isNotEmpty) out.addAll(_wrap(note, columns));
  }
  rule('=');
  return out.join('\n');
}

String _row(String label, String value, int columns) {
  // A value wider than the paper is cut with a "~" rather than wrapped.
  if (value.length > columns) value = '${value.substring(0, columns - 1)}~';
  if (value.isEmpty) {
    return label.length > columns ? label.substring(0, columns) : label;
  }
  final room = columns - value.length - 1;
  var l = label;
  if (l.length > room) l = room > 0 ? l.substring(0, room) : '';
  return '$l${' ' * (columns - l.length - value.length)}$value';
}

/// Word-wraps [text] to [width]; a word longer than a line is split.
List<String> _wrap(String text, int width) {
  final lines = <String>[];
  for (final para in text.split(RegExp(r'\r?\n'))) {
    var line = '';
    for (var word in para.trim().split(RegExp(r'\s+'))) {
      if (word.isEmpty) continue;
      while (word.length > width) {
        if (line.isNotEmpty) {
          lines.add(line);
          line = '';
        }
        lines.add(word.substring(0, width));
        word = word.substring(width);
      }
      if (line.isEmpty) {
        line = word;
      } else if (line.length + 1 + word.length <= width) {
        line = '$line $word';
      } else {
        lines.add(line);
        line = word;
      }
    }
    if (line.isNotEmpty || para.trim().isEmpty) lines.add(line);
  }
  return lines;
}

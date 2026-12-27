import 'package:pos_app/core/utils/money.dart';

/// One payment line of a sale: how much of the total [method] covered.
class PaymentLine {
  const PaymentLine({required this.method, required this.amount});

  final String method;
  final double amount;
}

/// Methods a sale may be paid with. Lower-case, the same spelling the rest of
/// the app stores in `payment_method`.
const kPaymentMethods = {'cash', 'qris', 'transfer', 'card'};

/// Why a set of payment lines cannot be used for a sale, or null when it can.
///
/// Rules (BLP-14): every method is known, every amount is above zero, and
/// the lines add up to exactly [total] within half a cent. Overpaying is not
/// allowed here: the cashier gives change from cash lines only, so the
/// screen never sends more than the total.
String? checkPaymentLines(List<PaymentLine> lines, double total) {
  if (!total.isFinite || lines.any((l) => !l.amount.isFinite)) {
    return 'Periksa nominal pembayaran.';
  }
  if (lines.isEmpty) return 'Tambahkan minimal satu pembayaran.';
  for (final line in lines) {
    if (!kPaymentMethods.contains(line.method)) {
      return 'Metode pembayaran tidak dikenal: ${line.method}';
    }
  }
  // A sale paid in full by points has a zero total and one zero line: it is
  // allowed. A split sale must give every part a real amount.
  if (lines.length > 1) {
    for (final line in lines) {
      if (!(line.amount > 0)) {
        return 'Nominal tiap pembayaran harus lebih dari nol.';
      }
    }
  }
  if (lines.length == 1 && lines.single.amount < 0) {
    return 'Nominal pembayaran tidak boleh negatif.';
  }
  final paid =
      roundMoney(lines.fold<double>(0, (s, l) => s + roundMoney(l.amount)));
  if ((paid - roundMoney(total)).abs() > 0.005) {
    return 'Total pembayaran harus sama dengan total transaksi.';
  }
  return null;
}

/// The single method a sale is summarised under in `orders.payment_method`:
/// the method itself when one method paid everything, otherwise 'split'.
String summaryMethod(List<PaymentLine> lines) {
  final methods = {for (final l in lines) l.method};
  return methods.length == 1 ? methods.first : 'split';
}

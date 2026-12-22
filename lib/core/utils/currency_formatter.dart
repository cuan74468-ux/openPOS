import 'package:intl/intl.dart';

/// App-wide currency formatting helper.
/// Reads locale and symbol from the store settings (injected at construction).
class CurrencyFormatter {
  CurrencyFormatter({
    required this.symbol,
    required this.locale,
    this.decimalDigits = 2,
    this.currencyCode,
  })  : _fmt = NumberFormat.currency(
          locale: locale,
          symbol: symbol,
          decimalDigits: decimalDigits,
        ),
        _plainFmt = NumberFormat('#,##0.${'0' * decimalDigits}', locale);

  final String symbol;
  final String locale;
  final int decimalDigits;

  /// ISO 4217 code (e.g. "INR"). Receipts print it in place of a symbol the
  /// bundled fonts can't draw; see `receiptCurrencyFormatter`.
  final String? currencyCode;
  final NumberFormat _fmt;

  /// Built once: [formatPlain] runs per list tile and per receipt line.
  final NumberFormat _plainFmt;

  // Indonesian cashiers never need the trailing ,00. Keep non-zero cents
  // visible on older sales, tax and discount lines to avoid changing totals.
  String _display(String value) =>
      currencyCode == 'IDR' && locale == 'id_ID' && value.endsWith(',00')
          ? value.substring(0, value.length - 3)
          : value;

  String format(double amount) => _display(_fmt.format(amount));

  /// Format without the currency symbol (e.g. for input fields).
  String formatPlain(double amount) => _display(_plainFmt.format(amount));

  /// Parse a formatted string back to double. Returns null on failure.
  double? tryParse(String input) {
    try {
      return _fmt.parse(input).toDouble();
    } catch (_) {
      return null;
    }
  }
}

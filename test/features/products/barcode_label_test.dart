import 'package:flutter_test/flutter_test.dart';

import 'package:pos_app/core/utils/currency_formatter.dart';
import 'package:pos_app/features/products/presentation/barcode_label_service.dart';

/// BLP-24: the shelf label. A Code128 barcode of the product's own barcode
/// (or its SKU), drawn from the shared `barcode` package so the printed code
/// and the stored value always agree.
void main() {
  final fmt = CurrencyFormatter(symbol: 'Rp ', locale: 'id_ID');

  test('a Code128 code is drawn as bars', () {
    final widths = code128Widths('8991234567890');
    expect(widths, isNotEmpty);
    expect(widths.every((w) => w > 0), isTrue);
  });

  test('a SKU style code is also valid Code128', () {
    expect(() => code128Widths('TEA-01'), returnsNormally);
  });

  test('an empty code is refused', () {
    expect(() => code128Widths('  '), throwsArgumentError);
  });

  test('a code Code128 cannot carry is refused', () {
    // Lower-case is fine for Code128, but a non-ASCII char is not.
    expect(() => code128Widths('Ñ'), throwsArgumentError);
  });

  test('the label builds a one-page PDF', () async {
    final doc = await buildBarcodeLabelPdf(
      const BarcodeLabelData(name: 'Bakso Urat', code: '8991234567890', price: 20000),
      fmt,
    );
    final bytes = await doc.save();
    expect(bytes, isNotEmpty);
  });

  test('a code that cannot be encoded still builds the label, with the text',
      () async {
    final doc = await buildBarcodeLabelPdf(
      const BarcodeLabelData(name: 'X', code: 'TEA-01', price: 5000),
      fmt,
    );
    expect(await doc.save(), isNotEmpty);
  });
}

import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:barcode/barcode.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/widgets.dart' show BuildContext;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'package:pos_app/core/utils/currency_formatter.dart';
import 'package:pos_app/core/utils/share_origin.dart';

/// A shelf label for one product (BLP-24): its name, its price and a Code128
/// barcode of the code the till matches (the product's own barcode, else its
/// SKU). Printed from the product screen; the label goes on the shelf or the
/// box, and the cashier scans or types the same code at the till.
///
/// The barcode is drawn from the shared `barcode` package so the printed
/// code and the value stored on the product always agree.
class BarcodeLabelData {
  const BarcodeLabelData({
    required this.name,
    required this.code,
    required this.price,
  });

  final String name;

  /// What is encoded: the product's barcode when set, else its SKU.
  final String code;
  final double price;
}

/// The Code128 bars of [code] as widths in modules (each bar and gap in
/// turn), for drawing and for tests. Throws [ArgumentError] when the code
/// cannot be encoded (empty or characters Code128 cannot carry).
List<double> code128Widths(String code) {
  if (code.trim().isEmpty) throw ArgumentError('Kode batang kosong.');
  final bc = Barcode.code128();
  if (!bc.isValid(code)) throw ArgumentError('Kode tidak bisa jadi Code128.');
  return [for (final e in bc.make(code, width: 1, height: 1)) e.width];
}

/// The label as a one-page PDF, sized for a 50×30 mm sticker.
Future<pw.Document> buildBarcodeLabelPdf(
  BarcodeLabelData data,
  CurrencyFormatter fmt,
) async {
  final doc = pw.Document();
  final bc = Barcode.code128();
  final code = data.code.trim();
  final bars = bc.isValid(code)
      ? bc
          .make(code, width: 40 * PdfPageFormat.mm, height: 10 * PdfPageFormat.mm)
          .whereType<BarcodeBar>()
          .toList()
      : const <BarcodeBar>[];
  doc.addPage(pw.Page(
    pageFormat: const PdfPageFormat(50 * PdfPageFormat.mm, 30 * PdfPageFormat.mm),
    margin: const pw.EdgeInsets.all(3 * PdfPageFormat.mm),
    build: (ctx) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      mainAxisAlignment: pw.MainAxisAlignment.center,
      children: [
        pw.Text(data.name,
            maxLines: 2,
            overflow: pw.TextOverflow.clip,
            style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 2),
        pw.Text(fmt.format(data.price),
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 3),
        if (bars.isNotEmpty)
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              for (final bar in bars)
                pw.Container(
                  width: bar.width,
                  height: 10 * PdfPageFormat.mm,
                  color: bar.black ? PdfColors.black : PdfColors.white,
                ),
            ],
          ),
        pw.SizedBox(height: 1),
        pw.Text(code, style: const pw.TextStyle(fontSize: 8)),
      ],
    ),
  ));
  return doc;
}

typedef SharePdfBytes = Future<bool> Function({
  required Uint8List bytes,
  String filename,
  Rect? bounds,
});

/// Shares (or saves, through the share sheet) the label PDF of one product.
Future<void> shareBarcodeLabel(
  BuildContext context,
  BarcodeLabelData data,
  CurrencyFormatter fmt, {
  @visibleForTesting SharePdfBytes sharePdf = Printing.sharePdf,
}) async {
  final origin = shareOriginFor(context);
  final doc = await buildBarcodeLabelPdf(data, fmt);
  final bytes = await doc.save();
  final safe = data.code.trim().replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
  await sharePdf(bytes: bytes, filename: 'label_$safe.pdf', bounds: origin);
}

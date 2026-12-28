import 'package:pos_app/l10n/pos_locale.dart';
import 'package:pos_app/core/utils/store_logo.dart';
import 'package:image/image.dart' as img;
import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';

import 'package:pos_app/features/cart/domain/service_mode.dart';
import 'package:pos_app/features/receipts/domain/receipt_labels.dart';
import 'package:pos_app/core/utils/currency_formatter.dart';
import 'package:pos_app/features/receipts/presentation/receipt_body.dart';
import 'package:pos_app/features/orders/domain/order_number.dart';

/// Builds the ESC/POS byte stream for a sales receipt.
///
/// Pure function: takes data + format + paper width, returns the bytes.
/// Caller is responsible for transport (BT/USB/network).
///
/// `paperMm` must be 58 or 80. Other values fall back to 80mm.
///
/// [isCopy] prints a "COPY OF ORIGINAL" banner under the header — set for
/// every reprint so the first bill stays the only original.
Future<List<int>> renderReceiptBytes(
  ReceiptBodyData data,
  CurrencyFormatter fmt,
  int paperMm, {
  bool isCopy = false,
}) async {
  final size = paperMm == 58 ? PaperSize.mm58 : PaperSize.mm80;
  final profile = await CapabilityProfile.load();
  final g = Generator(size, profile);
  final bytes = <int>[];

  bytes.addAll(g.reset());
  _logo(bytes, g, data.storeLogo, paperMm);

  // ── Business name (centered, big) ──────────────────────────────────────
  bytes.addAll(g.text(
    data.businessName,
    styles: const PosStyles(
      align: PosAlign.center,
      bold: true,
      height: PosTextSize.size2,
      width: PosTextSize.size2,
    ),
  ));
  bytes.addAll(g.hr());

  if (isCopy) {
    bytes.addAll(g.text(
      posStrings.copyOfOriginal,
      styles: const PosStyles(align: PosAlign.center, bold: true),
    ));
    bytes.addAll(g.hr());
  }

  // ── Customer + Bill no. ────────────────────────────────────────────────
  final customerName = receiptCustomerName(data.order, data.customer);
  if (customerName == null) {
    // No customer: no line for one, the bill number alone.
    bytes.addAll(g.text(posStrings.bill((data.order.billNo).toString()),
        styles: const PosStyles(align: PosAlign.right)));
  } else {
    bytes.addAll(g.row([
      PosColumn(text: customerName, width: 6),
      PosColumn(
        text: posStrings.bill((data.order.billNo).toString()),
        width: 6,
        styles: const PosStyles(align: PosAlign.right),
      ),
    ]));
  }
  if (isIndonesian) {
    bytes.addAll(g.text(receiptTime.format(data.order.createdAt)));
  }
  if (data.table != null) {
    bytes.addAll(g.text(posStrings.table((data.table!.name).toString())));
  }
  bytes.addAll(g.hr());

  // ── Items header ───────────────────────────────────────────────────────
  bytes
      .addAll(g.text(posStrings.items943, styles: const PosStyles(bold: true)));
  bytes.addAll(g.row([
    PosColumn(
        text: posStrings.name, width: 6, styles: const PosStyles(bold: true)),
    PosColumn(
      text: posStrings.qty,
      width: 2,
      styles: const PosStyles(bold: true, align: PosAlign.right),
    ),
    PosColumn(
      text: 'Total',
      width: 4,
      styles: const PosStyles(bold: true, align: PosAlign.right),
    ),
  ]));

  for (final item in data.items) {
    bytes.addAll(g.row([
      PosColumn(text: item.productName, width: 6),
      PosColumn(
        text: 'x${item.quantity}',
        width: 2,
        styles: const PosStyles(align: PosAlign.right),
      ),
      PosColumn(
        text: fmt.formatPlain(item.lineTotal),
        width: 4,
        styles: const PosStyles(align: PosAlign.right),
      ),
    ]));
    if (item.itemNote.isNotEmpty) {
      bytes.addAll(
          g.text(item.itemNote, styles: const PosStyles(align: PosAlign.left)));
    }
  }

  bytes.addAll(g.hr());

  // ── Totals ─────────────────────────────────────────────────────────────
  bytes.addAll(_kv(g, 'Subtotal', fmt.format(data.order.subtotal)));
  if (data.order.showsDiscount) {
    bytes.addAll(_kv(g, posStrings.discount161,
        '- ${fmt.format(data.order.discountTotal)}'));
  }
  for (final t in data.taxes) {
    bytes.addAll(_kv(g, taxLineLabel(t), fmt.format(t.taxAmount)));
  }
  if (data.order.loyaltyDiscount > 0) {
    bytes.addAll(_kv(
      g,
      posStrings.localLoyaltyPts((data.order.pointsRedeemed).toString()),
      '- ${fmt.format(data.order.loyaltyDiscount)}',
    ));
  }
  if (data.order.hasTip) {
    bytes.addAll(_kv(g, 'Tip', fmt.format(data.order.tipAmount)));
  }
  bytes.addAll(g.hr(ch: '='));
  bytes.addAll(_kv(
    g,
    data.order.totalRowLabel('TOTAL', shout: true),
    fmt.format(data.order.paidTotal),
    bold: true,
  ));
  bytes.addAll(g.hr());

  // ── Payment ────────────────────────────────────────────────────────────
  final method = data.order.paymentMethod;
  final methodLabel = paymentText(method, capitalize: true);
  bytes.addAll(_kv(g, posStrings.payment, methodLabel));
  // A split sale prints each part under its own method, so the customer can
  // check the cash and the QRIS amounts against what they handed over.
  if (data.isSplit) {
    for (final p in data.payments) {
      bytes.addAll(_kv(g, '  ${paymentText(p.method, capitalize: true)}',
          fmt.format(p.amount)));
    }
  }
  if (data.order.tenderedAmount != null) {
    bytes.addAll(
        _kv(g, posStrings.tendered, fmt.format(data.order.tenderedAmount!)));
    bytes.addAll(
        _kv(g, posStrings.change, fmt.format(data.order.changeAmount ?? 0)));
  }

  // Service mode (dine-in / bungkus / delivery) when the cashier picked one.
  if (serviceModeLabel(data.order.serviceMode) case final mode?) {
    bytes.addAll(_kv(g, posStrings.serviceMode, mode));
  }

  // ── Loyalty (optional) ─────────────────────────────────────────────────
  if (data.order.showsLoyalty) {
    bytes.addAll(g.hr());
    if (data.order.pointsRedeemed > 0) {
      bytes.addAll(_kv(
        g,
        posStrings.localPtsRedeemed,
        '${data.order.pointsRedeemed} (${fmt.format(data.order.loyaltyDiscount)})',
      ));
    }
    if (data.order.pointsEarned > 0) {
      bytes.addAll(
          _kv(g, posStrings.localPtsEarned, '+${data.order.pointsEarned}'));
    }
    if (data.customer != null) {
      bytes.addAll(_kv(g, posStrings.localBalance,
          posStrings.localPts((data.customer!.loyaltyPoints).toString())));
    }
  }

  // ── Footer ─────────────────────────────────────────────────────────────
  bytes.addAll(g.feed(1));
  bytes.addAll(g.text(
    posStrings.thankYou,
    styles: const PosStyles(align: PosAlign.center, bold: true),
  ));
  bytes.addAll(g.feed(2));
  bytes.addAll(g.cut());

  return bytes;
}

/// Builds the ESC/POS bytes for a small "test page" — used by the printer
/// setup screen to confirm a connection works without printing a real sale.
Future<List<int>> renderTestPageBytes({
  required String storeName,
  StoreLogo? storeLogo,
  required int paperMm,
}) async {
  final size = paperMm == 58 ? PaperSize.mm58 : PaperSize.mm80;
  final profile = await CapabilityProfile.load();
  final g = Generator(size, profile);
  final bytes = <int>[];

  bytes.addAll(g.reset());
  _logo(bytes, g, storeLogo, paperMm);
  bytes.addAll(g.text(
    storeName,
    styles: const PosStyles(
      align: PosAlign.center,
      bold: true,
      height: PosTextSize.size2,
      width: PosTextSize.size2,
    ),
  ));
  bytes.addAll(g.hr());
  bytes.addAll(g.text(
    posStrings.printerTest,
    styles: const PosStyles(align: PosAlign.center),
  ));
  bytes.addAll(g.text(
    printerTestTime(DateTime.now()),
    styles: const PosStyles(align: PosAlign.center),
  ));
  bytes.addAll(g.text(
    posStrings.paperMm((paperMm).toString()),
    styles: const PosStyles(align: PosAlign.center),
  ));
  bytes.addAll(g.feed(1));
  bytes.addAll(g.text(
    posStrings.ifYouCanReadThisClearlyYour,
    styles: const PosStyles(align: PosAlign.center),
  ));
  bytes.addAll(g.feed(2));
  bytes.addAll(g.cut());

  return bytes;
}

List<int> _kv(Generator g, String label, String value, {bool bold = false}) {
  return g.row([
    PosColumn(text: label, width: 6, styles: PosStyles(bold: bold)),
    PosColumn(
      text: value,
      width: 6,
      styles: PosStyles(bold: bold, align: PosAlign.right),
    ),
  ]);
}

void _logo(List<int> bytes, Generator g, StoreLogo? logo, int paperMm) {
  if (logo == null) return;
  final image = img.decodePng(logo.thermalPng);
  if (image == null) return;
  final width = paperMm == 58 ? 240 : 352;
  bytes.addAll(g.imageRaster(
      image.width <= width ? image : img.copyResize(image, width: width)));
  bytes.addAll(g.feed(1));
}

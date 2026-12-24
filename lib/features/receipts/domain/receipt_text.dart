import 'package:pos_app/l10n/pos_locale.dart';
import 'package:intl/intl.dart';

import 'package:pos_app/features/cart/domain/service_mode.dart';
import 'package:pos_app/features/receipts/domain/receipt_labels.dart';
import 'package:pos_app/core/utils/currency_formatter.dart';
import 'package:pos_app/features/receipts/presentation/receipt_body.dart';
import 'package:pos_app/features/orders/domain/order_number.dart';

String buildReceiptText(ReceiptBodyData data, CurrencyFormatter fmt) {
  final dateFmt = isIndonesian ? receiptTime : DateFormat('d MMM h:mm a');
  final o = data.order;
  final lines = <String>[
    data.businessName,
    posStrings.bill1043(
        (o.billNo).toString(), (dateFmt.format(o.createdAt)).toString()),
    if (receiptCustomerName(o, data.customer) case final name?) name,
    '',
    for (final i in data.items) ...[
      '${i.productName} x${i.quantity} @ ${fmt.formatPlain(i.unitPrice)} = ${fmt.formatPlain(i.lineTotal)}',
      if (i.itemNote.isNotEmpty) '  (${i.itemNote})',
    ],
    '',
    'Subtotal: ${fmt.format(o.subtotal)}',
    if (o.showsDiscount)
      posStrings.discount1046((fmt.format(o.discountTotal)).toString()),
    // One row per tax, labelled like the printed receipt (inclusive tax is
    // marked as such). Orders with a tax total but no breakdown — CSV
    // imports — fall back to the single figure.
    if (data.taxes.isNotEmpty)
      for (final t in data.taxes)
        '${taxLineLabel(t)}: ${fmt.format(t.taxAmount)}'
    else if (o.taxTotal > 0)
      posStrings.tax1047((fmt.format(o.taxTotal)).toString()),
    if (o.loyaltyDiscount > 0)
      posStrings.localLoyaltyPts125((o.pointsRedeemed).toString(),
          (fmt.format(o.loyaltyDiscount)).toString()),
    if (o.hasTip) 'Tip: ${fmt.format(o.tipAmount)}',
    '${o.hasTip ? posStrings.totalPaid : 'Total'}: ${fmt.format(o.paidTotal)}',
    posStrings.paid((paymentText(o.paymentMethod)).toString()),
    // Split sale: one line per method used, so the customer sees each part.
    if (data.isSplit)
      for (final p in data.payments)
        '  ${paymentText(p.method, capitalize: true)}: ${fmt.format(p.amount)}',
    if (serviceModeLabel(o.serviceMode) case final mode?) mode,
    if (indonesiaOnly) kasirName,
  ];
  return lines.join('\n');
}

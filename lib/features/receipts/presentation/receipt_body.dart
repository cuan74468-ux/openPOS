import 'package:pos_app/l10n/pos_locale.dart';
import 'package:flutter/material.dart';

import 'package:pos_app/features/cart/domain/service_mode.dart';
import 'package:pos_app/features/receipts/domain/receipt_labels.dart';
import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/utils/store_logo.dart';
import 'package:pos_app/core/theme/tokens.dart';
import 'package:pos_app/core/utils/currency_formatter.dart';
import 'package:pos_app/features/orders/domain/order_number.dart';

// ─── Data bundle (public) ─────────────────────────────────────────────────────

class ReceiptBodyData {
  const ReceiptBodyData({
    required this.order,
    required this.items,
    required this.taxes,
    required this.businessName,
    this.storeLogo,
    this.customer,
    this.table,
    this.payments = const [],
  });
  final Order order;
  final List<OrderItem> items;
  final List<OrderTaxe> taxes;
  final String businessName;
  final StoreLogo? storeLogo;
  final Customer? customer;
  final PosTable? table;

  /// Payment lines of the sale. One line for a single-method sale; several
  /// for a split sale (shown on the receipt so the customer sees each part).
  final List<OrderPayment> payments;

  /// True when the sale was paid in more than one method.
  bool get isSplit => payments.length > 1;
}

// ─── Reusable receipt body ────────────────────────────────────────────────────

class ReceiptBody extends StatelessWidget {
  const ReceiptBody({super.key, required this.data, required this.fmt});
  final ReceiptBodyData data;
  final CurrencyFormatter fmt;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final order = data.order;
    final dateFmt = receiptTimeSeconds;
    final customerName = receiptCustomerName(order, data.customer);
    final symbolLabel = fmt.symbol.trim();

    const bodyStyle = TextStyle(
        fontSize: 13.5,
        height: 1.5,
        fontFamily: AppFonts.mono,
        fontFamilyFallback: AppFonts.monoFallback);
    const labelStyle = TextStyle(
        fontSize: 13.5,
        height: 1.5,
        color: Color(0xFF666666),
        fontFamily: AppFonts.mono,
        fontFamilyFallback: AppFonts.monoFallback);
    const boldStyle = TextStyle(
        fontSize: 13.5,
        height: 1.5,
        fontWeight: FontWeight.w700,
        fontFamily: AppFonts.mono,
        fontFamilyFallback: AppFonts.monoFallback);
    const headerStyle = TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        height: 1.6,
        fontFamily: AppFonts.mono,
        fontFamilyFallback: AppFonts.monoFallback);

    final divider =
        Divider(height: 20, thickness: 0.8, color: cs.outlineVariant);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: DefaultTextStyle(
            style: bodyStyle.copyWith(color: cs.onSurface),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Business name ─────────────────────────────────────────
                if (indonesiaOnly)
                  StoreReceiptHeader(
                      name: data.businessName, logo: data.storeLogo)
                else
                  Text(
                    posStrings.businessName1052(data.businessName),
                    textAlign: TextAlign.center,
                    style:
                        boldStyle.copyWith(fontSize: 16, color: cs.onSurface),
                  ),
                const SizedBox(height: 14),
                divider,

                // ── Customer + Bill number ────────────────────────────────
                // Side by side when they fit; on a narrow screen or with
                // large text the bill number moves under the name.
                _SpreadRow(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  start: customerName == null
                      ? const SizedBox.shrink()
                      : Text(customerName,
                          style: bodyStyle.copyWith(color: cs.onSurface)),
                  end: Text(
                    posStrings.paidBillNo((order.displayNo).toString()),
                    textAlign: TextAlign.end,
                    style: bodyStyle.copyWith(color: cs.onSurface),
                  ),
                ),
                if (data.table != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      posStrings.table((data.table!.name).toString()),
                      style: bodyStyle.copyWith(color: cs.onSurface),
                    ),
                  ),
                divider,

                // ── Items section ─────────────────────────────────────────
                Text(posStrings.itemsOrdered,
                    style: headerStyle.copyWith(color: cs.onSurface)),
                const SizedBox(height: 6),

                Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: Text(posStrings.name,
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.underline,
                              color: cs.onSurface)),
                    ),
                    _HeaderCell(posStrings.qty),
                    _HeaderCell(posStrings.rate((symbolLabel).toString())),
                    _HeaderCell(posStrings.amt((symbolLabel).toString())),
                  ],
                ),
                const SizedBox(height: 4),

                ...data.items.map((item) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 5,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.productName,
                                    style: bodyStyle.copyWith(
                                        color: cs.onSurface)),
                                if (item.itemNote.isNotEmpty)
                                  Text(item.itemNote,
                                      style: labelStyle,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis),
                              ],
                            ),
                          ),
                          _DataCell('x ${item.quantity}'),
                          _DataCell(fmt.formatPlain(item.unitPrice)),
                          _DataCell(fmt.formatPlain(item.lineTotal)),
                        ],
                      ),
                    )),

                divider,

                // ── Subtotals block ───────────────────────────────────────
                _BillRow(
                  label: 'Total',
                  value: fmt.format(order.subtotal),
                  labelStyle: labelStyle.copyWith(color: cs.onSurface),
                  valueStyle: bodyStyle.copyWith(color: cs.onSurface),
                ),
                if (order.showsDiscount)
                  _BillRow(
                    label: posStrings.discount161,
                    value: fmt.format(order.discountTotal),
                    labelStyle: labelStyle.copyWith(color: cs.onSurface),
                    valueStyle: bodyStyle.copyWith(color: cs.onSurface),
                  ),
                if (data.taxes.isNotEmpty) ...[
                  ...data.taxes.map((t) => _BillRow(
                        label: taxLineLabel(t),
                        value: fmt.format(t.taxAmount),
                        labelStyle: labelStyle.copyWith(color: cs.onSurface),
                        valueStyle: bodyStyle.copyWith(color: cs.onSurface),
                      )),
                ],
                if (order.loyaltyDiscount > 0)
                  _BillRow(
                    label: posStrings.localLoyaltyRedeemedPts(
                        (order.pointsRedeemed).toString()),
                    value: '- ${fmt.format(order.loyaltyDiscount)}',
                    labelStyle: labelStyle.copyWith(color: cs.onSurface),
                    valueStyle: bodyStyle.copyWith(color: cs.onSurface),
                  ),
                if (order.hasTip)
                  _BillRow(
                    label: 'Tip',
                    value: fmt.format(order.tipAmount),
                    labelStyle: labelStyle.copyWith(color: cs.onSurface),
                    valueStyle: bodyStyle.copyWith(color: cs.onSurface),
                  ),
                divider,

                // ── Grand total ───────────────────────────────────────────
                _BillRow(
                  label: order.totalRowLabel(posStrings.grandTotal),
                  value: fmt.format(order.paidTotal),
                  labelStyle: boldStyle.copyWith(color: cs.onSurface),
                  valueStyle: boldStyle.copyWith(color: cs.onSurface),
                ),
                divider,

                // ── Payment info ──────────────────────────────────────────
                Text(posStrings.payment,
                    style: headerStyle.copyWith(color: cs.onSurface)),
                const SizedBox(height: 6),
                _SpreadRow(
                  start: Text(
                    posStrings.paymentMode((order.paymentLabel).toString()),
                    style: bodyStyle.copyWith(color: cs.onSurface),
                  ),
                  end: Text(
                    dateFmt.format(order.createdAt),
                    textAlign: TextAlign.end,
                    style: labelStyle.copyWith(fontSize: 12),
                  ),
                ),
                // Split sale: each part under its own method.
                if (data.isSplit)
                  for (final p in data.payments)
                    _BillRow(
                      label: paymentText(p.method, capitalize: true),
                      value: fmt.format(p.amount),
                      labelStyle: labelStyle.copyWith(color: cs.onSurface),
                      valueStyle: bodyStyle.copyWith(color: cs.onSurface),
                    ),
                if (serviceModeLabel(order.serviceMode) case final mode?)
                  _BillRow(
                    label: posStrings.serviceMode,
                    value: mode,
                    labelStyle: labelStyle.copyWith(color: cs.onSurface),
                    valueStyle: bodyStyle.copyWith(color: cs.onSurface),
                  ),
                if (order.tenderedAmount != null) ...[
                  const SizedBox(height: 4),
                  _BillRow(
                    label: posStrings.cashTendered1061,
                    value: fmt.format(order.tenderedAmount!),
                    labelStyle: labelStyle.copyWith(color: cs.onSurface),
                    valueStyle: bodyStyle.copyWith(color: cs.onSurface),
                  ),
                  _BillRow(
                    label: posStrings.change,
                    value: fmt.format(order.changeAmount ?? 0),
                    labelStyle: labelStyle.copyWith(color: cs.onSurface),
                    valueStyle: bodyStyle.copyWith(color: cs.onSurface),
                  ),
                ],
                divider,

                // ── Loyalty points ────────────────────────────────────────
                if (order.showsLoyalty) ...[
                  Text(posStrings.localLoyaltyPoints,
                      style: headerStyle.copyWith(color: cs.onSurface)),
                  const SizedBox(height: 6),
                  if (order.pointsRedeemed > 0)
                    _BillRow(
                      label: posStrings.localRedeemedThisSale,
                      value: posStrings.localPts128(
                          (order.pointsRedeemed).toString(),
                          (fmt.format(order.loyaltyDiscount)).toString()),
                      labelStyle: labelStyle.copyWith(color: cs.onSurface),
                      valueStyle: bodyStyle.copyWith(color: cs.onSurface),
                    ),
                  if (order.pointsEarned > 0)
                    _BillRow(
                      label: posStrings.localEarnedThisSale,
                      value: posStrings
                          .localPts130((order.pointsEarned).toString()),
                      labelStyle: labelStyle.copyWith(color: cs.onSurface),
                      valueStyle: bodyStyle.copyWith(color: cs.onSurface),
                    ),
                  if (data.customer != null)
                    _BillRow(
                      label: posStrings.localBalance,
                      value: posStrings
                          .localPts((data.customer!.loyaltyPoints).toString()),
                      labelStyle: labelStyle.copyWith(color: cs.onSurface),
                      valueStyle: bodyStyle.copyWith(color: cs.onSurface),
                    ),
                  const SizedBox(height: 32),
                ] else ...[
                  const SizedBox(height: 16),
                ],

                Center(
                  child: Text(
                    posStrings.thankYouForYourPurchase,
                    style: TextStyle(
                        fontSize: 13,
                        color: cs.onSurfaceVariant,
                        fontStyle: FontStyle.italic),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Private helpers ──────────────────────────────────────────────────────────

class _HeaderCell extends StatelessWidget {
  const _HeaderCell(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      width: 72,
      child: Text(
        text,
        textAlign: TextAlign.right,
        style: TextStyle(
          fontFamily: AppFonts.mono,
          fontFamilyFallback: AppFonts.monoFallback,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          decoration: TextDecoration.underline,
          color: cs.onSurface,
        ),
      ),
    );
  }
}

class _DataCell extends StatelessWidget {
  const _DataCell(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      width: 72,
      child: Text(
        text,
        textAlign: TextAlign.right,
        style: TextStyle(
            fontFamily: AppFonts.mono,
            fontFamilyFallback: AppFonts.monoFallback,
            fontSize: 13.5,
            color: cs.onSurface),
      ),
    );
  }
}

class _BillRow extends StatelessWidget {
  const _BillRow({
    required this.label,
    required this.value,
    required this.labelStyle,
    required this.valueStyle,
  });
  final String label;
  final String value;
  final TextStyle labelStyle;
  final TextStyle valueStyle;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: _SpreadRow(
          start: Text(label, style: labelStyle),
          end: Text(value, textAlign: TextAlign.end, style: valueStyle),
        ),
      );
}

/// [start] at the start of a line and [end] at its end, like a Row with a
/// Spacer between them, but on a narrow screen or with large text the start
/// wraps (and the end, past 60% of the width) instead of overflowing.
/// Where both fit it looks the same as the Row. On screen only: printed
/// receipts and PDFs are laid out by their own code.
class _SpreadRow extends StatelessWidget {
  const _SpreadRow({
    required this.start,
    required this.end,
    this.crossAxisAlignment = CrossAxisAlignment.center,
  });
  final Widget start;
  final Widget end;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) => Row(
          crossAxisAlignment: crossAxisAlignment,
          children: [
            Expanded(child: start),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.6),
              child: end,
            ),
          ],
        ),
      );
}

/// Shared with the live preview in the shop profile.
class StoreReceiptHeader extends StatelessWidget {
  const StoreReceiptHeader({super.key, required this.name, this.logo});
  final String name;
  final StoreLogo? logo;
  @override
  Widget build(BuildContext context) {
    return Column(children: [
      if (logo case final mark?)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: DecoratedBox(
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(6)),
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: Image.memory(mark.png,
                  width: 144,
                  height: 72,
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                  gaplessPlayback: true),
            ),
          ),
        ),
      Text(name.trim().isEmpty ? posStrings.myStore : name.trim(),
          textAlign: TextAlign.center,
          style: TextStyle(
              fontFamily: AppFonts.mono,
              fontFamilyFallback: AppFonts.monoFallback,
              fontSize: 19,
              fontWeight: FontWeight.w700,
              height: 1.25,
              color: Theme.of(context).colorScheme.onSurface)),
    ]);
  }
}

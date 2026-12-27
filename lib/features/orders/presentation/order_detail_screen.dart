import 'package:pos_app/core/database/payment_allocation.dart';
import 'package:pos_app/core/utils/payment_icon.dart';
import 'package:pos_app/core/utils/rupiah_input.dart';
import 'package:pos_app/l10n/pos_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/providers/audit_service_provider.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/core/utils/async_feedback.dart';
import 'package:pos_app/core/utils/currency_formatter.dart';
import 'package:pos_app/core/utils/money.dart';
import 'package:pos_app/features/products/domain/products_provider.dart';
import 'package:pos_app/features/receipts/presentation/receipt_body.dart';
import 'package:pos_app/features/receipts/presentation/receipt_pdf_service.dart';
import 'package:pos_app/features/returns/domain/process_return.dart';
import 'package:pos_app/features/returns/domain/reverse_sale.dart';
import 'package:pos_app/features/returns/domain/void_order.dart' as void_svc;
import 'package:pos_app/features/orders/domain/order_number.dart';
import 'package:pos_app/features/printing/domain/auto_print.dart';
import 'package:pos_app/features/staff/domain/staff_service.dart';
import 'package:pos_app/features/staff/presentation/owner_pin_dialog.dart';
import 'package:pos_app/features/usage/usage_providers.dart';
import 'package:pos_app/features/usage/domain/usage_event.dart';
import 'package:pos_app/shared/widgets/app_dialog.dart';

/// The void dialog's text: only what this void will actually do.
@visibleForTesting
String voidDialogText({
  required bool restocks,
  required bool points,
  String? handBack,
}) {
  if (isIndonesian) {
    return [
      'Pesanan akan dibatalkan.',
      if (restocks)
        'Stok barang dan isi paket yang dipotong akan dikembalikan.',
      if (points)
        'Poin yang diperoleh atau ditukar dari pesanan ini akan dikoreksi.',
      if (handBack != null) handBack,
    ].join(' ');
  }
  final does = [
    if (restocks) 'reverses every stock deduction',
    if (points) 'reverses the loyalty points redeemed and earned on it',
  ];
  final what = switch (does.length) {
    0 => '',
    1 => ' and ${does.single}',
    _ => ', ${does.first} and ${does.last}',
  };
  return 'This marks the order as voided$what.'
      '${restocks ? ' Composite components are restocked automatically.' : ''}'
      '${handBack != null ? ' $handBack' : ''}';
}

/// "Hand back 115.00 including the tip of 15.00." - a void returns the sale
/// and the tip with it.
@visibleForTesting
String voidHandBackText(String total, String tip) => posStrings
    .localHandBackIncludingTheTipOf((total).toString(), (tip).toString());

/// "3 units put back in stock." / "No stock to put back." — what a void or
/// refund actually restocked, as its transaction found it.
@visibleForTesting
String restockedText(RestockResult r, {String? none}) => !r.any
    ? (none ??
        (isIndonesian
            ? 'Tidak ada stok yang perlu dikembalikan.'
            : 'No stock to put back.'))
    : isIndonesian
        ? [
            if (r.units > 0) '${r.units} unit dikembalikan ke stok.',
            if (r.ingredients > 0) '${r.ingredients} bahan dikembalikan.'
          ].join(' ')
        : '${r.units} ${r.units == 1 ? 'unit' : 'units'} put back in stock.';

// ─── Data bundle ──────────────────────────────────────────────────────────────

class _DetailData {
  const _DetailData({
    required this.receipt,
    required this.order,
    required this.refundable,
    required this.restockFacts,
    this.tipLeft = 0,
  });
  final ReceiptBodyData receipt;
  final Order order; // kept for status / action bar
  final double refundable; // order total less refunds so far
  final RestockFacts restockFacts; // as void / refund read them
  final double tipLeft; // order tip not yet handed back by a refund

  /// What a void or refund would restock, by the same rule they apply. Only
  /// a guide: their transaction reads it afresh, and its result is shown.
  RestockPlan restockPlan({required bool trackStock}) =>
      planRestock(restockFacts, trackStock: trackStock);

  bool get isPartlyRefunded =>
      order.status == 'completed' && refundable < order.total;
}

final _orderDetailProvider =
    FutureProvider.family<_DetailData, int>((ref, orderId) async {
  final db = ref.read(databaseProvider);
  final order = await db.ordersDao.getById(orderId);
  if (order == null) {
    throw Exception(posStrings.orderNotFound((orderId).toString()));
  }
  final items = await db.ordersDao.getItems(orderId);
  final taxes = await db.ordersDao.getTaxBreakdown(orderId);
  final payments = await db.ordersDao.getPayments(orderId);
  final businessName = ref.read(settingsProvider).businessNameOrDefault;
  Customer? customer;
  if (order.customerId != null) {
    customer = await db.customersDao.getById(order.customerId!);
  }
  PosTable? table;
  if (order.tableId != null) {
    table = await db.tablesDao.getById(order.tableId!);
  }
  return _DetailData(
    receipt: ReceiptBodyData(
      order: order,
      items: items,
      taxes: taxes,
      businessName: businessName,
      customer: customer,
      table: table,
      payments: payments,
    ),
    order: order,
    refundable: await refundableAmount(db, order),
    restockFacts: await readRestockFacts(db, order),
    tipLeft: roundMoney(
        order.tipAmount - await db.ordersDao.refundedTipTotal(orderId)),
  );
});

// ─── Screen ───────────────────────────────────────────────────────────────────

class OrderDetailScreen extends ConsumerWidget {
  const OrderDetailScreen({super.key, required this.orderId});
  final int orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(_orderDetailProvider(orderId));
    final fmt = ref.watch(currencyFormatterProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(posStrings.order861(
            (detailAsync.valueOrNull?.order.billNo ?? '#$orderId').toString())),
        actions: [
          if (indonesiaOnly)
            IconButton(
                tooltip: 'Riwayat cetak',
                icon: const Icon(Icons.history),
                onPressed: () async {
                  final events = await ref
                      .read(databaseProvider)
                      .approvalsDao
                      .printsForOrder(orderId);
                  if (!context.mounted) return;
                  await showModalBottomSheet<void>(
                      context: context,
                      showDragHandle: true,
                      builder: (_) => SafeArea(
                              child: ListView(shrinkWrap: true, children: [
                            const ListTile(title: Text('Riwayat cetak struk')),
                            if (events.isEmpty)
                              const ListTile(
                                  title: Text('Belum ada percobaan cetak.')),
                            for (final e in events)
                              ListTile(
                                  leading: Icon(e.result == 'ok'
                                      ? Icons.print
                                      : Icons.error_outline),
                                  title: Text(
                                      '${e.kind == 'copy' ? 'Salinan' : 'Struk'} · ${e.result == 'ok' ? 'Berhasil dikirim' : 'Gagal'}'),
                                  subtitle: Text(
                                      DateFormat('dd/MM/yyyy HH:mm:ss')
                                          .format(e.attemptedAt.toLocal()))),
                          ])));
                }),
          // The Builder gives the PDF share the menu button's own rectangle
          // to anchor to (iPad shows the share sheet as a popover).
          Builder(
              builder: (menuContext) => PopupMenuButton<String>(
                    onSelected: (v) async {
                      final data = detailAsync.valueOrNull;
                      if (data == null) return;
                      switch (v) {
                        case 'pdf':
                          await downloadReceiptPdf(
                              menuContext, data.receipt, fmt);
                        case 'print':
                          // With no printer paired, printOrder is a silent no-op
                          // (right for auto-print, confusing for a tapped Print).
                          if (ref.read(printerDeviceAddressProvider) == null) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                              content: Text(posStrings.noPrinterSetUpYet),
                              action: SnackBarAction(
                                label: posStrings.setUp,
                                onPressed: () =>
                                    context.push('/settings/printer'),
                              ),
                            ));
                            return;
                          }
                          final err = await ref
                              .read(autoPrintServiceProvider)
                              .printOrder(orderId);
                          if (err != null && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(err)),
                            );
                          } else {
                            ref.invalidate(_orderDetailProvider(orderId));
                          }
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'pdf',
                        child: ListTile(
                          leading: const Icon(Icons.picture_as_pdf_outlined),
                          title: Text(posStrings.downloadPdf),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      PopupMenuItem(
                        value: 'print',
                        child: ListTile(
                          leading: const Icon(Icons.print_outlined),
                          title: Text(posStrings.print),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ],
                  )),
        ],
      ),
      body: detailAsync.when(
        data: (data) =>
            _DetailBody(data: data, fmt: fmt, orderId: orderId, ref: ref),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(posStrings.error((e).toString()))),
      ),
    );
  }
}

// ─── Body ─────────────────────────────────────────────────────────────────────

class _DetailBody extends StatelessWidget {
  const _DetailBody({
    required this.data,
    required this.fmt,
    required this.orderId,
    required this.ref,
  });
  final _DetailData data;
  final CurrencyFormatter fmt;
  final int orderId;
  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final order = data.order;
    final isActionable = order.status == 'completed';

    return Column(
      children: [
        // ── Status + date header ───────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          // Chip at the start, payment and date at the end; on a narrow
          // screen or with large text they wrap onto more lines.
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 6,
              children: [
                _StatusChip(
                    status: data.isPartlyRefunded
                        ? 'partly_refunded'
                        : order.status),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          paymentIcon(order.paymentMethod),
                          size: 16,
                          color: cs.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                              paymentText(order.paymentMethod).toUpperCase(),
                              style: tt.labelMedium
                                  ?.copyWith(color: cs.onSurfaceVariant)),
                        ),
                      ],
                    ),
                    Text(
                      DateFormat(isIndonesian
                              ? 'dd/MM/yyyy  HH:mm'
                              : 'dd MMM yyyy  HH:mm')
                          .format(order.createdAt),
                      style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        // ── Receipt body ──────────────────────────────────────────────────
        Expanded(
          child: ReceiptBody(data: data.receipt, fmt: fmt),
        ),

        // ── Action bar ────────────────────────────────────────────────────
        if (isActionable)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.undo_rounded),
                      label: Text(posStrings.localRefund),
                      style: OutlinedButton.styleFrom(
                          foregroundColor: cs.tertiary),
                      onPressed: () => _showRefundDialog(context),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      icon: const Icon(Icons.block_rounded),
                      label: Text(posStrings.posVoid),
                      style: FilledButton.styleFrom(
                          backgroundColor: cs.error,
                          foregroundColor: cs.onError),
                      onPressed: () => _showVoidDialog(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _breakdown(double value, double tip) {
    final byMethod = paymentSlice(
        data.receipt.payments.map((p) => (method: p.method, amount: p.amount)),
        alreadyReturned: data.order.total - data.refundable,
        amount: value,
        tip: tip);
    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
            'Kembalikan sesuai urutan pembayaran\n${byMethod.entries.map((e) => "${paymentText(e.key)}  ${fmt.format(e.value)}").join("\n")}'));
  }

  void _confirmReason(BuildContext ctx, TextEditingController ctrl) {
    if (indonesiaOnly && ctrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(ctx).showSnackBar(
          const SnackBar(content: Text('Isi alasan untuk melanjutkan.')));
      return;
    }
    Navigator.pop(ctx, true);
  }

  // ── Void ──────────────────────────────────────────────────────────────────

  Future<void> _showVoidDialog(BuildContext context) async {
    final reasonCtrl = TextEditingController();
    final trackStock = ref.read(featureOnProvider(Feature.stockTracking));
    // The tip still with the shop goes back with the sale.
    final handBack = data.tipLeft > 0
        ? voidHandBackText(fmt.format(data.refundable + data.tipLeft),
            fmt.format(data.tipLeft))
        : null;
    final text = voidDialogText(
      // Only when something is owed back to the shelf.
      restocks: data.restockPlan(trackStock: trackStock).any,
      points: data.order.pointsRedeemed > 0 || data.order.pointsEarned > 0,
      handBack: handBack,
    );
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AppDialog(
        title: Text(posStrings.voidTransaction),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(text, key: const ValueKey('void-text')),
            if (data.receipt.payments.length > 1)
              _breakdown(data.refundable, data.tipLeft),
            const SizedBox(height: 16),
            TextField(
              controller: reasonCtrl,
              decoration: InputDecoration(
                labelText: indonesiaOnly
                    ? 'Alasan (wajib)'
                    : posStrings.reasonOptional,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(posStrings.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error,
                foregroundColor: Theme.of(ctx).colorScheme.onError),
            onPressed: () => _confirmReason(ctx, reasonCtrl),
            child: Text(posStrings.posVoid),
          ),
        ],
      ),
    );
    if (confirm != true || !context.mounted) return;

    final db = ref.read(databaseProvider);
    final audit = ref.read(auditServiceProvider);
    final usage = ref.read(usageCounterProvider);
    final reason = reasonCtrl.text.trim();

    // Above the shop's approval threshold the owner's PIN is required
    // (Ketentuan 1.7); at or below it the void goes straight through.
    String? ownerPin;
    final threshold = await ApprovalThreshold.read(db);
    if (!context.mounted) return;
    if (needsOwnerApproval(data.order.total, threshold)) {
      ownerPin = await showOwnerPinDialog(
        context,
        title: posStrings.ownerApprovalTitle,
        message: posStrings.ownerApprovalBody,
      );
      if (ownerPin == null || !context.mounted) return;
    }

    final restocked = await withErrorSnackbar(
      context,
      () => void_svc.voidOrder(
        db,
        audit,
        orderId: orderId,
        reason: reason.isEmpty ? posStrings.localNoReasonGiven : reason,
        trackStock: trackStock,
        ownerPin: ownerPin,
      ),
      failurePrefix: posStrings.voidFailed,
    );
    if (restocked == null) return;
    usage.record(UsageEvent.orderVoided);

    if (context.mounted) {
      ref.invalidate(_orderDetailProvider(orderId));
      // What the transaction did, not what the dialog expected.
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(posStrings.orderVoided(
              (handBack != null ? '$handBack ' : '').toString(),
              (restockedText(restocked)).toString()))));
      Navigator.pop(context);
    }
  }

  // ── Refund ────────────────────────────────────────────────────────────────

  Future<void> _showRefundDialog(BuildContext context) async {
    final refundable = data.refundable;
    final alreadyRefunded = data.order.total - refundable;
    final amountCtrl =
        TextEditingController(text: refundable.toStringAsFixed(2));
    final reasonCtrl = TextEditingController();
    final trackStock = ref.read(featureOnProvider(Feature.stockTracking));
    // "Restock items" only when the refund would put something back.
    final canRestock = data.restockPlan(trackStock: trackStock).any;
    final tipLeft = data.tipLeft;
    // Nothing of the goods left (e.g. a zero-total order) but a tip still to
    // give back: the dialog is just that.
    final tipOnlyOrder = refundable <= 0 && tipLeft > 0;
    bool refundTip = tipOnlyOrder;
    // On by default for a full refund (the amount starts at the full
    // refundable), off once a partial amount is typed: it puts the whole
    // order's stock back. The cashier can still change it.
    bool restock = canRestock && !tipOnlyOrder;
    var restockTouched = false;
    if (tipOnlyOrder) amountCtrl.text = '0';

    // Mirrors processReturn's rules so the cashier sees the problem before
    // confirming rather than as a failure afterwards.
    String? amountError(String raw) {
      final value = double.tryParse(raw.trim());
      if (value == null) return posStrings.localEnterTheAmountToRefund;
      if (value < 0 || (value == 0 && !(refundTip && tipLeft > 0))) {
        return posStrings.localAmountMustBeGreaterThanZero;
      }
      if (value > refundable) {
        return posStrings
            .localAtMostCanBeRefunded((fmt.format(refundable)).toString());
      }
      return null;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final error = tipOnlyOrder ? null : amountError(amountCtrl.text);
          return AppDialog(
            title: Text(tipOnlyOrder
                ? posStrings.localRefundTip
                : posStrings.localRefundOrder),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (tipOnlyOrder)
                  Text(posStrings
                      .localRefundTipOnly((fmt.format(tipLeft)).toString()))
                else
                  TextField(
                    controller: amountCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      moneyEntry,
                    ],
                    onChanged: (_) => setState(() {
                      if (!restockTouched) {
                        restock =
                            (double.tryParse(amountCtrl.text.trim()) ?? 0) >=
                                refundable - 0.005;
                      }
                    }),
                    decoration: InputDecoration(
                      labelText: posStrings.localRefundAmount,
                      border: const OutlineInputBorder(),
                      errorText: error,
                      helperText: alreadyRefunded > 0
                          ? posStrings.localAlreadyRefunded(
                              (fmt.format(alreadyRefunded)).toString())
                          : posStrings.localRefundLessThanTheTotalForA,
                    ),
                  ),
                if (data.receipt.payments.length > 1 && error == null)
                  _breakdown(
                      double.tryParse(amountCtrl.text.trim()) ?? 0,
                      refundTip ||
                              (double.tryParse(amountCtrl.text.trim()) ?? 0) >=
                                  refundable
                          ? tipLeft
                          : 0),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  decoration: InputDecoration(
                    labelText: indonesiaOnly
                        ? 'Alasan (wajib)'
                        : posStrings.reasonOptional,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 4),
                if (tipLeft > 0 && !tipOnlyOrder)
                  if ((double.tryParse(amountCtrl.text.trim()) ?? 0) <
                      refundable - 0.005)
                    CheckboxListTile(
                      title: Text(posStrings.localAlsoRefundTip),
                      subtitle: Text(posStrings.localAmountRefundsTheTipOnly(
                          (fmt.format(tipLeft)).toString())),
                      value: refundTip,
                      onChanged: (v) => setState(() => refundTip = v ?? false),
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(posStrings.localTheTipOfIsRefundedToo(
                          (fmt.format(tipLeft)).toString())),
                    ),
                if (canRestock && !tipOnlyOrder)
                  SwitchListTile(
                    key: const ValueKey('refund-restock'),
                    title: Text(posStrings.localRestockItems),
                    subtitle:
                        Text(posStrings.localPutsEveryItemOfThisOrderBack),
                    value: restock,
                    onChanged: (v) => setState(() {
                      restock = v;
                      restockTouched = true;
                    }),
                    contentPadding: EdgeInsets.zero,
                  ),
              ],
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(posStrings.localCancel)),
              FilledButton(
                onPressed: error == null
                    ? () => _confirmReason(ctx, reasonCtrl)
                    : null,
                child: Text(tipOnlyOrder
                    ? posStrings.localRefundTip92
                    : posStrings.localRefund),
              ),
            ],
          );
        },
      ),
    );
    if (confirm != true || !context.mounted) return;

    final amount = double.tryParse(amountCtrl.text.trim());
    if (amount == null) return;
    // A refund always carries a reason, as a void does (Ketentuan 1.7): an
    // empty box is recorded as "(tanpa alasan)" rather than nothing, so the
    // approval row and the audit entry are never blank.
    final reason = reasonCtrl.text.trim().isEmpty
        ? posStrings.localNoReasonGiven
        : reasonCtrl.text.trim();

    final db = ref.read(databaseProvider);
    final audit = ref.read(auditServiceProvider);
    final usage = ref.read(usageCounterProvider);

    // Above the shop's approval threshold the owner's PIN is required.
    String? ownerPin;
    final threshold = await ApprovalThreshold.read(db);
    if (!context.mounted) return;
    if (needsOwnerApproval(roundMoney(alreadyRefunded + amount), threshold)) {
      ownerPin = await showOwnerPinDialog(
        context,
        title: posStrings.ownerApprovalTitle,
        message: posStrings.ownerApprovalBody,
      );
      if (ownerPin == null || !context.mounted) return;
    }

    final result = await withErrorSnackbar(
      context,
      () => processReturn(
        db,
        audit,
        orderId: orderId,
        amount: amount,
        // Reject a stale payment breakdown. Single tenders have no allocation to preview.
        expectedRefundable:
            data.receipt.payments.length > 1 ? refundable : null,
        restock: restock,
        reason: reason,
        trackStock: trackStock,
        refundTip: refundTip,
        ownerPin: ownerPin,
      ),
      failurePrefix: posStrings.localRefundFailed,
    );
    if (result == null) return;
    usage.record(UsageEvent.refundIssued);

    if (context.mounted) {
      ref.invalidate(_orderDetailProvider(orderId));
      // The tip handed back: as the transaction applied it.
      final tipBack = result.tipReturned;
      final stock = restock && !tipOnlyOrder && amount > 0
          ? ' ${restockedText(result.restocked, none: posStrings.localNoStockWasPutBack)}'
          : '';
      final text = tipOnlyOrder || amount == 0
          ? posStrings.localTipOfRefunded((fmt.format(tipBack)).toString())
          : tipBack > 0
              ? posStrings.localRefundOfTipRecorded(
                  (fmt.format(amount)).toString(),
                  (fmt.format(tipBack)).toString(),
                  (stock).toString())
              : posStrings.localRefundOfRecorded(
                  (fmt.format(amount)).toString(), (stock).toString());
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
      Navigator.pop(context);
    }
  }
}

// ─── Status chip ──────────────────────────────────────────────────────────────

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (label, color) = switch (status) {
      'voided' => (posStrings.voided, cs.error),
      'refunded' => (posStrings.localRefunded, cs.tertiary),
      'partly_refunded' => (posStrings.localPartlyRefunded, cs.tertiary),
      'held' => (posStrings.held896, cs.secondary),
      _ => (posStrings.orderComplete, cs.primary),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: Theme.of(context)
            .textTheme
            .labelMedium
            ?.copyWith(color: color, fontWeight: FontWeight.bold),
      ),
    );
  }
}

import 'package:pos_app/core/utils/rupiah_input.dart';
import 'package:pos_app/l10n/pos_locale.dart';
import 'dart:async';

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/database/sqlite_errors.dart';
import 'package:pos_app/core/providers/audit_service_provider.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/core/theme/app_theme.dart';
import 'package:pos_app/core/theme/tokens.dart';
import 'package:pos_app/core/utils/currency_formatter.dart';
import 'package:pos_app/features/cart/presentation/clear_cart.dart';
import 'package:pos_app/features/cart/presentation/providers/cart_notifier.dart';
import 'package:pos_app/features/cart/presentation/providers/held_orders_notifier.dart';
import 'package:pos_app/features/cart/data/place_order.dart';
import 'package:pos_app/features/cart/domain/quick_cash.dart';
import 'package:pos_app/features/vouchers/domain/voucher_service.dart';
import 'package:pos_app/features/vouchers/domain/vouchers_provider.dart';
import 'package:pos_app/features/cart/domain/split_payment.dart';
import 'package:pos_app/features/customers/domain/customers_provider.dart';
import 'package:pos_app/features/guides/guides_catalog.dart';
import 'package:pos_app/features/guides/presentation/guide_target.dart';
import 'package:pos_app/features/printing/domain/auto_print.dart';
import 'package:pos_app/features/products/domain/products_provider.dart';
import 'package:pos_app/core/utils/money.dart';
import 'package:pos_app/features/tips/tip_math.dart';
import 'package:pos_app/features/tips/tips_settings.dart';
import 'package:pos_app/features/usage/usage_providers.dart';
import 'package:pos_app/features/usage/domain/usage_event.dart';
import 'package:pos_app/shared/widgets/app_dialog.dart';

// ─── Payment screen (/checkout/payment) ──────────────────────────────────────

/// [amount] as the cash field shows it: two decimals, or none for a whole
/// amount ("12.50", "1000").
@visibleForTesting
String exactAmountText(double amount) {
  final text = amount.toStringAsFixed(2);
  return text.endsWith('.00') ? text.substring(0, text.length - 3) : text;
}

class PaymentScreen extends ConsumerStatefulWidget {
  const PaymentScreen({super.key});

  @override
  ConsumerState<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends ConsumerState<PaymentScreen> {
  String _paymentMethod = 'cash';
  double? _verifiedAmount;
  double _splitChange = 0;

  void _invalidateSplit() {
    _verifiedAmount = null;
    _splitChange = 0;
  }

  // Split payment: the rows the cashier is filling in (method + amount).
  // Kept apart from `_paymentMethod`, which stays the one chosen chip.
  final _splitMethods = <String>['cash', 'qris'];
  final _splitCtrls = <TextEditingController>[];

  void _selectMethod(String method) {
    if (_placing || method == _paymentMethod) return;
    setState(() {
      _paymentMethod = method;
      _invalidateSplit();
    });
  }

  /// The split rows as the cashier typed them; a blank row counts as zero.
  List<PaymentLine> _splitLines() => [
        for (var i = 0; i < _splitMethods.length; i++)
          PaymentLine(
            method: _splitMethods[i],
            amount: readMoney(_splitCtrls[i].text) ??
                0.0,
          ),
      ];

  void _addSplitRow(String method) {
    if (_placing) return;
    setState(() {
      _invalidateSplit();
      _splitMethods.add(method);
      _splitCtrls.add(TextEditingController());
    });
  }

  void _removeSplitRow(int index) {
    if (_placing || _splitMethods.length <= 2) return;
    setState(() {
      _invalidateSplit();
      _splitMethods.removeAt(index);
      _splitCtrls.removeAt(index).dispose();
    });
  }

  void _setSplitMethod(int index, String method) {
    if (_placing) return;
    setState(() {
      _splitMethods[index] = method;
      _invalidateSplit();
    });
  }

  /// First row paid in cash, or -1 when no row is cash.
  int get _cashRowIndex => _splitMethods.indexOf('cash');

  double _cashDue(double total) {
    final rows = _splitLines();
    for (var i = 0; i < rows.length; i++) {
      if (i != _cashRowIndex) total -= rows[i].amount;
    }
    return total.isFinite && total > 0 ? roundMoney(total) : 0;
  }

  void _fillSplitCash(double total, {double? received, double tip = 0}) {
    final i = _cashRowIndex;
    if (_placing || i < 0) return;
    final allocated = _cashDue(total);
    setState(() {
      _invalidateSplit();
      _splitCtrls[i].text = exactAmountText(allocated);
      if (received != null) {
        _splitChange = roundMoney(received - allocated - (i == 0 ? tip : 0));
      }
    });
  }

  bool _needsCheck(double due) => indonesiaOnly && (
      (_customTip && moneyEntryError(_customTipCtrl.text) != null) ||
      (_paymentMethod == 'cash' && moneyEntryError(_tenderedCtrl.text) != null) ||
      (_paymentMethod == 'split' && _splitCtrls.any((c) => moneyEntryError(c.text) != null)) ||
      (_paymentMethod != 'cash' && _verifiedAmount != due));

  void _receive(double amount, {bool exact = false}) {
    if (_placing) return;
    setState(() {
      _tenderedEdited = !exact;
      _tenderedCtrl.text = exactAmountText(amount);
    });
  }

  final _tenderedCtrl = TextEditingController();
  final _loyaltyCtrl = TextEditingController();
  bool _placing = false;

  // The tip lives only here until the order is placed: a chosen preset
  // percent, or a typed amount ([_customTip]). Neither = no tip.
  double? _tipPercent;
  bool _customTip = false;
  final _customTipCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    for (var i = 0; i < _splitMethods.length; i++) {
      _splitCtrls.add(TextEditingController());
    }
    final summary = ref.read(cartSummaryProvider);
    final total = summary.total;
    // Show the redemption already on this ticket (e.g. set before stepping
    // back to the cart) instead of an empty field over a live discount.
    if (summary.pointsRedeemed > 0) {
      _loyaltyCtrl.text = summary.pointsRedeemed.toString();
    }
    // Start at the exact amount due (change 0): the cashier types only when
    // handed more. It used to start at the next multiple of 1000, which put
    // "1000" and a change of 987.50 on a 12.50 sale.
    _tenderedCtrl.text = exactAmountText(total);
  }

  /// True once the cashier has typed in the cash field; until then it
  /// follows the amount due (e.g. when points are redeemed on this screen).
  bool _tenderedEdited = false;

  @override
  void dispose() {
    _tenderedCtrl.dispose();
    _loyaltyCtrl.dispose();
    _customTipCtrl.dispose();
    for (final c in _splitCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  /// The tip for [summary] under the current choice; 0 when tips are off.
  double _tipFor(CartSummary summary) {
    // Tips off: the settings are not even read.
    if (!ref.read(tipsEnabledProvider)) return 0;
    final tips = ref.read(tipsSettingsProvider);
    if (_customTip) {
      final v = readMoney(_customTipCtrl.text) ?? 0.0;
      return roundMoney(v.clamp(0.0, kMaxMoneyAmount));
    }
    final pct = _tipPercent;
    if (pct == null) return 0;
    return tipForPercent(tipBaseOf(summary, postTax: tips.postTax), pct);
  }

  /// Keeps the untouched cash field on the amount due (sale plus tip).
  void _followDue() {
    if (_tenderedEdited) return;
    final summary = ref.read(cartSummaryProvider);
    final tip = _tipFor(summary);
    _tenderedCtrl.text = exactAmountText(paidWithTip(summary.total, tip));
  }

  double get _tendered => readMoney(_tenderedCtrl.text) ?? 0.0;

  Future<void> _placeOrder() async {
    // Checked synchronously: a second tap can arrive before the frame that
    // disables the button, and must not write a second order.
    if (_placing) return;
    final summary = ref.read(cartSummaryProvider);
    final cart = ref.read(cartProvider);
    if (cart.isEmpty) return;

    final tip = _tipFor(summary);
    final due = paidWithTip(summary.total, tip);

    if (_needsCheck(due)) return;
    // Split: the parts must add up to the whole (the sale, not the tip —
    // the tip rides on the sale and is paid with the first part).
    if (_paymentMethod == 'split') {
      final err = checkPaymentLines(_splitLines(), summary.total);
      if (err != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(err)));
        return;
      }
    }
    // Half a cent of slack: the field holds two decimals.
    if (_paymentMethod == 'cash' && _tendered < due - 0.005) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(tip > 0
                ? posStrings.tenderedAmountIsLessThanTheTotal
                : posStrings.tenderedAmountIsLessThanTheTotal376)),
      );
      return;
    }

    // Far past any real tip: say so plainly, before anything is asked.
    final maxTip = maxTipFor(summary.total);
    if (tip > maxTip) {
      final fmt = ref.read(currencyFormatterProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tipTooLargeText(fmt.format(maxTip)))),
      );
      return;
    }

    // A tip bigger than the sale is most likely a typo: ask first.
    if (tip > summary.total + 0.005) {
      final fmt = ref.read(currencyFormatterProvider);
      final keep = await showDialog<bool>(
        context: context,
        builder: (ctx) => AppDialog(
          title: Text(posStrings.largeTip),
          content: Text(posStrings.tipIsLargerThanTheSaleOn(
              (fmt.format(tip)).toString(),
              (fmt.format(summary.total)).toString())),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(posStrings.changeTip)),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(posStrings.keepTip)),
          ],
        ),
      );
      if (keep != true || !mounted) return;
    }

    if (_placing || _needsCheck(due)) return;
    setState(() => _placing = true);
    // Everything the cleanup needs is taken from `ref` now: once the order
    // is written the cart must be cleared and the held ticket retired even
    // if this screen was closed while it was saving, and `ref` is unusable
    // after dispose.
    final db = ref.read(databaseProvider);
    final audit = ref.read(auditServiceProvider);
    final session = ref.read(cartSessionProvider);
    final invoicePrefix = ref.read(invoicePrefixProvider);
    final cartNotifier = ref.read(cartProvider.notifier);
    // Only a sale resumed from a held ticket needs the held tickets.
    final heldOrders = session.heldTicketId == null
        ? null
        : ref.read(heldOrdersProvider.notifier);
    // Auto-print off: the print service is not even read.
    final printer = ref.read(featureOnProvider(Feature.autoPrint))
        ? ref.read(autoPrintServiceProvider)
        : null;
    final messenger = ScaffoldMessenger.of(context);
    final usage = ref.read(usageCounterProvider);
    final trackStock = ref.read(featureOnProvider(Feature.stockTracking));
    final fmt = ref.read(currencyFormatterProvider);

    // A resumed ticket is marked as being paid, on disk, before the sale:
    // if the app is killed after the sale is saved but before the ticket is
    // deleted, the next launch finds the mark and the sale, and removes the
    // ticket instead of offering it to be charged again.
    final heldTicketId = session.heldTicketId;
    String? saleKey;
    final int orderId;
    try {
      if (heldTicketId != null) {
        saleKey = await heldOrders!.beginPayment(heldTicketId);
      }
      orderId = await placeOrder(
        db,
        audit,
        cart: cart,
        summary: summary,
        session: session,
        paymentMethod: _paymentMethod,
        tenderedAmount:
            _paymentMethod == 'split' ? due + _splitChange : _tendered,
        payments: _paymentMethod == 'split' ? _splitLines() : null,
        serviceMode: session.serviceMode,
        invoicePrefix: invoicePrefix,
        trackStock: trackStock,
        tipAmount: tip,
        saleKey: saleKey,
      );
    } catch (e, st) {
      if (saleKey != null) {
        try {
          await heldOrders!.paymentFailed(heldTicketId!);
        } catch (_) {/* still marked: settled at the next launch */}
      }
      // The user sees plain words; this is for support (logcat / console).
      debugPrint(saleFailureLog(e, st, release: kReleaseMode));
      _placing = false;
      if (mounted) setState(() {});
      if (messenger.mounted) {
        // Plain words, never the raw database error. A foreign-key failure
        // means a product, customer or table on the sale is gone (held
        // tickets are cleaned on resume; this is the second guard).
        messenger.showSnackBar(
          SnackBar(
              content: Text(e is SaleChanged ? e.message : e is VoucherChanged
                  ? e.message
                  : e is TipTooLargeException
                      ? tipTooLargeText(fmt.format(e.max))
                      : saleFailureMessage(e))),
        );
      }
      return;
    }

    // In-memory counts only; written later, off this path.
    usage.record(UsageEvent.saleCompleted);
    if (summary.pointsRedeemed > 0) {
      usage.record(UsageEvent.loyaltyPointsRedeemed);
    }

    // The cart may have been resumed from a held ticket, which now stays on
    // disk while it is edited — the sale is what retires it. Awaited; if it
    // fails the ticket stays marked and hidden, and is settled at launch.
    if (heldTicketId != null) {
      try {
        await heldOrders!.paymentDone(heldTicketId);
      } catch (_) {}
    }
    cartNotifier.clear();
    // An Undo from an earlier Clear cart must not bring back sold lines.
    cancelCartUndo();

    // Fire-and-forget print. Failures surface via snackbar but don't block
    // navigation to the receipt screen — receipts work paperless too.
    // The print runs through the service captured above and the error goes
    // to the captured `messenger`, which belongs to the app and outlives this
    // screen: by the time the print finishes we have navigated to the
    // receipt, so the screen's own `mounted` must not gate the error.
    // `messenger.mounted` only guards against the whole app being torn down.
    if (printer != null) {
      unawaited(printer.printOrder(orderId).then((err) {
        if (err != null && messenger.mounted) {
          messenger.showSnackBar(SnackBar(content: Text(err)));
        }
      }));
    }

    if (mounted) {
      setState(() => _placing = false);
      context.go('/receipt/$orderId');
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = ref.watch(cartSummaryProvider);
    // Keep the untouched cash field on the amount due when it changes.
    ref.listen(cartSummaryProvider.select((s) => s.total), (prev, next) {
      _invalidateSplit();
      _followDue();
    });
    final tipsOn = ref.watch(tipsEnabledProvider);
    // Tips off: the tips settings are not watched at all.
    final tips =
        tipsOn ? ref.watch(tipsSettingsProvider) : const TipsSettings();
    final tip = _tipFor(summary);
    // Nothing to take a percentage of (loyalty covered the goods, say).
    final noBase = tipBaseOf(summary, postTax: tips.postTax) <= 0;
    final due = paidWithTip(summary.total, tip);
    final symbol = ref.watch(currencySymbolProvider);
    final fmt = ref.watch(currencyFormatterProvider);
    final loyalty = ref.watch(featureOnProvider(Feature.loyalty));
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final change = (_tendered - due).clamp(0.0, double.infinity);

    return Scaffold(
      appBar: AppBar(
        title: Text(posStrings.payment),
      ),
      bottomNavigationBar: _PaymentActionBar(
        onConfirm: _placeOrder,
        placing: _placing,
        needsCheck: _needsCheck(due),
        tip: tip,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (tipsOn) ...[
            Text('Tip', style: tt.titleMedium),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: Text(posStrings.noTip),
                  selected: _tipPercent == null && !_customTip,
                  onSelected: (_) {
                    setState(() {
                      _tipPercent = null;
                      _customTip = false;
                    });
                    _followDue();
                  },
                ),
                for (final pct in tips.presets)
                  ChoiceChip(
                    label: Text(tipPercentLabel(pct)),
                    selected: !_customTip && _tipPercent == pct,
                    onSelected: noBase
                        ? null
                        : (_) {
                            setState(() {
                              _tipPercent = pct;
                              _customTip = false;
                            });
                            _followDue();
                          },
                  ),
                ChoiceChip(
                  label: Text(posStrings.custom),
                  selected: _customTip,
                  onSelected: (_) {
                    setState(() {
                      _tipPercent = null;
                      _customTip = true;
                    });
                    _followDue();
                  },
                ),
              ],
            ),
            if (noBase) ...[
              const SizedBox(height: 8),
              Text(posStrings.nothingToTipOnUseACustom,
                  key: const ValueKey('tip-no-base'), style: tt.bodySmall),
            ],
            if (_customTip) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _customTipCtrl,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  moneyEntry,
                ],
                decoration: InputDecoration(
                  labelText: posStrings.tipAmount,
                  errorText: moneyEntryError(_customTipCtrl.text),
                  prefixText: '$symbol ',
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) {
                  setState(() {});
                  _followDue();
                },
              ),
            ],
            if (tip > 0) ...[
              const SizedBox(height: 12),
              _TipLine(label: 'Tip', value: fmt.format(tip)),
              _TipLine(
                  label: posStrings.totalWithTip,
                  value: fmt.format(due),
                  strong: true),
            ],
            const SizedBox(height: 20),
          ],
          Text(posStrings.paymentMethod, style: tt.titleMedium),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              _PaymentChip(
                label: posStrings.cash,
                icon: Icons.payments_rounded,
                selected: _paymentMethod == 'cash',
                onTap: () => _selectMethod('cash'),
              ),
              if (indonesiaOnly) ...[
                _PaymentChip(
                    label: 'QRIS',
                    icon: Icons.qr_code_2,
                    selected: _paymentMethod == 'qris',
                    onTap: () => _selectMethod('qris')),
                _PaymentChip(
                    label: 'Transfer',
                    icon: Icons.account_balance_outlined,
                    selected: _paymentMethod == 'transfer',
                    onTap: () => _selectMethod('transfer')),
              ] else
                _PaymentChip(
                  label: posStrings.card,
                  icon: Icons.credit_card_rounded,
                  selected: _paymentMethod == 'card',
                  onTap: () => setState(() => _paymentMethod = 'card'),
                ),
              // Two or more methods for one sale (BLP-14).
              _PaymentChip(
                label: posStrings.split,
                icon: Icons.call_split_rounded,
                selected: _paymentMethod == 'split',
                onTap: () => _selectMethod('split'),
              ),
            ],
          ),
          if (indonesiaOnly &&
              _paymentMethod != 'cash' &&
              _paymentMethod != 'split') ...[
            const SizedBox(height: 16),
            const Text(
                'Cek mutasi di aplikasi penerima. Kasir hanya mencatat pembayaran, tanpa mengecek saldo otomatis.'),
            CheckboxListTile(
              key: const ValueKey('konfirmasi-dana'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                  'Dana ${paymentText(_paymentMethod)} sebesar ${fmt.format(due)} sudah masuk'),
              value: !_needsCheck(due),
              onChanged: _placing
                  ? null
                  : (value) => setState(
                      () => _verifiedAmount = value == true ? due : null),
            ),
          ],
          // ── Split payment (BLP-14) ───────────────────────────────────
          if (_paymentMethod == 'split') ...[
            const SizedBox(height: 20),
            Text(posStrings.split, style: tt.titleMedium),
            const SizedBox(height: 8),
            for (var i = 0; i < _splitMethods.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: ValueKey('split-method-$i'),
                        isExpanded: true,
                        initialValue: _splitMethods[i],
                        items: [
                          for (final m in kPaymentMethods)
                            DropdownMenuItem(
                              value: m,
                              child: Text(paymentText(m, capitalize: true)),
                            ),
                        ],
                        onChanged: _placing
                            ? null
                            : (v) {
                                if (v != null) _setSplitMethod(i, v);
                              },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        key: ValueKey('split-amount-$i'),
                        controller: _splitCtrls[i],
                        enabled: !_placing,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: InputDecoration(
                          errorText: moneyEntryError(_splitCtrls[i].text),
                          border: const OutlineInputBorder(),
                          prefixText: 'Rp ',
                        ),
                        inputFormatters: [moneyEntry],
                        onChanged: (_) => setState(_invalidateSplit),
                      ),
                    ),
                    if (_splitMethods.length > 2)
                      IconButton(
                        key: ValueKey('split-remove-$i'),
                        tooltip: posStrings.delete439,
                        onPressed: _placing ? null : () => _removeSplitRow(i),
                        icon: const Icon(Icons.close_rounded),
                      ),
                  ],
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const ValueKey('split-add-row'),
                onPressed: _placing ? null : () => _addSplitRow('cash'),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Tambah baris'),
              ),
            ),
            // R14: the cash row also gets one-tap amounts. "Uang Pas" fills
            // whatever is still unpaid into the cash row, so the parts add
            // up to the sale with one tap.
            if (indonesiaOnly && _splitMethods.contains('cash'))
              Wrap(spacing: 8, runSpacing: 6, children: [
                ActionChip(
                  key: const ValueKey('split-cash-exact'),
                  label: Text(posStrings.exactAmount),
                  onPressed:
                      _placing ? null : () => _fillSplitCash(summary.total),
                ),
                for (final amount in quickCashAmounts(
                    _cashDue(summary.total) + (_cashRowIndex == 0 ? tip : 0)))
                  ActionChip(
                    key: ValueKey('split-cash-quick-$amount'),
                    label: Text(fmt.format(amount.toDouble())),
                    onPressed: _placing
                        ? null
                        : () => _fillSplitCash(summary.total,
                            received: amount.toDouble(), tip: tip),
                  ),
              ]),
            const SizedBox(height: 6),
            Text(
              'Terisi ${fmt.format(_splitLines().fold<double>(0, (s, l) => s + l.amount))}'
              ' dari ${fmt.format(summary.total)}',
              style: tt.bodySmall,
            ),
            if (_splitChange > 0)
              Text('Kembalian tunai ${fmt.format(_splitChange)}',
                  style: tt.titleMedium),
            if (indonesiaOnly &&
                checkPaymentLines(_splitLines(), summary.total) == null)
              CheckboxListTile(
                key: const ValueKey('konfirmasi-gabungan'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text('Saya sudah cek dan menerima pembayaran ini'),
                subtitle: Text([
                  for (final (i, line) in _splitLines().indexed)
                    '${paymentText(line.method)}  ${fmt.format(line.amount + (i == 0 ? tip : 0))}'
                ].join('\n')),
                value: !_needsCheck(due),
                onChanged: _placing
                    ? null
                    : (v) => setState(
                        () => _verifiedAmount = v == true ? due : null),
              ),
          ],
          if (_paymentMethod == 'cash') ...[
            const SizedBox(height: 20),
            Text(posStrings.cashTendered, style: tt.titleSmall),
            const SizedBox(height: 8),
            TextField(
              controller: _tenderedCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                moneyEntry,
              ],
              decoration: InputDecoration(
                labelText: posStrings.amountReceivedFromCustomer,
                errorText: moneyEntryError(_tenderedCtrl.text),
                prefixText: '$symbol ',
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _tenderedEdited = true),
            ),
            // Quick cash buttons (R14): "Uang Pas" plus the round notes a
            // cashier is handed. The notes are the ones above this total,
            // so a tap always lands on an amount that covers the sale, and
            // the change shows at once.
            if (indonesiaOnly && fmt.currencyCode == 'IDR')
              Wrap(spacing: 8, runSpacing: 6, children: [
                ActionChip(
                  key: const ValueKey('cash-exact'),
                  label: Text(posStrings.exactAmount),
                  onPressed: _placing ? null : () => _receive(due, exact: true),
                ),
                for (final amount in quickCashAmounts(due))
                  ActionChip(
                    key: ValueKey('cash-quick-$amount'),
                    label: Text(fmt.format(amount.toDouble())),
                    onPressed:
                        _placing ? null : () => _receive(amount.toDouble()),
                  ),
              ]),
            if (_tendered >= due - 0.005 && due > 0) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cs.secondaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    Text(
                      posStrings.change,
                      style: tt.titleMedium
                          ?.copyWith(color: cs.onSecondaryContainer),
                    ),
                    Text(
                      fmt.format(change),
                      style: tt.headlineSmall?.copyWith(
                        color: cs.onSecondaryContainer,
                        fontWeight: FontWeight.bold,
                        fontFamily: AppFonts.mono,
                        fontFamilyFallback: AppFonts.monoFallback,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
          // Vouchers (BLP-23), one tap to choose — never typed at the till
          // (R13). Only active vouchers are offered; picking one checks its
          // rules and says plainly why it cannot be used.
          if (indonesiaOnly)
            _VoucherPicker(
              fmt: fmt,
              summary: summary,
              onChanged: () => setState(() {}),
            ),
          // Loyalty off (or Customers off): the cart's customer is never
          // looked up here.
          if (loyalty)
            _LoyaltyGate(
              summary: summary,
              fmt: fmt,
              loyaltyCtrl: _loyaltyCtrl,
              onChanged: (pts) {
                ref.read(cartSessionProvider.notifier).setLoyaltyPoints(pts);
                setState(() {});
              },
            ),
        ],
      ),
    );
  }
}

// ─── Payment action bar ───────────────────────────────────────────────────────

class _PaymentActionBar extends ConsumerWidget {
  const _PaymentActionBar({
    required this.onConfirm,
    required this.placing,
    required this.needsCheck,
    this.tip = 0,
  });

  final VoidCallback onConfirm;
  final bool placing;
  final bool needsCheck;
  final double tip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final summary = ref.watch(cartSummaryProvider);
    final fmt = ref.watch(currencyFormatterProvider);
    final cs = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Material(
      color: cs.surface,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 8, 16, bottomInset + 16),
        // At least 56 high, taller when large text wraps the label.
        child: GuideTarget(
          id: kTargetConfirmCharge,
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(minHeight: 56, minWidth: double.infinity),
            child: FilledButton(
              onPressed:
                  (placing || needsCheck || cart.isEmpty) ? null : onConfirm,
              style: AppTheme.ctaButtonStyle(cs),
              child: placing
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      posStrings.confirmCharge(
                          (fmt.format(paidWithTip(summary.total, tip)))
                              .toString()),
                      textAlign: TextAlign.center,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Tip line ─────────────────────────────────────────────────────────────────

class _TipLine extends StatelessWidget {
  const _TipLine(
      {required this.label, required this.value, this.strong = false});
  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge?.copyWith(
          fontFamily: AppFonts.mono,
          fontFamilyFallback: AppFonts.monoFallback,
          fontWeight: strong ? FontWeight.bold : null,
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text(label, style: style),
          const Spacer(),
          Text(value, style: style),
        ],
      ),
    );
  }
}

// ─── Payment chip ─────────────────────────────────────────────────────────────

class _PaymentChip extends StatelessWidget {
  const _PaymentChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ChoiceChip(
      avatar: Icon(icon,
          size: 18,
          color: selected ? AppTheme.onBrandRed : cs.onSurfaceVariant),
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      selectedColor: AppTheme.brandRed,
      labelStyle: TextStyle(color: selected ? AppTheme.onBrandRed : null),
    );
  }
}

// ─── Loyalty section ──────────────────────────────────────────────────────────

/// Only built while Loyalty is on: the one widget here that watches the
/// cart's customer.
class _LoyaltyGate extends ConsumerWidget {
  const _LoyaltyGate({
    required this.summary,
    required this.fmt,
    required this.loyaltyCtrl,
    required this.onChanged,
  });
  final CartSummary summary;
  final CurrencyFormatter fmt;
  final TextEditingController loyaltyCtrl;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customer = ref.watch(cartCustomerProvider);
    if (customer == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: _LoyaltySection(
        customer: customer,
        summary: summary,
        fmt: fmt,
        loyaltyCtrl: loyaltyCtrl,
        onChanged: onChanged,
      ),
    );
  }
}

class _LoyaltySection extends StatelessWidget {
  const _LoyaltySection({
    required this.customer,
    required this.summary,
    required this.fmt,
    required this.loyaltyCtrl,
    required this.onChanged,
  });

  final Customer customer;
  final CartSummary summary;
  final CurrencyFormatter fmt;
  final TextEditingController loyaltyCtrl;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final available = customer.loyaltyPoints;
    // Balance and what this order can use, whichever is smaller.
    final maxPoints = summary.maxRedeemablePoints;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(posStrings.localLoyaltyPoints, style: tt.titleMedium),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cs.tertiaryContainer.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(Icons.stars_rounded, size: 20, color: cs.tertiary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      posStrings.localHasPtsAvailable(
                          (customer.name).toString(), (available).toString()),
                      style:
                          tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    if (summary.pointsToEarn > 0)
                      Text(
                        posStrings.localWillEarnPtsFromThisSale(
                            (summary.pointsToEarn).toString()),
                        style:
                            tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (available > 0) ...[
          const SizedBox(height: 12),
          TextField(
            controller: loyaltyCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText:
                  posStrings.localPointsToRedeemMax((maxPoints).toString()),
              prefixIcon: const Icon(Icons.redeem_rounded),
              border: const OutlineInputBorder(),
              helperText: summary.loyaltyDiscount > 0
                  ? posStrings.localDiscount(
                      (fmt.format(summary.loyaltyDiscount)).toString())
                  : null,
            ),
            onChanged: (v) {
              final typed = int.tryParse(v) ?? 0;
              final pts = typed.clamp(0, maxPoints);
              if (pts != typed) {
                // Keep the field honest about what will be redeemed.
                final text = pts.toString();
                loyaltyCtrl.value = TextEditingValue(
                  text: text,
                  selection: TextSelection.collapsed(offset: text.length),
                );
              }
              onChanged(pts);
            },
          ),
        ],
      ],
    );
  }
}

// ─── Voucher picker (BLP-23) ──────────────────────────────────────────────────

/// Active vouchers as one-tap chips (R13: the cashier never types a code at
/// the till). Picking one checks its rules against the sale and applies the
/// discount to the cart session; picking "none" clears it.
class _VoucherPicker extends ConsumerWidget {
  const _VoucherPicker({
    required this.fmt,
    required this.summary,
    required this.onChanged,
  });

  final CurrencyFormatter fmt;
  final CartSummary summary;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vouchers = ref.watch(vouchersProvider).valueOrNull ?? const [];
    final active = [
      for (final v in vouchers)
        if (v.isActive) v
    ];
    final session = ref.watch(cartSessionProvider);
    if (active.isEmpty && session.voucherCode == null) {
      return const SizedBox.shrink();
    }
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(posStrings.voucher, style: tt.titleMedium),
          const SizedBox(height: 8),
          if (session.voucherCode != null && session.voucherDiscount > 0) ...[
            const SizedBox(height: 6),
            Text(
              '${session.voucherCode} \u00b7 -${fmt.format(session.voucherDiscount)}',
              key: const ValueKey('voucher-summary'),
              style: tt.bodySmall,
            ),
            const SizedBox(height: 6),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ChoiceChip(
                key: const ValueKey('voucher-none'),
                label: Text(posStrings.noVoucher),
                selected: session.voucherCode == null,
                onSelected: (_) {
                  ref.read(cartSessionProvider.notifier).setVoucher(null, 0);
                  onChanged();
                },
              ),
              for (final v in active)
                ChoiceChip(
                  key: ValueKey('voucher-${v.code}'),
                  label: Text(_label(v, fmt)),
                  selected: session.voucherCode == v.code,
                  onSelected: (_) async {
                    final db = ref.read(databaseProvider);
                    final result = await VoucherService(db)
                        .discountFor(v.code, summary.subtotal);
                    if (!context.mounted) return;
                    if (result.problem != null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(result.problem!)));
                      return;
                    }
                    ref
                        .read(cartSessionProvider.notifier)
                        .setVoucher(v.code, result.discount);
                    onChanged();
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  static String _label(Voucher v, CurrencyFormatter fmt) => v.kind == 'percent'
      ? '${v.code} · ${v.value.toStringAsFixed(0)}%'
      : '${v.code} · ${fmt.format(v.value)}';
}

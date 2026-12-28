import 'package:pos_app/l10n/pos_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:pos_app/core/utils/money.dart';
import 'package:pos_app/core/utils/rupiah_input.dart';
import 'package:pos_app/core/utils/currency_formatter.dart';
import 'package:pos_app/core/utils/percent.dart';
import 'package:pos_app/features/cart/domain/cart_calculator.dart';

// ─── Discount sheet ───────────────────────────────────────────────────────────

class DiscountSheet extends StatefulWidget {
  const DiscountSheet({
    super.key,
    required this.currentDiscount,
    required this.isPercent,
    required this.subtotal,
    required this.onApply,
  });
  final double currentDiscount;
  final bool isPercent;
  final double subtotal;
  final void Function(double amount, bool isPercent) onApply;

  @override
  State<DiscountSheet> createState() => _DiscountSheetState();
}

class _DiscountSheetState extends State<DiscountSheet> {
  late bool _isPercent;
  static final _local =
      CurrencyFormatter(symbol: '', locale: 'id_ID', currencyCode: 'IDR');
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _isPercent = widget.isPercent;
    _ctrl = TextEditingController(
      text: widget.currentDiscount > 0
          ? (widget.isPercent
              ? formatDiscountPercent(widget.currentDiscount)
              : roundMoney(widget.currentDiscount).toStringAsFixed(2))
          : '',
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  double get _parsed => (_isPercent ? double.tryParse(_ctrl.text) : readMoney(_ctrl.text)) ?? 0.0;

  /// Exactly what the cart will take off: same rounding, same clamp.
  double get _preview => CartCalculator.orderDiscountFor(
        subtotal: widget.subtotal,
        discount: _parsed,
        isPercent: _isPercent,
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return SingleChildScrollView(
        child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(posStrings.orderDiscount, style: tt.titleLarge),
          const SizedBox(height: 16),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: false, label: Text(posStrings.flatAmount)),
              ButtonSegment(value: true, label: Text(posStrings.percentage)),
            ],
            selected: {_isPercent},
            onSelectionChanged: (s) => setState(() {
              _isPercent = s.first;
              _ctrl.clear();
            }),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _ctrl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            // Two decimals at most, percent or amount: what is typed is what
            // is stored and pre-filled next time.
            inputFormatters: [
              if (indonesiaOnly && !_isPercent)
                moneyEntry
              else
                FilteringTextInputFormatter.allow(kDiscountInputPattern),
            ],
            decoration: InputDecoration(
              labelText:
                  _isPercent ? posStrings.discount : posStrings.discountAmount,
              suffixText: _isPercent ? '%' : null,
              errorText: _isPercent ? null : moneyEntryError(_ctrl.text),
              border: const OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (_parsed > 0) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.errorContainer.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(posStrings.discountApplied,
                      style: TextStyle(color: cs.onSurfaceVariant)),
                  Text(
                    '− ${indonesiaOnly ? _local.formatPlain(_preview) : _preview.toStringAsFixed(2)}',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, color: cs.error),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              if (widget.currentDiscount > 0)
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      widget.onApply(0, false);
                      Navigator.pop(context);
                    },
                    child: Text(posStrings.remove),
                  ),
                ),
              if (widget.currentDiscount > 0) const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: _parsed <= 0
                      ? null
                      : () {
                          widget.onApply(roundMoney(_parsed), _isPercent);
                          Navigator.pop(context);
                        },
                  child: Text(posStrings.apply),
                ),
              ),
            ],
          ),
        ],
      ),
    ));
  }
}

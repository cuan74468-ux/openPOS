import 'package:pos_app/l10n/pos_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/features/side_nav/presentation/side_nav.dart';
import 'package:pos_app/shared/widgets/app_sheet.dart';

/// Customers > Loyalty: earn rate and point value. Reachable only while
/// the Loyalty points feature is on (it is switched in Features).
class LoyaltyScreen extends ConsumerWidget {
  const LoyaltyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final earnRate = ref.watch(loyaltyEarnRateProvider);
    final pointValue = ref.watch(loyaltyPointValueProvider);
    void edit() => showAppSheet(
          context: context,
          builder: (_) =>
              _LoyaltyRateSheet(earnRate: earnRate, pointValue: pointValue),
        );

    return Scaffold(
      drawer: const PosDrawer(),
      appBar: AppBar(title: Text(posStrings.localLoyalty)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.add_circle_outline_rounded),
                  title: Text(posStrings.localEarnRate),
                  subtitle: Text(posStrings.localPtPerCurrencyUnitSpent(
                      (indonesiaOnly
                              ? earnRate.toString().replaceFirst('.', ',')
                              : earnRate
                                  .toStringAsFixed(earnRate % 1 == 0 ? 0 : 2))
                          .toString())),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: edit,
                ),
                const Divider(height: 1, indent: 16),
                ListTile(
                  leading: const Icon(Icons.redeem_rounded),
                  title: Text(posStrings.localPointValue),
                  subtitle: Text(posStrings.localPtCurrencyUnit(
                      (pointValue.toStringAsFixed(pointValue % 1 == 0 ? 0 : 2))
                          .toString())),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: edit,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LoyaltyRateSheet extends ConsumerStatefulWidget {
  const _LoyaltyRateSheet({
    required this.earnRate,
    required this.pointValue,
  });
  final double earnRate;
  final double pointValue;

  @override
  ConsumerState<_LoyaltyRateSheet> createState() => _LoyaltyRateSheetState();
}

class _LoyaltyRateSheetState extends ConsumerState<_LoyaltyRateSheet> {
  late final _earnCtrl = TextEditingController(
      text: indonesiaOnly
          ? widget.earnRate.toString().replaceFirst('.', ',')
          : widget.earnRate.toStringAsFixed(widget.earnRate % 1 == 0 ? 0 : 2));
  late final _valueCtrl = TextEditingController(
      text: widget.pointValue
          .toStringAsFixed(widget.pointValue % 1 == 0 ? 0 : 2));

  @override
  void dispose() {
    _earnCtrl.dispose();
    _valueCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(posStrings.localLoyaltyRates,
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            posStrings.localSetHowManyPointsCustomersEarnAnd,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _earnCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: posStrings.localEarnRatePtsPerCurrencyUnit,
              helperMaxLines: 4,
              helperText: posStrings.localEGMeansPtEarnedPerUnit,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _valueCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: posStrings.localPointValueCurrencyPerPt,
              helperMaxLines: 4,
              helperText: posStrings.localEGMeansPtCurrencyUnitDiscount,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () async {
              final earn =
                  double.tryParse(_earnCtrl.text.replaceFirst(',', '.'));
              final value =
                  double.tryParse(_valueCtrl.text.replaceFirst(',', '.'));
              if (earn == null ||
                  !earn.isFinite ||
                  earn <= 0 ||
                  value == null ||
                  !value.isFinite ||
                  value <= 0) {
                return;
              }
              await ref
                  .read(settingsProvider.notifier)
                  .setLoyaltyRates(earnRate: earn, pointValue: value);
              if (context.mounted) Navigator.pop(context);
            },
            child: Text(posStrings.localSave),
          ),
        ],
      ),
    );
  }
}

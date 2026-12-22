import 'package:pos_app/l10n/pos_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pos_app/features/side_nav/presentation/side_nav.dart';
import 'package:pos_app/features/tips/tips_settings.dart';
import 'package:pos_app/shared/widgets/app_dialog.dart';

/// Money > Tips: the preset percentages and the tip base. Reachable only
/// while the Tips feature is on (the router sends it to /pos otherwise).
class TipsScreen extends ConsumerWidget {
  const TipsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(tipsSettingsProvider);
    final notifier = ref.read(tipsSettingsProvider.notifier);
    return Scaffold(
      drawer: const PosDrawer(),
      appBar: AppBar(title: Text(posStrings.tips)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          const TipPresetsEditor(),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: SwitchListTile(
              title: Text(posStrings.tipOnTotalAfterTax),
              subtitle: Text(s.postTax
                  ? posStrings.percentagesApplyToTheTotalWithTax
                  : posStrings.percentagesApplyToThePriceBeforeTax),
              value: s.postTax,
              onChanged: notifier.setPostTax,
            ),
          ),
          const TipPreview(),
        ],
      ),
    );
  }
}

/// One row per percentage: tap to edit, delete icon or swipe to remove,
/// add button up to [kMaxTipPresets]. Each change is saved at once.
class TipPresetsEditor extends ConsumerWidget {
  const TipPresetsEditor({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final presets = ref.watch(tipsSettingsProvider).presets;
    final notifier = ref.read(tipsSettingsProvider.notifier);
    final canAdd = presets.length < kMaxTipPresets;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          ListTile(
            title: Text(posStrings.tipPercentages),
            subtitle: Text(canAdd
                ? posStrings.upToFromAboveTo((kMaxTipPresets).toString())
                : posStrings.mostAddedRemoveOneToAddAnother(
                    (kMaxTipPresets).toString())),
            trailing: IconButton(
              key: const ValueKey('tip-add'),
              tooltip: posStrings.addPercentage,
              icon: const Icon(Icons.add_rounded),
              onPressed: canAdd
                  ? () async {
                      final v = await _askPercent(context, presets, null);
                      if (v != null) await notifier.setPresets([...presets, v]);
                    }
                  : null,
            ),
          ),
          for (var i = 0; i < presets.length; i++) ...[
            const Divider(height: 1, indent: 16),
            Dismissible(
              key: ValueKey('tip-row-${presets[i]}'),
              direction: presets.length > 1
                  ? DismissDirection.endToStart
                  : DismissDirection.none,
              background: Container(
                color: Theme.of(context).colorScheme.error,
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 16),
                child: Icon(Icons.delete_rounded,
                    color: Theme.of(context).colorScheme.onError),
              ),
              onDismissed: (_) => notifier.setPresets([
                for (var j = 0; j < presets.length; j++)
                  if (j != i) presets[j]
              ]),
              child: ListTile(
                title: Text(tipPercentLabel(presets[i])),
                onTap: () async {
                  final v = await _askPercent(context, presets, presets[i]);
                  if (v != null) {
                    await notifier.setPresets([
                      for (var j = 0; j < presets.length; j++)
                        j == i ? v : presets[j]
                    ]);
                  }
                },
                trailing: IconButton(
                  key: ValueKey('tip-remove-$i'),
                  tooltip: posStrings.remove,
                  icon: const Icon(Icons.delete_outline_rounded),
                  // The list never goes empty (an empty list means defaults).
                  onPressed: presets.length > 1
                      ? () => notifier.setPresets([
                            for (var j = 0; j < presets.length; j++)
                              if (j != i) presets[j]
                          ])
                      : null,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Asks for one percentage; null when cancelled. [editing] is the value
  /// being changed (it may be re-entered, other duplicates are refused).
  Future<double?> _askPercent(
      BuildContext context, List<double> presets, double? editing) {
    final others = [
      for (final p in presets)
        if (p != editing) p
    ];
    final ctrl = TextEditingController(
        text: editing == null
            ? ''
            : tipPercentLabel(editing).replaceAll('%', ''));
    return showDialog<double>(
      context: context,
      builder: (ctx) {
        String? error;
        return StatefulBuilder(builder: (ctx, setState) {
          void save() {
            final r = checkTipPreset(ctrl.text, others);
            if (r.error != null) {
              setState(() => error = r.error);
            } else {
              Navigator.pop(ctx, r.value);
            }
          }

          return AppDialog(
            title: Text(editing == null
                ? posStrings.addPercentage
                : posStrings.editPercentage),
            content: TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: posStrings.percentage1376,
                suffixText: '%',
                errorText: error,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) {
                if (error != null) setState(() => error = null);
              },
              onSubmitted: (_) => save(),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(posStrings.cancel)),
              FilledButton(onPressed: save, child: Text(posStrings.save)),
            ],
          );
        });
      },
    );
  }
}

/// How the tip buttons look at payment, from the saved percentages.
class TipPreview extends ConsumerWidget {
  const TipPreview({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final presets = ref.watch(tipsSettingsProvider).presets;
    final tt = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(posStrings.previewAtPayment, style: tt.titleSmall),
            const SizedBox(height: 12),
            Wrap(
              key: const ValueKey('tip-preview'),
              spacing: 10,
              runSpacing: 8,
              children: [
                ChoiceChip(
                    label: Text(posStrings.noTip),
                    selected: true,
                    onSelected: null),
                for (final p in presets)
                  ChoiceChip(
                      label: Text(tipPercentLabel(p)),
                      selected: false,
                      onSelected: null),
                ChoiceChip(
                    label: Text(posStrings.custom),
                    selected: false,
                    onSelected: null),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

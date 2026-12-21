import 'package:pos_app/l10n/pos_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/shared/widgets/app_sheet.dart';
import 'package:pos_app/features/settings/domain/currencies.dart';

// ── Currency ──────────────────────────────────────────────────────────────────

class CurrencySection extends ConsumerWidget {
  const CurrencySection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final symbol = ref.watch(currencySymbolProvider);
    final code = ref.watch(currencyCodeProvider);
    final cs = Theme.of(context).colorScheme;

    if (indonesiaOnly) {
      final zone = ref.watch(settingsProvider.select((s) => s.timezone));
      return Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: ListTile(
          leading: const Icon(Icons.payments_outlined),
          title: Text(code == 'IDR'
              ? 'Rupiah (Rp)'
              : 'Mata uang tersimpan: $code ($symbol)'),
          subtitle: Text(code == 'IDR'
              ? '${zone == "Asia/Jakarta" ? "WIB • " : ""}Jam transaksi mengikuti waktu HP.'
              : 'Nilai toko lama dipertahankan. Cadangkan data sebelum memulai toko baru.'),
        ),
      );
    }
    final match = kPopularCurrencies.where((c) => c.code == code).firstOrNull;
    final displayName =
        match != null ? '${match.name} (${match.symbol})' : '$code ($symbol)';

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: cs.primaryContainer,
          child: Text(
            symbol.length <= 2 ? symbol : symbol[0],
            style: TextStyle(
              color: cs.onPrimaryContainer,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ),
        title: Text(posStrings.currency),
        subtitle: Text(displayName),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => _showCurrencyPicker(context, ref, code),
      ),
    );
  }

  void _showCurrencyPicker(
      BuildContext context, WidgetRef ref, String current) {
    showAppSheet(
      context: context,
      draggable: true,
      initialSize: 0.6,
      builder: (_) => _CurrencyPickerSheet(current: current),
    );
  }
}

// ── Currency picker sheet ─────────────────────────────────────────────────────

class _CurrencyPickerSheet extends ConsumerWidget {
  const _CurrencyPickerSheet({required this.current});
  final String current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(posStrings.selectCurrency,
                style: Theme.of(context).textTheme.titleLarge),
          ),
        ),
        Expanded(
          child: ListView.separated(
            primary: true,
            itemCount: kPopularCurrencies.length,
            separatorBuilder: (_, __) => const Divider(height: 1, indent: 16),
            itemBuilder: (_, i) {
              final c = kPopularCurrencies[i];
              final selected = c.code == current;
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: selected
                      ? cs.primaryContainer
                      : cs.surfaceContainerHighest,
                  child: Text(
                    c.symbol.length <= 2 ? c.symbol : c.symbol[0],
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: selected
                          ? cs.onPrimaryContainer
                          : cs.onSurfaceVariant,
                    ),
                  ),
                ),
                title: Text(c.name),
                subtitle: Text('${c.code} · ${c.symbol}'),
                trailing: selected
                    ? Icon(Icons.check_rounded, color: cs.primary)
                    : null,
                onTap: () async {
                  await ref
                      .read(settingsProvider.notifier)
                      .setCurrency(symbol: c.symbol, code: c.code);
                  if (context.mounted) Navigator.pop(context);
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

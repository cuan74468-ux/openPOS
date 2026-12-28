import 'package:pos_app/l10n/pos_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_app/core/utils/currency_formatter.dart';
import 'package:pos_app/features/cart/domain/cart_item.dart';
import 'package:pos_app/features/cart/presentation/providers/cart_notifier.dart';
import 'package:pos_app/shared/widgets/app_dialog.dart';

// ─── Cart line item ────────────────────────────────────────────────────────────

class CartLineItem extends ConsumerWidget {
  const CartLineItem({super.key, required this.item, required this.fmt});
  final CartItem item;
  final CurrencyFormatter fmt;

  Future<void> _editNote(BuildContext context) async {
    var draft = item.itemNote;
    final note = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AppDialog(
        title: const Text('Catatan item'),
        content: TextFormField(
          initialValue: draft,
          onChanged: (value) => draft = value,
          autofocus: true,
          maxLength: 80,
          decoration: const InputDecoration(hintText: 'mis. tanpa mie'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, draft),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (note != null && context.mounted) {
      ProviderScope.containerOf(context, listen: false)
          .read(cartProvider.notifier)
          .setItemNote(item.productId, note,
              unitLabel: item.unitLabel,
              modifiers: item.modifiers,
              previousNote: item.itemNote);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final notifier = ref.read(cartProvider.notifier);

    if (indonesiaOnly) {
      void change(int delta) {
        final changed = notifier.setQuantity(
            item.productId, item.quantity + delta,
            unitLabel: item.unitLabel,
            modifiers: item.modifiers,
            itemNote: item.itemNote);
        if (!changed && delta > 0) {
          ScaffoldMessenger.of(context)
            ..clearSnackBars()
            ..showSnackBar(SnackBar(
                content: Text(posStrings.localNoMoreInStock(item.name))));
        }
      }

      final title =
          item.isSecondaryUnit ? '${item.name} (${item.unitLabel})' : item.name;
      final meta = <String>[
        if (item.quantity > 1)
          '${item.quantity} × ${fmt.format(item.unitPrice)}',
        if (item.lineDiscount > 0) 'Diskon ${fmt.format(item.lineDiscount)}',
      ];
      Widget action(String label, IconData icon, VoidCallback tap,
              {Color? color}) =>
          SizedBox.square(
              dimension: 48,
              child: IconButton(
                tooltip: '$label $title',
                icon: Icon(icon, color: color, size: 22),
                onPressed: tap,
              ));
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Text(title,
                    style:
                        tt.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                Text(fmt.format(item.lineSubtotal),
                    style:
                        tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              ]),
          if (meta.isNotEmpty) Text(meta.join(' · '), style: tt.bodySmall),
          if (item.modifiers.isNotEmpty)
            Text(item.modifiers.map((m) => m.name).join(', '),
                style: tt.bodyMedium),
          if (item.itemNote.isNotEmpty)
            Text(item.itemNote,
                style: tt.bodyMedium?.copyWith(color: cs.primary)),
          Row(children: [
            action('Kurangi', Icons.remove_circle_outline_rounded,
                () => change(-1)),
            Flexible(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 32),
                    child: Text('${item.quantity}',
                        textAlign: TextAlign.center, style: tt.titleMedium))),
            action('Tambah', Icons.add_circle_outline_rounded, () => change(1),
                color: cs.primary),
            const Spacer(),
            action(
                'Catatan', Icons.edit_note_rounded, () => _editNote(context)),
            action(
                'Hapus',
                Icons.delete_outline_rounded,
                () => notifier.remove(item.productId,
                    unitLabel: item.unitLabel,
                    modifiers: item.modifiers,
                    itemNote: item.itemNote),
                color: cs.error),
          ]),
        ]),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    item.isSecondaryUnit
                        ? '${item.displayName} (${item.unitLabel})'
                        : item.displayName,
                    style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(
                  item.isSecondaryUnit
                      ? posStrings.per(
                          (fmt.formatPlain(item.unitPrice)).toString(),
                          (item.unitLabel).toString())
                      : posStrings
                          .each((fmt.formatPlain(item.unitPrice)).toString()),
                  style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          // Qty stepper
          Row(
            children: [
              _QtyButton(
                icon: Icons.remove_rounded,
                onPressed: () => notifier.setQuantity(
                    item.productId, item.quantity - 1,
                    unitLabel: item.unitLabel,
                    modifiers: item.modifiers,
                    itemNote: item.itemNote),
              ),
              SizedBox(
                width: 36,
                child: Text(
                  '${item.quantity}',
                  textAlign: TextAlign.center,
                  style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              _QtyButton(
                icon: Icons.add_rounded,
                onPressed: () {
                  final added = notifier.setQuantity(
                      item.productId, item.quantity + 1,
                      unitLabel: item.unitLabel,
                      modifiers: item.modifiers,
                      itemNote: item.itemNote);
                  if (added) return;
                  ScaffoldMessenger.of(context)
                    ..clearSnackBars()
                    ..showSnackBar(SnackBar(
                      content: Text(posStrings
                          .localNoMoreInStock((item.name).toString())),
                      duration: const Duration(seconds: 2),
                    ));
                },
              ),
            ],
          ),
          const SizedBox(width: 12),
          // Line total
          SizedBox(
            width: 72,
            child: Text(
              fmt.formatPlain(item.lineSubtotal),
              textAlign: TextAlign.end,
              style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.edit_note_rounded),
            onPressed: () => _editNote(context),
            iconSize: 20,
            padding: const EdgeInsets.only(left: 4),
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
          // Delete
          IconButton(
            icon: Icon(Icons.delete_outline_rounded, color: cs.error),
            onPressed: () => notifier.remove(item.productId,
                unitLabel: item.unitLabel,
                modifiers: item.modifiers,
                itemNote: item.itemNote),
            iconSize: 20,
            padding: const EdgeInsets.only(left: 4),
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
        ],
      ),
    );
  }
}

class _QtyButton extends StatelessWidget {
  const _QtyButton({required this.icon, required this.onPressed});
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(icon, size: 16),
      ),
    );
  }
}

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
    final controller = TextEditingController(text: item.itemNote);
    final note = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AppDialog(
        title: const Text('Catatan item'),
        content: TextField(
          controller: controller,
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
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    controller.dispose();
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

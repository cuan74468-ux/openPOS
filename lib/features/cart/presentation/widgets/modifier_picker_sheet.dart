import 'package:flutter/material.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/utils/currency_formatter.dart';
import 'package:pos_app/features/cart/domain/cart_item.dart';
import 'package:pos_app/l10n/pos_locale.dart';

/// One active modifier group, ready for the picker.
class ModifierGroupChoice {
  const ModifierGroupChoice({required this.group, required this.options});
  final ProductModifierGroup group;
  final List<ProductModifierOption> options;
}

/// Loads the active modifier groups for [product] from the database.
/// Kept at the UI boundary so the cart domain stays free of Drift queries.
Future<List<ModifierGroupChoice>> loadModifierChoices(
    AppDatabase db, int productId) async {
  final groups = await db.productsDao.getModifiersForProduct(productId);
  final variants = await db.productsDao.getVariantsForProduct(productId);
  // Variant ids are local to their tables. Negative ids keep the two
  // namespaces distinct in cart, held ticket and receipt snapshots.
  return [
    for (final v in variants)
      ModifierGroupChoice(
          group: ProductModifierGroup(
              id: -v.group.id,
              productId: productId,
              name: v.group.name,
              isActive: true),
          options: [
            for (final o in v.options)
              ProductModifierOption(
                  id: -o.id,
                  groupId: -o.groupId,
                  name: o.name,
                  priceDelta: o.priceDelta,
                  isActive: true)
          ]),
    for (final g in groups)
      ModifierGroupChoice(
        group: g.group,
        options: g.options,
      ),
  ];
}

/// Bottom sheet for choosing optional paid extras. Returns the ordered list
/// of picked options, or null when the cashier closes without adding.
class ModifierPickerSheet extends StatefulWidget {
  const ModifierPickerSheet({
    super.key,
    required this.product,
    required this.groups,
    required this.fmt,
  });

  final Product product;
  final List<ModifierGroupChoice> groups;
  final CurrencyFormatter fmt;

  @override
  State<ModifierPickerSheet> createState() => _ModifierPickerSheetState();
}

class _ModifierPickerSheetState extends State<ModifierPickerSheet> {
  final Set<int> _selected = {};

  List<CartModifier> get _chosen => [
        for (final group in widget.groups)
          for (final option in group.options)
            if (_selected.contains(option.id))
              CartModifier(
                id: option.id,
                name: option.name,
                priceDelta: option.priceDelta,
                groupName: group.group.name,
              ),
      ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final total = widget.product.price +
        _chosen.fold<double>(0, (sum, m) => sum + m.priceDelta);

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                widget.product.name,
                style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final group in widget.groups) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 10, 8, 4),
                    child: Text(
                        group.group.id < 0
                            ? '${group.group.name} · pilih satu'
                            : group.group.name,
                        style: tt.labelLarge
                            ?.copyWith(color: cs.onSurfaceVariant)),
                  ),
                  for (final option in group.options)
                    CheckboxListTile(
                      value: _selected.contains(option.id),
                      onChanged: (on) => setState(() {
                        if (on == true) {
                          if (group.group.id < 0) {
                            _selected.removeAll(group.options.map((o) => o.id));
                          }
                          _selected.add(option.id);
                        } else {
                          _selected.remove(option.id);
                        }
                      }),
                      title: Text(option.name),
                      subtitle: option.priceDelta == 0
                          ? null
                          : Text(
                              option.priceDelta > 0
                                  ? '+${widget.fmt.formatPlain(option.priceDelta)}'
                                  : widget.fmt.formatPlain(option.priceDelta),
                            ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: total < 0 ||
                        widget.groups.any((g) =>
                            g.group.id < 0 &&
                            !g.options.any((o) => _selected.contains(o.id)))
                    ? null
                    : () => Navigator.pop(context, _chosen),
                child: Text(
                    '${posStrings.add} · ${widget.fmt.formatPlain(total)}'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

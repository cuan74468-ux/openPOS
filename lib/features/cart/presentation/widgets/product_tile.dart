import 'package:pos_app/features/products/presentation/product_photo.dart';
import 'package:pos_app/shared/widgets/step_button.dart';
import 'package:pos_app/l10n/pos_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/features/cart/domain/pos_catalog_provider.dart';
import 'package:pos_app/features/cart/presentation/pos_cart_actions.dart';
import 'package:pos_app/features/cart/presentation/widgets/modifier_picker_sheet.dart';
import 'package:pos_app/features/products/domain/favorites_provider.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/features/products/domain/products_provider.dart';

/// Watches only what it shows: this product's main-unit quantity, whether
/// it is a favourite, and the currency format. A cart change elsewhere does
/// not rebuild it, and its taps read the cart when they happen.
class PosProductTile extends ConsumerWidget {
  const PosProductTile({
    super.key,
    required this.product,
    required this.units,
    required this.stock,
  });

  /// Units and Stock tracking switches, watched ONCE by the product grid /
  /// list and passed down, so a tile watches nothing more than before.
  final bool units;
  final bool stock;

  final Product product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final fmt = ref.watch(currencyFormatterProvider);
    final qtyInCart = ref
        .watch(cartMainUnitQtyProvider.select((qty) => qty[product.id] ?? 0));
    final isFavorite =
        ref.watch(favoritesProvider.select((ids) => ids.contains(product.id)));

    Future<void> onTap() async {
      final actions = PosCartActions.of(context);
      final actionsContext = context;
      final db = ref.read(databaseProvider);
      final groups = await loadModifierChoices(db, product.id);
      if (groups.isEmpty) {
        actions.add(product);
      } else {
        if (!actionsContext.mounted) return;
        await actions.pickModifiers(actionsContext, product, groups);
      }
    }

    Future<void> onIncrement() => onTap();
    void onDecrement() => PosCartActions.of(context).step(product, -1);
    void onToggleFavorite() =>
        ref.read(favoritesProvider.notifier).toggle(product.id);
    // Units off: no second-unit picker. Stock tracking off: no caps or
    // out-of-stock state.
    final onLongPress = !units || product.secondaryUnit == null
        ? null
        : () => PosCartActions.of(context).pickUnit(context, product);

    final inCart = qtyInCart > 0;
    // is_out_of_stock flag OR negative qty (over-sold) → blocked.
    // 0 = unlimited — tappable.
    final outOfStock =
        stock && (product.isOutOfStock || product.stockQuantity < 0);
    // Tracked product already at its stock cap in the cart.
    final atCap = stock &&
        !outOfStock &&
        product.stockQuantity > 0 &&
        qtyInCart >= product.stockQuantity;

    if (indonesiaOnly) {
      return Material(
        color: inCart ? cs.primaryContainer : cs.surface,
        child: InkWell(
          onTap: outOfStock ? null : onTap,
          onLongPress: outOfStock ? null : onLongPress,
          child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(children: [
                SizedBox.square(dimension: 52, child: ProductPhoto.of(product)),
                const SizedBox(width: 8),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(product.name,
                          style: tt.titleSmall,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis),
                      FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                              outOfStock
                                  ? posStrings.localOutOfStock
                                  : fmt.format(product.price),
                              maxLines: 1,
                              style: tt.titleSmall?.copyWith(
                                  color: outOfStock ? cs.error : cs.primary))),
                    ])),
                IconButton(
                    tooltip:
                        isFavorite ? 'Hapus dari favorit' : 'Jadikan favorit',
                    onPressed: onToggleFavorite,
                    icon: Icon(isFavorite
                        ? Icons.star_rounded
                        : Icons.star_border_rounded)),
                if (inCart)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    StepButton(
                        size: 48,
                        icon: qtyInCart == 1
                            ? Icons.delete_outline_rounded
                            : Icons.remove_rounded,
                        isDestructive: qtyInCart == 1,
                        onTap: onDecrement),
                    SizedBox(
                        width: 30,
                        child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('$qtyInCart', style: tt.titleMedium))),
                    StepButton(
                        size: 48,
                        icon: Icons.add_rounded,
                        onTap: atCap || outOfStock ? null : onIncrement),
                  ])
                else
                  IconButton(
                      tooltip: 'Tambah ${product.name}',
                      onPressed: outOfStock ? null : onTap,
                      icon: const Icon(Icons.add_rounded)),
              ])),
        ),
      );
    }

    return GestureDetector(
      // Root tile stays tappable at cap — PosCartActions surfaces
      // the "Only N in stock" snackbar. The greyed `+` button is the
      // visual cap indicator.
      onTap: outOfStock
          ? null
          : (inCart
              ? onIncrement
              : () {
                  onTap();
                }),
      onLongPress: outOfStock ? null : onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        decoration: inCart
            ? BoxDecoration(
                color: cs.primaryContainer,
                borderRadius: BorderRadius.circular(14),
              )
            : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            // ── Favorite star ───────────────────────────────────────────
            GestureDetector(
              onTap: onToggleFavorite,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Icon(
                  isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
                  size: 20,
                  color: isFavorite
                      ? cs.tertiary
                      : (inCart ? cs.onPrimaryContainer : cs.onSurface)
                          .withValues(alpha: isFavorite ? 1.0 : 0.35),
                ),
              ),
            ),
            // ── Name ────────────────────────────────────────────────────
            Expanded(
              child: Text(
                product.name,
                style: tt.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: outOfStock
                      ? cs.onSurface.withValues(alpha: 0.3)
                      : inCart
                          ? cs.onPrimaryContainer
                          : cs.onSurface,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 12),
            // ── Price ───────────────────────────────────────────────────
            if (outOfStock)
              Text(
                posStrings.localOutOfStock,
                style: tt.labelSmall?.copyWith(
                  color: cs.error.withValues(alpha: 0.6),
                  fontWeight: FontWeight.w600,
                ),
              )
            else
              Text(
                fmt.formatPlain(product.price),
                style: tt.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: inCart ? cs.onPrimaryContainer : cs.onSurfaceVariant,
                ),
              ),
            const SizedBox(width: 12),
            // ── Stepper or add ───────────────────────────────────────────
            if (inCart)
              _Stepper(
                qty: qtyInCart,
                onIncrement: atCap ? null : onIncrement,
                onDecrement: onDecrement,
                cs: cs,
                tt: tt,
              )
            else if (!outOfStock)
              Icon(Icons.add_rounded, size: 22, color: cs.primary),
          ],
        ),
      ),
    );
  }
}

// ─── Stepper ──────────────────────────────────────────────────────────────────

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.qty,
    required this.onIncrement,
    required this.onDecrement,
    required this.cs,
    required this.tt,
  });
  final int qty;
  final VoidCallback? onIncrement;
  final VoidCallback onDecrement;
  final ColorScheme cs;
  final TextTheme tt;

  @override
  Widget build(BuildContext context) {
    final isLast = qty == 1;
    final incDisabled = onIncrement == null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _StepBtn(
          icon: isLast ? Icons.delete_outline_rounded : Icons.remove_rounded,
          onTap: onDecrement,
          color: isLast ? cs.error : cs.onPrimaryContainer,
          bg: isLast
              ? cs.errorContainer.withValues(alpha: 0.5)
              : cs.onPrimaryContainer.withValues(alpha: 0.15),
        ),
        SizedBox(
          width: 28,
          child: Text(
            '$qty',
            textAlign: TextAlign.center,
            style: tt.bodyMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: cs.onPrimaryContainer,
            ),
          ),
        ),
        _StepBtn(
          icon: Icons.add_rounded,
          onTap: onIncrement,
          color:
              cs.onPrimaryContainer.withValues(alpha: incDisabled ? 0.25 : 1.0),
          bg: cs.onPrimaryContainer
              .withValues(alpha: incDisabled ? 0.04 : 0.15),
        ),
      ],
    );
  }
}

class _StepBtn extends StatelessWidget {
  const _StepBtn({
    required this.icon,
    required this.onTap,
    required this.color,
    required this.bg,
  });
  final IconData icon;
  final VoidCallback? onTap;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
        child: Icon(icon, size: 15, color: color),
      ),
    );
  }
}

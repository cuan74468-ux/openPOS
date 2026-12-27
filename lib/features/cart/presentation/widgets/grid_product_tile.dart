import 'package:pos_app/features/products/presentation/product_photo.dart';
import 'package:pos_app/l10n/pos_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/theme/tokens.dart';
import 'package:pos_app/features/cart/domain/pos_catalog_provider.dart';
import 'package:pos_app/features/cart/presentation/pos_cart_actions.dart';
import 'package:pos_app/features/cart/presentation/widgets/modifier_picker_sheet.dart';
import 'package:pos_app/features/products/domain/favorites_provider.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/features/products/domain/products_provider.dart';
import 'package:pos_app/shared/widgets/step_button.dart';

/// Watches only what it shows: this product's main-unit quantity, whether
/// it is a favourite, and the currency format. A cart change elsewhere does
/// not rebuild it, and its taps read the cart when they happen.
class GridProductTile extends ConsumerWidget {
  const GridProductTile({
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
        color:
            inCart ? cs.primaryContainer.withValues(alpha: 0.35) : cs.surface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
                color: inCart ? cs.primary : cs.outlineVariant,
                width: inCart ? 1.5 : 1)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: outOfStock ? null : onTap,
          onLongPress: outOfStock ? null : onLongPress,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(7, 7, 7, 5),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Expanded(
                        child: Text(product.name,
                            style: tt.titleSmall?.copyWith(
                                height: 1.15,
                                fontSize: 14,
                                fontWeight: FontWeight.bold),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis)),
                    if (product.imagePath != null)
                      ProductPhoto(name: product.imagePath!),
                  ])),
              FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                      outOfStock
                          ? posStrings.localOutOfStock
                          : fmt.format(product.price),
                      maxLines: 1,
                      style: tt.titleSmall?.copyWith(
                          fontSize: 15,
                          height: 1.15,
                          color: outOfStock ? cs.error : cs.primary,
                          fontWeight: FontWeight.w800))),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                if (inCart) ...[
                  StepButton(
                      size: 48,
                      icon: qtyInCart == 1
                          ? Icons.delete_outline_rounded
                          : Icons.remove_rounded,
                      onTap: onDecrement,
                      isDestructive: qtyInCart == 1),
                  Expanded(
                      child: Center(
                          child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('x$qtyInCart',
                                  style: tt.labelLarge?.copyWith(
                                      fontWeight: FontWeight.bold))))),
                  StepButton(
                      size: 48,
                      icon: Icons.add_rounded,
                      onTap: outOfStock || atCap ? null : onIncrement),
                ] else ...[
                  IconButton(
                      tooltip:
                          isFavorite ? 'Hapus dari favorit' : 'Jadikan favorit',
                      onPressed: onToggleFavorite,
                      icon: Icon(
                          isFavorite
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          color:
                              isFavorite ? cs.tertiary : cs.onSurfaceVariant)),
                  IconButton.filledTonal(
                      tooltip: 'Tambah ${product.name}',
                      onPressed: outOfStock ? null : onTap,
                      icon: const Icon(Icons.add_rounded)),
                ],
              ]),
            ]),
          ),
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
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          // ── Card ──────────────────────────────────────────────────────
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: cs.brightness == Brightness.dark
                    ? [
                        const Color(0xFF3C3D47)
                            .withValues(alpha: inCart ? 0.95 : 0.80),
                        const Color(0xFF383942)
                            .withValues(alpha: inCart ? 0.90 : 0.70),
                      ]
                    : [
                        Colors.white.withValues(alpha: inCart ? 0.95 : 0.82),
                        Colors.white.withValues(alpha: inCart ? 0.88 : 0.68),
                      ],
              ),
              borderRadius: BorderRadius.circular(18),
              border: inCart
                  ? Border.all(color: cs.primary, width: 1.5)
                  : Border.all(
                      color: cs.brightness == Brightness.dark
                          ? Colors.white.withValues(alpha: 0.09)
                          : Colors.white.withValues(alpha: 0.75),
                    ),
              boxShadow: [
                BoxShadow(
                  color: inCart
                      ? cs.primary.withValues(alpha: AppOpacity.strong)
                      : Colors.black.withValues(alpha: AppOpacity.soft),
                  blurRadius: inCart ? 12 : 6,
                  spreadRadius: inCart ? 1 : 0,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Name ────────────────────────────────────────────────
                Expanded(
                  child: Text(
                    product.name,
                    style: (indonesiaOnly ? tt.titleSmall : tt.bodySmall)
                        ?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: outOfStock
                          ? cs.onSurface.withValues(alpha: 0.3)
                          : cs.onSurface,
                      height: 1.2,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 4),
                // ── Price ───────────────────────────────────────────────
                Padding(
                  padding:
                      EdgeInsets.only(right: indonesiaOnly && !inCart ? 38 : 0),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      outOfStock
                          ? posStrings.localOutOfStock
                          : fmt.format(product.price),
                      maxLines: 1,
                      style: (indonesiaOnly ? tt.titleSmall : tt.bodySmall)
                          ?.copyWith(
                        fontWeight:
                            indonesiaOnly ? FontWeight.w700 : FontWeight.w500,
                        color: outOfStock
                            ? cs.error
                            : indonesiaOnly
                                ? cs.onSurface
                                : cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                // ── Stepper row (in-cart only) ───────────────────────────
                if (inCart) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                          child: Align(
                              alignment: Alignment.centerLeft,
                              child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    'x$qtyInCart',
                                    style: tt.labelSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: cs.onSurface,
                                    ),
                                  )))),
                      StepButton(
                        size: indonesiaOnly ? 48 : 26,
                        icon: qtyInCart == 1
                            ? Icons.delete_outline_rounded
                            : Icons.remove_rounded,
                        onTap: onDecrement,
                        isDestructive: qtyInCart == 1,
                      ),
                      const SizedBox(width: 4),
                      StepButton(
                        size: indonesiaOnly ? 48 : 26,
                        icon: Icons.add_rounded,
                        onTap: atCap ? null : onIncrement,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          // ── Favorite star (bottom-right, hidden when in cart) ─────────
          if (!inCart)
            Positioned(
              bottom: indonesiaOnly ? 0 : 4,
              right: indonesiaOnly ? 0 : 4,
              child: GestureDetector(
                onTap: onToggleFavorite,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  width: indonesiaOnly ? 48 : 24,
                  height: indonesiaOnly ? 48 : 24,
                  alignment: Alignment.center,
                  child: Icon(
                    isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
                    size: indonesiaOnly ? 20 : 14,
                    color: isFavorite
                        ? cs.tertiary
                        : indonesiaOnly
                            ? cs.onSurfaceVariant
                            : cs.onSurface.withValues(alpha: 0.3),
                  ),
                ),
              ),
            ),
          // ── Badge ─────────────────────────────────────────────────────
          if (inCart && !indonesiaOnly)
            Positioned(
              top: -8,
              right: -8,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: cs.primary,
                  shape: BoxShape.circle,
                  border: Border.all(color: cs.surface, width: 2),
                ),
                alignment: Alignment.center,
                child: Text(
                  'x$qtyInCart',
                  style: tt.labelSmall?.copyWith(
                    color: cs.onPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 9,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

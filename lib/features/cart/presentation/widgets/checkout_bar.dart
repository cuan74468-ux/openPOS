import 'package:pos_app/features/products/domain/products_provider.dart';
import 'package:pos_app/l10n/pos_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/core/theme/app_theme.dart';
import 'package:pos_app/features/cart/domain/service_mode.dart';
import 'package:pos_app/features/cart/presentation/providers/cart_notifier.dart';
import 'package:pos_app/features/cart/presentation/widgets/ticket_name_dialog.dart';
import 'package:pos_app/features/guides/guides_catalog.dart';
import 'package:pos_app/features/guides/presentation/guide_target.dart';

// ─── Checkout bar (bottomNavigationBar slot) ──────────────────────────────────

/// The narrowest the cart button may get before Save drops its label.
/// With the app's font, a 360 px phone at normal text with Held tickets,
/// Customers and Tables all on leaves the cart button 64 px beside a
/// labelled Save (as before this rule), so 60 keeps that phone as it was;
/// at 320 px with 2x text Save becomes an icon and the cart button gets
/// 120 px.
// Keep a readable checkout label in Indonesian alongside the item count.
const _kMinCartWidth = indonesiaOnly ? 136.0 : 60.0;

class CheckoutBar extends ConsumerWidget {
  const CheckoutBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemCount = ref.watch(
        cartProvider.select((cart) => cart.fold(0, (s, i) => s + i.quantity)));
    if (itemCount == 0) return const SizedBox.shrink();

    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final session = ref.watch(cartSessionProvider);
    final assignedCustomerId = session.customerId;
    final assignedTableId = session.tableId;
    final held = ref.watch(featureOnProvider(Feature.heldTickets));
    final customersOn = ref.watch(featureOnProvider(Feature.customers));
    final tablesOn = ref.watch(featureOnProvider(Feature.tables));

    final total = indonesiaOnly
        ? ref
            .watch(currencyFormatterProvider)
            .format(ref.watch(cartSummaryProvider.select((s) => s.total)))
        : '';
    final bottomInset = MediaQuery.of(context).padding.bottom;

    // No BackdropFilter: this bar sits in the Scaffold's bottomNavigationBar
    // slot with nothing scrolling behind it, so a blur would only re-blur
    // the static background gradient on every frame.
    return Container(
      decoration: AppTheme.frostedBar(cs),
      padding: indonesiaOnly
          ? EdgeInsets.fromLTRB(12, 4, 12, bottomInset + 10)
          : EdgeInsets.fromLTRB(16, 12, 16, bottomInset + 16),
      child: LayoutBuilder(builder: (context, box) {
        // A narrow screen or large text: Save becomes a square icon button
        // (its name in a tooltip) and the square buttons and gaps get a
        // little smaller, so the cart button keeps room.
        final iconButtons = (customersOn ? 66.0 : 0) + (tablesOn ? 66.0 : 0);
        final saveLabel = TextPainter(
          text: TextSpan(
              text: posStrings.save,
              style: Theme.of(context).textTheme.labelLarge),
          textScaler: MediaQuery.textScalerOf(context),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout();
        // Icon 18, gap 8, padding 16 + 24, the gap after it 10.
        final saveWidth = held ? saveLabel.width + 18 + 8 + 40 + 10 : 0.0;
        saveLabel.dispose();
        final compactSave =
            box.maxWidth - iconButtons - saveWidth < _kMinCartWidth;
        final square = compactSave ? 48.0 : 56.0;
        final gap = compactSave ? 8.0 : 10.0;
        final squares =
            (held ? 1 : 0) + (customersOn ? 1 : 0) + (tablesOn ? 1 : 0);
        final cartWidth = compactSave
            ? box.maxWidth - squares * (square + gap)
            : box.maxWidth - iconButtons - saveWidth;
        // A narrow cart button: less padding, so its icon and count fit.
        final cartStyle = indonesiaOnly || cartWidth < 100
            ? AppTheme.ctaButtonStyle(cs).copyWith(
                padding: const WidgetStatePropertyAll(
                    EdgeInsets.symmetric(horizontal: 10)))
            : AppTheme.ctaButtonStyle(cs);
        // When the two quick links do not fit, the same pickers are
        // available under Info pesanan inside the cart.
        final quickLinks = !indonesiaOnly ||
            cartWidth >= MediaQuery.textScalerOf(context).scale(210);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── Service mode (BLP-13) ──────────────────────────────────
            // Dine-in / bungkus / delivery: a label on the sale only.
            // Tap the chosen one again to clear it.
            if (indonesiaOnly)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: SizedBox(
                  width: double.infinity,
                  child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        spacing: 6,
                        children: [
                          for (final m in kServiceModes)
                            ChoiceChip(
                              key: ValueKey('mode-layanan-$m'),
                              label: Text(serviceModeLabel(m) ?? m),
                              showCheckmark: false,
                              selected: session.serviceMode == m,
                              visualDensity: VisualDensity.compact,
                              onSelected: (on) => ref
                                  .read(cartSessionProvider.notifier)
                                  .setServiceMode(on ? m : null),
                            ),
                        ],
                      )),
                ),
              ),
            Row(
              children: [
                // ── Save as ticket ─────────────────────────────────────────
                if (held) ...[
                  Semantics(
                    hint: posStrings.savesTheTicketLongPressToName,
                    child: GestureDetector(
                      // Right-click on desktop.
                      onSecondaryTap: () =>
                          saveCartAsTicket(context, ref, askName: true),
                      child: SizedBox(
                        key: const ValueKey('checkout-save'),
                        height: 56,
                        width: compactSave ? square : null,
                        child: GuideTarget(
                          id: kTargetHoldTicket,
                          child: compactSave
                              ? Tooltip(
                                  message: posStrings.save,
                                  child: OutlinedButton(
                                    onPressed: () =>
                                        saveCartAsTicket(context, ref),
                                    onLongPress: () => saveCartAsTicket(
                                        context, ref,
                                        askName: true),
                                    style: AppTheme.iconButtonStyle(cs,
                                        isActive: false),
                                    child: Icon(
                                        Icons.pause_circle_outline_rounded,
                                        semanticLabel: posStrings.save),
                                  ),
                                )
                              : OutlinedButton.icon(
                                  onPressed: () =>
                                      saveCartAsTicket(context, ref),
                                  onLongPress: () => saveCartAsTicket(
                                      context, ref,
                                      askName: true),
                                  icon: const Icon(
                                      Icons.pause_circle_outline_rounded,
                                      size: 18),
                                  label: Text(posStrings.save),
                                ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: gap),
                ],
                // ── Customer button ────────────────────────────────────────
                if (customersOn && quickLinks) ...[
                  SizedBox(
                    key: const ValueKey('checkout-customer'),
                    height: 56,
                    width: square,
                    child: Tooltip(
                      message: assignedCustomerId != null
                          ? posStrings.customerAssigned
                          : posStrings.assignCustomer,
                      child: OutlinedButton(
                        onPressed: () => context.push('/customers'),
                        style: AppTheme.iconButtonStyle(
                          cs,
                          isActive: assignedCustomerId != null,
                        ),
                        child: Icon(
                          assignedCustomerId != null
                              ? Icons.person_rounded
                              : Icons.person_outline_rounded,
                          color: assignedCustomerId != null ? cs.primary : null,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: gap),
                ],
                // ── Table button ───────────────────────────────────────────
                if (tablesOn && quickLinks) ...[
                  SizedBox(
                    key: const ValueKey('checkout-table'),
                    height: 56,
                    width: square,
                    child: Tooltip(
                      message: assignedTableId != null
                          ? posStrings.tableAssigned
                          : posStrings.assignTable,
                      child: OutlinedButton(
                        onPressed: () => context.push('/tables'),
                        style: AppTheme.iconButtonStyle(
                          cs,
                          isActive: assignedTableId != null,
                        ),
                        child: Icon(
                          assignedTableId != null
                              ? Icons.table_restaurant_rounded
                              : Icons.table_restaurant_outlined,
                          color: assignedTableId != null ? cs.primary : null,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: gap),
                ],
                // ── Checkout CTA ───────────────────────────────────────────
                Expanded(
                  child: GuideTarget(
                    id: kTargetOpenCart,
                    child: SizedBox(
                      height: indonesiaOnly ? null : 56,
                      child: FilledButton(
                        onPressed: () => context.push('/cart'),
                        style: indonesiaOnly
                            ? cartStyle.copyWith(
                                minimumSize:
                                    const WidgetStatePropertyAll(Size(0, 56)),
                                padding: const WidgetStatePropertyAll(
                                    EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 8)),
                              )
                            : cartStyle,
                        child: indonesiaOnly
                            ? SizedBox(
                                width: double.infinity,
                                child: Wrap(
                                    alignment: WrapAlignment.spaceBetween,
                                    spacing: 6,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text('Keranjang ($itemCount)'),
                                      Text(total,
                                          key: const ValueKey('catalog-total')),
                                    ]))
                            : Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Icon(
                                      Icons.shopping_cart_checkout_rounded,
                                      color: AppTheme.onBrandRed),
                                  Flexible(
                                    child: Text(
                                      '$itemCount',
                                      maxLines: 1,
                                      softWrap: false,
                                      overflow: TextOverflow.ellipsis,
                                      style: tt.titleSmall?.copyWith(
                                        color: AppTheme.onBrandRed
                                            .withValues(alpha: 0.8),
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      }),
    );
  }
}

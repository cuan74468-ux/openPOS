/// Cart detail (`/cart`). Header/pickers, line items, summary and the
/// sheets they open live in `widgets/`; this file only lays them out.
library;

import 'package:pos_app/l10n/pos_locale.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:pos_app/core/theme/app_theme.dart';
import 'package:pos_app/features/cart/presentation/clear_cart.dart';
import 'package:pos_app/features/cart/presentation/providers/cart_notifier.dart';
import 'package:pos_app/features/cart/presentation/widgets/cart_line_item.dart';
import 'package:pos_app/features/cart/presentation/widgets/order_summary.dart';
import 'package:pos_app/features/cart/presentation/widgets/ticket_header.dart';
import 'package:pos_app/features/guides/guides_catalog.dart';
import 'package:pos_app/features/guides/presentation/guide_target.dart';
import 'package:pos_app/features/products/domain/products_provider.dart';
import 'package:pos_app/shared/empty_state_text.dart';
import 'package:pos_app/shared/widgets/app_empty_state.dart';

class CartDetailScreen extends ConsumerWidget {
  const CartDetailScreen({super.key});

  void _details(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
            title: const Text('Rincian pembayaran'),
            trailing: IconButton(
                tooltip: 'Tutup rincian',
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(sheet))),
        Flexible(
            child: SingleChildScrollView(
          child: Consumer(
              builder: (_, ref, __) => OrderSummary(
                    summary: ref.watch(cartSummaryProvider),
                    fmt: ref.watch(currencyFormatterProvider),
                  )),
        )),
      ])),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final summary = ref.watch(cartSummaryProvider);
    final fmt = ref.watch(currencyFormatterProvider);
    final session = ref.watch(cartSessionProvider);
    final cs = Theme.of(context).colorScheme;
    // Only read while the cart is empty, so a full cart costs nothing here.
    final noProducts = cart.isEmpty &&
        (ref.watch(productsStreamProvider).valueOrNull?.isEmpty ?? false);

    if (indonesiaOnly && cart.isNotEmpty) {
      final count = cart.fold<int>(0, (sum, item) => sum + item.quantity);
      final largeText = MediaQuery.textScalerOf(context).scale(14) > 20;
      return Scaffold(
        appBar: AppBar(
          title: Text('Keranjang ($count)',
              style: Theme.of(context).textTheme.titleMedium),
          actions: [
            IconButton(
              tooltip: 'Kosongkan keranjang',
              icon: const Icon(Icons.remove_shopping_cart_outlined),
              onPressed: () => clearCartWithUndo(context, ref),
            ),
          ],
        ),
        body: SafeArea(
          bottom: false,
          child: ListView.separated(
            key: const ValueKey('order-lines'),
            itemCount: cart.length + 1,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, i) {
              if (i == 0) {
                return Column(children: [
                  if (summary.taxNotices.isNotEmpty)
                    ListTile(
                      leading:
                          Icon(Icons.warning_amber_rounded, color: cs.error),
                      title: const Text('Periksa pajak'),
                      subtitle: Text(summary.taxNotices.join('\n')),
                      onTap: () => _details(context),
                    ),
                  ExpansionTile(
                    key: PageStorageKey('ticket-${session.ticketNumber}'),
                    title: const Text('Info pesanan'),
                    dense: true,
                    minTileHeight: 48,
                    children: [TicketHeader(session: session)],
                  )
                ]);
              }
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: CartLineItem(item: cart[i - 1], fmt: fmt),
              );
            },
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: DecoratedBox(
            decoration: AppTheme.frostedBar(cs),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: Row(children: [
                if (largeText)
                  IconButton(
                      tooltip: 'Rincian',
                      onPressed: () => _details(context),
                      icon: const Icon(Icons.receipt_long_outlined))
                else
                  TextButton(
                      onPressed: () => _details(context),
                      child: const Text('Rincian')),
                const SizedBox(width: 6),
                Expanded(
                    child: GuideTarget(
                  id: kTargetCheckout,
                  child: FilledButton(
                    key: const ValueKey('order-pay'),
                    style: AppTheme.ctaButtonStyle(cs).copyWith(
                      minimumSize: const WidgetStatePropertyAll(Size(0, 56)),
                      padding: const WidgetStatePropertyAll(
                          EdgeInsets.symmetric(horizontal: 14, vertical: 8)),
                    ),
                    onPressed: () => context.push('/payment'),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      children: [
                        const Text('Bayar'),
                        Text(fmt.format(summary.total))
                      ],
                    ),
                  ),
                )),
              ]),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(cart.isEmpty
            ? posStrings.cart
            : posStrings
                .cart347((cart.fold(0, (s, i) => s + i.quantity)).toString())),
        actions: [
          if (cart.isNotEmpty)
            TextButton(
              onPressed: () => clearCartWithUndo(context, ref),
              child: Text(posStrings.clear),
            ),
        ],
      ),
      body: cart.isEmpty
          ? AppEmptyState(
              icon: Icons.shopping_cart_outlined,
              title: kEmptyCartTitle,
              subtitle: kEmptyCartBody,
              action: noProducts
                  ? AppEmptyState.button(
                      key: const ValueKey('empty-cart-add-product'),
                      label: kAddProduct,
                      onPressed: () => context.push('/products/add'),
                    )
                  : AppEmptyState.button(
                      key: const ValueKey('empty-cart-browse'),
                      label: kBrowseProducts,
                      onPressed: () => context.pop(),
                    ),
            )
          : Column(
              children: [
                TicketHeader(session: session),
                Expanded(
                  child: ListView.separated(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: cart.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) => CartLineItem(
                      item: cart[i],
                      fmt: fmt,
                    ),
                  ),
                ),
                OrderSummary(summary: summary, fmt: fmt),
              ],
            ),
      bottomNavigationBar: cart.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: GuideTarget(
                  id: kTargetCheckout,
                  child: SizedBox(
                    height: 56,
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => context.push('/payment'),
                      style: AppTheme.ctaButtonStyle(cs),
                      child: Text(
                        posStrings
                            .checkout((fmt.format(summary.total)).toString()),
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

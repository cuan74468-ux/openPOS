import 'package:pos_app/l10n/pos_locale.dart';
import 'package:pos_app/features/cart/domain/cart_calculator.dart';
import 'package:pos_app/features/vouchers/domain/voucher_service.dart';
import 'package:pos_app/features/production/domain/batch_stock.dart';
import 'package:drift/drift.dart' show Value;

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/services/audit_service.dart';
import 'package:pos_app/features/cart/domain/split_payment.dart';
import 'package:pos_app/core/utils/money.dart';
import 'package:pos_app/features/cart/domain/cart_item.dart';
import 'package:pos_app/features/cart/presentation/providers/cart_notifier.dart';
import 'package:pos_app/features/tips/tip_math.dart';

class SaleChanged extends StateError {
  SaleChanged(super.message);
}

class VoucherChanged extends StateError {
  VoucherChanged(super.message);
}

/// Atomically commits a completed sale. Returns the new order ID.
///
/// [trackStock] false (Stock tracking switched off) skips every stock
/// deduction, bundles' components included.
///
/// All DB writes run inside a single transaction — if any step fails,
/// nothing persists (no phantom orders, stock untouched, loyalty intact).
/// Throws on any failure; caller is responsible for UI error handling.
///
/// [saleKey]: the key `HeldOrdersNotifier.beginPayment` wrote on the held
/// ticket this sale came from; it is recorded with the order, in the same
/// transaction, so the ticket can never be sold a second time.
///
/// [now]: the sale's time, for the order, its stock movements and its
/// audit entry. Omitted (every till sale) the database's own clock stamps
/// them, as always; the sample shop passes backdated times.
Future<int> placeOrder(
  AppDatabase db,
  AuditService audit, {
  required List<CartItem> cart,
  required CartSummary summary,
  required CartSession session,
  required String paymentMethod,
  required double tenderedAmount,
  String invoicePrefix = '',
  bool trackStock = true,
  double tipAmount = 0,
  String? saleKey,
  DateTime? now,

  /// Payment lines of a split sale. Omitted: one line for [paymentMethod]
  /// covering the whole total (every single-method sale).
  List<PaymentLine>? payments,

  /// 'dine-in' | 'bungkus' | 'delivery', or null when not picked.
  String? serviceMode,
}) {
  final at = now == null ? const Value<DateTime>.absent() : Value(now);
  // Never negative; the tip is kept apart from the sale (`total` is tip-free).
  final tip = tipAmount > 0 ? roundMoney(tipAmount) : 0.0;
  // Second guard behind the payment screen's confirmation: a tip far beyond
  // the sale is a typo, so it is refused before anything is written.
  final maxTip = maxTipFor(summary.total);
  if (tip > maxTip) {
    return Future.error(TipTooLargeException(maxTip));
  }
  // Payment lines are checked before anything is written. A split sale must
  // add up to the total; a single-method sale gets one line for the total.
  final lines =
      payments ?? [PaymentLine(method: paymentMethod, amount: summary.total)];
  final linesError = checkPaymentLines(lines, summary.total);
  if (linesError != null) {
    return Future.error(ArgumentError(linesError));
  }
  // The order's own method: the one method, or 'split' when several paid it.
  final orderMethod = summaryMethod(lines);
  if (indonesiaOnly &&
      (cart.isEmpty ||
          (lines.any((l) => l.method == 'cash') &&
              (!tenderedAmount.isFinite ||
                  roundMoney(tenderedAmount) <
                      roundMoney(summary.total + tip))))) {
    return Future.error(
        SaleChanged('Periksa jumlah barang dan uang yang diterima.'));
  }
  return db.transaction(() async {
    if (indonesiaOnly &&
        saleKey != null &&
        await db.auditDao
            .hasSaleKey(saleKey, DateTime.fromMillisecondsSinceEpoch(0))) {
      throw SaleChanged(
          'Pesanan ini sudah dibayar. Periksa riwayat penjualan.');
    }
    final code = session.voucherCode;
    if (session.voucherDiscount > 0) {
      if (code == null) throw VoucherChanged('Pilih ulang voucher.');
      final check = await VoucherService(db)
          .discountFor(code, summary.subtotal, now: now);
      if (check.problem != null) throw VoucherChanged(check.problem!);
      final manual = CartCalculator.orderDiscountFor(
          subtotal: summary.subtotal,
          discount: session.orderDiscount,
          isPercent: session.orderDiscountIsPercent);
      if (check.discount != roundMoney(session.voucherDiscount) ||
          roundMoney(summary.orderDiscount - manual) != check.discount) {
        throw VoucherChanged(
            'Jumlah berubah. Pilih ulang voucher atau kurangi diskon manual.');
      }
    }
    // Read once: needed for the cost snapshot and again for stock below.
    final products = <int, Product?>{};
    for (final item in cart) {
      final current = products[item.productId] ??=
          await db.productsDao.getById(item.productId);
      if (indonesiaOnly &&
          (current == null ||
              !current.isActive ||
              current.isHiddenInPos ||
              item.quantity <= 0 ||
              item.mainUnitQty <= 0)) {
        throw SaleChanged(
            '${item.name} tidak tersedia. Periksa isi keranjang.');
      }
    }
    // Reserve prepared portions in the same order as the deductions.
    // Different notes, units and bundles may draw on the same stock.
    final remaining = <int, int>{};
    Future<double?> costFor(Product? product, int units) async {
      if (product == null || units <= 0) return null;
      if (!indonesiaOnly || !trackStock) return _unitCostNow(db, product);
      if (product.isComposite) {
        final components = await db.productsDao.getComponents(product.id);
        var total = 0.0;
        var known = components.isNotEmpty;
        for (final component in components) {
          final part =
              await db.productsDao.getById(component.componentProductId);
          if (part == null || part.isComposite) {
            throw SaleChanged('Periksa komponen paket.');
          }
          final cost = await costFor(part, component.quantity * units);
          if (cost == null) {
            known = false;
          } else {
            total += component.quantity * cost;
          }
        }
        return known ? total : null;
      }
      final n = remaining[product.id] ??= (await preparedUnits(db, product.id))
          .clamp(0, product.stockQuantity < 0 ? 0 : product.stockQuantity);
      if (n == 0) return _unitCostNow(db, product);
      final consumed = n.clamp(0, units);
      remaining[product.id] = n - consumed;
      final made = await preparedCost(db, product.id);
      if (made == null || consumed == units) return made;
      final fresh = await _unitCostNow(db, product);
      return fresh == null
          ? null
          : (made * consumed + fresh * (units - consumed)) / units;
    }

    final unitCosts = <double?>[
      for (final item in cart)
        await costFor(products[item.productId], item.mainUnitQty)
    ];
    // Tax is an invoice-level figure, so a line has no tax of its own —
    // each taxable line stores its share, and the shares sum to the total.
    // The calculator splits each rate over the lines that carry it; a
    // summary built without lines (older callers) falls back to one split.
    final lineTax = summary.lineTaxes.length == cart.length
        ? summary.lineTaxes
        : prorateMoney(
            summary.taxEnabled ? summary.taxAmount : 0,
            [for (final item in cart) item.isTaxable ? item.lineSubtotal : 0.0],
          );

    // Gap-free: computed inside the transaction, never reused (voids keep it).
    final invoiceNo = await db.ordersDao.nextInvoiceNo(prefix: invoicePrefix);
    final id = await db.ordersDao.insertOrder(
      OrdersCompanion.insert(
        invoiceNo: Value(invoiceNo),
        invoicePrefix: Value(invoicePrefix),
        // Every movement below is logged with this order's id.
        stockLinked: const Value(1),
        subtotal: summary.subtotal,
        taxTotal: Value(summary.taxAmount),
        discountTotal: Value(summary.orderDiscount),
        discountValue: Value(session.orderDiscount),
        discountIsPercent: Value(session.orderDiscountIsPercent),
        total: summary.total,
        tipAmount: Value(tip),
        paymentMethod: orderMethod,
        serviceMode: Value(serviceMode),
        // Cash tendered and change are kept for any sale with a cash line.
        // In a split sale the change is given on the cash line only.
        tenderedAmount: lines.any((l) => l.method == 'cash')
            ? Value(tenderedAmount)
            : const Value.absent(),
        changeAmount: lines.any((l) => l.method == 'cash')
            ? Value(roundMoney((tenderedAmount - summary.total - tip)
                .clamp(0, double.infinity)))
            : const Value.absent(),
        customerId: session.customerId != null
            ? Value(session.customerId!)
            : const Value.absent(),
        tableId: session.tableId != null
            ? Value(session.tableId!)
            : const Value.absent(),
        createdAt: at,
        updatedAt: at,
        // The summary's figure, not the session's: it is what the discount
        // was actually computed from (capped by balance and order total).
        pointsRedeemed: Value(summary.pointsRedeemed),
        loyaltyDiscount: Value(summary.loyaltyDiscount),
        // Points go to a customer; a walk-in sale earns none, so none are
        // recorded against it.
        pointsEarned:
            Value(session.customerId != null ? summary.pointsToEarn : 0),
      ),
    );

    // A voucher used on this sale (BLP-23): one redemption row, inside the
    // same transaction, so the use limit can never be counted wrong.
    if (session.voucherCode != null && session.voucherDiscount > 0) {
      final voucher = await VoucherService(db).byCode(session.voucherCode!);
      if (voucher == null) throw VoucherChanged('Pilih ulang voucher.');
      await db.vouchersDao.insertRedemption(VoucherRedemptionsCompanion.insert(
        voucherId: voucher.id,
        orderId: id,
        discount: roundMoney(session.voucherDiscount),
        createdAt: at,
      ));
    }

    // Replaces the default line insertOrder wrote, so the sale keeps exactly
    // the lines it was paid with (one for a single method, several for split).
    await db.ordersDao.replacePayments(id, [
      for (final line in lines)
        OrderPaymentsCompanion.insert(
          orderId: id,
          method: line.method,
          amount: roundMoney(line.amount),
          createdAt: at,
        ),
    ]);

    await db.ordersDao.insertItems([
      for (final (index, item) in cart.indexed)
        OrderItemsCompanion.insert(
          orderId: id,
          productId: item.productId,
          // Suffix the sold unit so receipts and history read naturally
          // ("Eggs (dozen)"); the raw label/conversion are snapshot too.
          productName: item.isSecondaryUnit
              ? '${item.copyWith(itemNote: '').displayName} (${item.unitLabel})'
              : item.copyWith(itemNote: '').displayName,
          unitPrice: item.unitPrice,
          quantity: item.quantity,
          unitLabel: Value(item.unitLabel),
          unitsPerQty: Value(item.unitsPerQty),
          discount: Value(item.lineDiscount),
          taxAmount: Value(lineTax[index]),
          // The included-tax part of that share (D5): what came with the
          // price, so the ex-VAT report never takes added-on tax off a
          // line that had none.
          inclusiveTax: Value(summary.lineInclusiveTaxes.length == cart.length
              ? summary.lineInclusiveTaxes[index]
              : 0.0),
          lineTotal: item.lineSubtotal,
          // What a main unit cost today — the product's price may change
          // tomorrow, the profit on this sale must not.
          unitCost: Value(unitCosts[index]),
          modifierSnapshot: Value(encodeCartModifiers(item.modifiers)),
          itemNote: Value(item.itemNote),
        ),
    ]);

    if (summary.taxEnabled && summary.taxLines.isNotEmpty) {
      await db.ordersDao.insertTaxLines([
        for (final line in summary.taxLines)
          if (line.amount > 0)
            OrderTaxesCompanion.insert(
              orderId: id,
              taxRateId: line.taxRateId,
              taxRateName: line.name,
              taxRatePercent: line.rate,
              taxableAmount: line.taxableAmount,
              taxAmount: line.amount,
              isInclusive: Value(line.isInclusive),
            ),
      ]);
    }

    // The adjustment log records what actually left the shelf: nothing for
    // untracked products, and never more than was in stock.
    Future<void> deduct(int productId, int units, String note) async {
      if (indonesiaOnly) {
        // Read again after earlier lines, including units shared by bundles.
        final live = await db.productsDao.getById(productId);
        if (live == null ||
            !live.isActive ||
            units <= 0 ||
            live.isOutOfStock ||
            (live.stockQuantity != 0 && live.stockQuantity < units)) {
          throw SaleChanged(
              'Stok ${live?.name ?? "produk"} tidak cukup. Periksa jumlah pesanan.');
        }
      }
      final taken = await db.productsDao.deductStock(productId, units);
      if (taken == 0) return;
      await db.inventoryDao.logAdjustment(
        StockAdjustmentsCompanion.insert(
          productId: productId,
          delta: -taken,
          reasonCode: 'sale',
          notes: Value(note),
          orderId: Value(id),
          createdAt: at,
        ),
      );
    }

    // Stock tracking off: nothing is deducted (the shop recounts when it
    // turns tracking back on — see the Features screen).
    Future<void> consume(Product product, int mainUnits, String label) async {
      final recipe = await db.ingredientsDao.recipeFor(product.id);
      final prepared =
          await usePrepared(db, audit, product, mainUnits, id, now);
      for (final line in recipe) {
        final need = line.quantity * (mainUnits - prepared);
        final took =
            await db.ingredientsDao.takeIngredient(line.ingredientId, need);
        if (indonesiaOnly &&
            (need - took > 1e-9 || !need.isFinite || need < 0)) {
          throw SaleChanged(
              'Bahan untuk $label tidak cukup. Periksa bahan dan resep.');
        }
        if (took > 0) {
          await audit.log(
              entityType: 'ingredient',
              entityId: line.ingredientId,
              action: 'use',
              newValue: {'taken': took, 'order_id': id},
              metadata: {'note': 'Order #$invoiceNo (via $label)'},
              at: now);
        }
      }
    }

    for (final item in trackStock ? cart : const <CartItem>[]) {
      final product = products[item.productId];
      // Stock is tracked in main units — a secondary-unit line deducts
      // quantity × conversion (e.g. 2 dozen → 24 pcs).
      final mainUnits = item.mainUnitQty;
      if (product != null && product.isComposite) {
        final components = await db.productsDao.getComponents(item.productId);
        if (indonesiaOnly && (components.isEmpty || product.isOutOfStock)) {
          throw SaleChanged('Periksa ketersediaan paket ${item.name}.');
        }
        for (final comp in components) {
          final part = await db.productsDao.getById(comp.componentProductId);
          if (indonesiaOnly &&
              (part == null || !part.isActive || part.isComposite)) {
            throw SaleChanged('Komponen paket ${item.name} tidak tersedia.');
          }
          if (part != null && !part.isComposite) {
            await consume(part, comp.quantity * mainUnits, item.name);
          }
          await deduct(comp.componentProductId, comp.quantity * mainUnits,
              'Order #$invoiceNo (via ${item.name})');
        }
      } else {
        await deduct(item.productId, mainUnits, 'Order #$invoiceNo');
      }
      if (product != null && !product.isComposite) {
        await consume(product, mainUnits, item.name);
      }
    }

    if (session.customerId != null) {
      if (summary.pointsRedeemed > 0) {
        await db.customersDao
            .redeemLoyaltyPoints(session.customerId!, summary.pointsRedeemed);
      }
      if (summary.pointsToEarn > 0) {
        await db.customersDao
            .addLoyaltyPoints(session.customerId!, summary.pointsToEarn);
      }
    }

    await audit.orderPlaced(
      id,
      total: summary.total,
      paymentMethod: orderMethod,
      tip: tip,
      saleKey: saleKey,
      at: now,
    );

    return id;
  });
}

/// What one main unit of [product] costs the shop right now, or null when
/// that is not known: no purchase price, or — for a composite, which costs
/// the sum of its components — a component without one. Null rather than a
/// partial figure, so reports can say "no cost recorded" instead of quietly
/// overstating the profit.
Future<double?> _unitCostNow(AppDatabase db, Product? product) async {
  if (product == null) return null;
  if (!product.isComposite) {
    if (product.purchasePrice > 0) return product.purchasePrice;
    final recipe = await db.ingredientsDao.recipeFor(product.id);
    if (recipe.isEmpty) return null;
    double cost = 0;
    for (final line in recipe) {
      final ingredient =
          await db.ingredientsDao.getIngredient(line.ingredientId);
      if (ingredient == null || ingredient.costPerUnit <= 0) return null;
      cost += ingredient.costPerUnit * line.quantity;
    }
    return roundMoney(cost);
  }
  final components = await db.productsDao.getComponents(product.id);
  if (components.isEmpty) return null;
  var cost = 0.0;
  for (final comp in components) {
    final part = await db.productsDao.getById(comp.componentProductId);
    if (part == null || part.isComposite) return null;
    final unit = await _unitCostNow(db, part);
    if (unit == null) return null;
    cost += comp.quantity * unit;
  }
  return roundMoney(cost);
}

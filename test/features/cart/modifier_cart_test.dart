import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/services/audit_service.dart';
import 'package:pos_app/features/cart/data/place_order.dart';
import 'package:pos_app/features/cart/domain/cart_calculator.dart';
import 'package:pos_app/features/cart/domain/cart_item.dart';
import 'package:pos_app/features/cart/domain/held_order.dart';
import 'package:pos_app/features/cart/presentation/providers/cart_notifier.dart';
import 'package:pos_app/features/products/domain/products_provider.dart';

import '../../_support/features.dart';
import '../../_support/test_db.dart';

void main() {
  CartModifier telur() => const CartModifier(
        id: 11,
        name: 'Telur',
        priceDelta: 3000,
        groupName: 'Topping',
      );

  CartModifier bakso() => const CartModifier(
        id: 12,
        name: 'Bakso tambahan',
        priceDelta: 5000,
        groupName: 'Topping',
      );

  Product product({int id = 1, double price = 20000}) => Product(
        id: id,
        sku: 'BS-$id',
        name: 'Bakso Urat',
        price: price,
        purchasePrice: 0,
        unit: 'pcs',
        secondaryUnit: null,
        conversionRate: 1,
        stockQuantity: 100,
        isTaxable: true,
        isComposite: false,
        isHiddenInPos: false,
        isOutOfStock: false,
        isActive: true,
        barcode: '',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );

  group('modifier-aware cart lines', () {
    late ProviderContainer c;
    setUp(() {
      c = ProviderContainer(overrides: [
        allFeaturesOn,
        productsStreamProvider
            .overrideWith((ref) => Stream.value(const <Product>[])),
      ]);
    });
    tearDown(() => c.dispose());
    CartNotifier n() => c.read(cartProvider.notifier);
    List<CartItem> cart() => c.read(cartProvider);

    test('the same product with different toppings stays two lines', () {
      final p = product();
      n().addProduct(p);
      n().addProduct(p, modifiers: [telur()]);
      n().addProduct(p, modifiers: [telur()]);
      n().addProduct(p, modifiers: [telur(), bakso()]);

      expect(cart(), hasLength(3));
      expect(cart().map((i) => i.quantity), [1, 2, 1]);
      expect(cart()[1].unitPrice, 23000);
      expect(cart()[2].unitPrice, 28000);
      expect(cart()[2].displayName, 'Bakso Urat, Telur, Bakso tambahan');
    });

    test('changing qty or deleting one topping line leaves the others', () {
      final p = product();
      n().addProduct(p, modifiers: [telur()]);
      n().addProduct(p, modifiers: [bakso()]);

      n().setQuantity(p.id, 3, modifiers: [telur()]);
      expect(cart().map((i) => i.quantity), [3, 1]);
      expect(cart().first.modifiers.single.name, 'Telur');

      n().remove(p.id, modifiers: [bakso()]);
      expect(cart(), hasLength(1));
      expect(cart().single.modifiers.single.name, 'Telur');
    });

    test('held ticket JSON round-trips the chosen topping names', () {
      final line = CartItem(
        productId: 7,
        name: 'Bakso Urat',
        unitPrice: 23000,
        quantity: 2,
        isTaxable: true,
        modifiers: [telur()],
        modifierSnapshot: encodeCartModifiers([telur()]),
      );
      final ticket = HeldOrder(
        id: 't1',
        ticketNumber: '#0001',
        label: 'T',
        createdAt: DateTime(2026),
        items: [line],
      );
      final revived = HeldOrder.fromJson(ticket.toJson()).items.single;
      expect(revived.modifiers.single.name, 'Telur');
      expect(revived.modifierSnapshot, contains('Telur'));
      expect(revived.displayName, 'Bakso Urat, Telur');
    });

    test('old held JSON without modifiers loads as a plain line', () {
      final ticket = HeldOrder(
        id: 't2',
        ticketNumber: '#0002',
        label: 'T',
        createdAt: DateTime(2026),
        items: [
          CartItem(
            productId: 1,
            name: 'Bakso',
            unitPrice: 20000,
            quantity: 1,
            isTaxable: true,
          ),
        ],
      );
      final json = ticket.toJson();
      final items = (json['items'] as List).cast<Map<String, dynamic>>();
      items.single.remove('modifiers');
      items.single.remove('modifierSnapshot');
      final old = HeldOrder.fromJson(json).items.single;
      expect(old.modifiers, isEmpty);
      expect(old.modifierSnapshot, '');
    });

    test('subtotal uses the price including selected topping deltas', () {
      final line = CartItem(
        productId: 1,
        name: 'Bakso Urat',
        unitPrice: 23000,
        quantity: 2,
        isTaxable: false,
        modifiers: [telur()],
      );
      final total = CartCalculator.compute(
        items: [line],
        session: CartSession(
          ticketNumber: '#1',
          openedAt: DateTime(2026),
          taxEnabled: false,
        ),
        selectedRates: const [],
      );
      expect(total.subtotal, 46000);
      expect(total.total, 46000);
    });
  });

  test(
      'placeOrder snapshots modifier names and keeps the line visible afterward',
      () async {
    final db = openInMemoryDatabase();
    addTearDown(db.close);
    final audit = AuditService(db);
    final id = await db.productsDao.upsert(ProductsCompanion.insert(
      sku: 'BS-MOD',
      name: 'Bakso Urat',
      price: 20000,
      stockQuantity: const Value(10),
    ));
    final line = CartItem(
      productId: id,
      name: 'Bakso Urat',
      unitPrice: 23000,
      quantity: 1,
      isTaxable: false,
      modifiers: [telur()],
      modifierSnapshot: encodeCartModifiers([telur()]),
    );
    const summary = CartSummary(
      subtotal: 23000,
      orderDiscount: 0,
      loyaltyDiscount: 0,
      taxLines: [],
      taxAmount: 0,
      total: 23000,
      taxEnabled: false,
      pointsToEarn: 0,
    );
    final orderId = await placeOrder(
      db,
      audit,
      cart: [line],
      summary: summary,
      session: CartSession(
        ticketNumber: '#0003',
        openedAt: DateTime(2026),
        taxEnabled: false,
      ),
      paymentMethod: 'cash',
      tenderedAmount: 23000,
      trackStock: false,
    );
    final item = (await db.ordersDao.getItems(orderId)).single;
    expect(item.productName, 'Bakso Urat, Telur');
    expect(item.unitPrice, 23000);
    expect(item.modifierSnapshot, contains('Telur'));
    expect(decodeCartModifiers(item.modifierSnapshot).single.priceDelta, 3000);
  });
}

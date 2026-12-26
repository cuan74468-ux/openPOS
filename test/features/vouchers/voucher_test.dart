import 'package:flutter_test/flutter_test.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/services/audit_service.dart';
import 'package:pos_app/features/cart/data/place_order.dart';
import 'package:pos_app/features/cart/domain/cart_calculator.dart';
import 'package:pos_app/features/cart/domain/cart_item.dart';
import 'package:pos_app/features/cart/domain/cart_session.dart';
import 'package:pos_app/features/vouchers/domain/voucher_service.dart';

import '../../_support/sales.dart';
import '../../_support/test_db.dart';

/// BLP-23: vouchers. A code either works (and takes the right money off) or
/// says plainly why it does not.
void main() {
  late AppDatabase db;
  late AuditService audit;
  late VoucherService svc;
  late int productId;

  setUp(() async {
    db = openInMemoryDatabase();
    audit = AuditService(db);
    svc = VoucherService(db);
    productId = await seedProduct(db, sku: 'TEA', stock: 100, price: 10000);
  });
  tearDown(() => db.close());

  group('rules', () {
    test('a percent voucher takes a percentage of the sale', () async {
      await svc.add(code: 'hemat10', kind: 'percent', value: 10);
      final r = await svc.discountFor('HEMAT10', 50000);
      expect(r.problem, isNull);
      expect(r.discount, 5000);
    });

    test('an amount voucher takes a flat amount', () async {
      await svc.add(code: 'POTONG5000', kind: 'amount', value: 5000);
      expect((await svc.discountFor('POTONG5000', 50000)).discount, 5000);
    });

    test('the discount never exceeds the sale', () async {
      await svc.add(code: 'BUY40K', kind: 'amount', value: 40000);
      expect((await svc.discountFor('BUY40K', 20000)).discount, 20000);
    });

    test('an unknown code says so', () async {
      expect((await svc.discountFor('TIDAKADA', 50000)).problem,
          contains('tidak ditemukan'));
    });

    test('a minimum spend must be met', () async {
      await svc.add(code: 'MIN50', kind: 'amount', value: 5000, minSpend: 50000);
      expect((await svc.discountFor('MIN50', 40000)).problem,
          contains('Minimal'));
      expect((await svc.discountFor('MIN50', 50000)).problem, isNull);
    });

    test('an inactive voucher cannot be used', () async {
      final id = await svc.add(code: 'OFF', kind: 'amount', value: 1000);
      await svc.setActive(id, false);
      expect((await svc.discountFor('OFF', 50000)).problem, contains('tidak aktif'));
    });

    test('dates: not yet valid, and expired', () async {
      await svc.add(
          code: 'NANTI',
          kind: 'amount',
          value: 1000,
          validFrom: DateTime(2027, 1, 1));
      expect(
          (await svc.discountFor('NANTI', 50000, now: DateTime(2026, 12, 24)))
              .problem,
          contains('belum berlaku'));
      await svc.add(
          code: 'LAMA',
          kind: 'amount',
          value: 1000,
          validUntil: DateTime(2026, 1, 1));
      expect(
          (await svc.discountFor('LAMA', 50000, now: DateTime(2026, 12, 24)))
              .problem,
          contains('kedaluwarsa'));
    });

    test('a voucher is refused once its uses run out', () async {
      final id = await svc.add(
          code: 'SEKALI', kind: 'amount', value: 1000, maxUses: 1);
      expect(await svc.usesOf(id), 0);
      // One sale uses it.
      final cart = [
        CartItem(productId: productId, name: 'Tea', unitPrice: 10000, quantity: 1, isTaxable: false)
      ];
      final session = CartSession(
        ticketNumber: 'T-1',
        openedAt: DateTime(2026, 12, 24),
        taxEnabled: false,
        voucherCode: 'SEKALI',
        voucherDiscount: 1000,
      );
      await placeOrder(db, audit,
          cart: cart,
          summary: CartCalculator.compute(
              items: cart, session: session, selectedRates: const []),
          session: session,
          paymentMethod: 'cash',
          tenderedAmount: 0);
      expect(await svc.usesOf(id), 1);
      await expectLater(placeOrder(db,audit,cart:cart,session:session,paymentMethod:'cash',
        tenderedAmount:9000,summary:CartCalculator.compute(items:cart,session:session,selectedRates:const [])),throwsStateError);
      expect(await svc.usesOf(id),1);
      expect(await db.select(db.orders).get(),hasLength(1));
      expect((await svc.discountFor('SEKALI', 50000)).problem,
          contains('Batas pakai'));
    });

    test('a bad voucher spec is refused when adding', () {
      expect(() => svc.add(code: '', kind: 'amount', value: 1), throwsArgumentError);
      expect(() => svc.add(code: 'X', kind: 'percent', value: 150),
          throwsArgumentError);
      expect(() => svc.add(code: 'X', kind: 'amount', value: 0),
          throwsArgumentError);
      expect(() => svc.add(code: 'X', kind: 'aneh', value: 1), throwsArgumentError);
    });
  });

  group('the cart applies it', () {
    test('the calculator takes the voucher off the sale', () {
      final cart = [
        CartItem(productId: productId, name: 'Tea', unitPrice: 10000, quantity: 2, isTaxable: false)
      ];
      final session = CartSession(
        ticketNumber: 'T-1',
        openedAt: DateTime(2026, 12, 24),
        taxEnabled: false,
        voucherCode: 'HEMAT10',
        voucherDiscount: 2000,
      );
      final s = CartCalculator.compute(
          items: cart, session: session, selectedRates: const []);
      expect(s.orderDiscount, 2000);
      expect(s.total, 18000);
    });

    test('a voucher never drives the total below zero', () {
      final cart = [
        CartItem(productId: productId, name: 'Tea', unitPrice: 10000, quantity: 1, isTaxable: false)
      ];
      final session = CartSession(
        ticketNumber: 'T-1',
        openedAt: DateTime(2026, 12, 24),
        taxEnabled: false,
        orderDiscount: 4000,
        voucherCode: 'BESAR',
        voucherDiscount: 9000,
      );
      final s = CartCalculator.compute(
          items: cart, session: session, selectedRates: const []);
      expect(s.total, 0);
      expect(s.orderDiscount, 10000);
    });
  });
}

import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter_test/flutter_test.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/services/audit_service.dart';
import 'package:pos_app/features/cart/data/place_order.dart';
import 'package:pos_app/features/cart/domain/cart_calculator.dart';
import 'package:pos_app/features/cart/domain/cart_item.dart';
import 'package:pos_app/features/cart/domain/cart_session.dart';
import 'package:pos_app/features/cart/domain/cart_summary.dart';
import 'package:pos_app/features/cart/domain/split_payment.dart';

import '../../_support/test_db.dart';

void main() {
  group('aturan pembayaran terpisah', () {
    test('satu metode untuk seluruh total lolos', () {
      expect(
          checkPaymentLines(
              const [PaymentLine(method: 'cash', amount: 20000)], 20000),
          isNull);
    });

    test('dua metode yang pas dengan total lolos', () {
      expect(
          checkPaymentLines(const [
            PaymentLine(method: 'cash', amount: 15000),
            PaymentLine(method: 'qris', amount: 5000),
          ], 20000),
          isNull);
    });

    test('jumlah kurang dari total ditolak', () {
      expect(
          checkPaymentLines(const [
            PaymentLine(method: 'cash', amount: 15000),
          ], 20000),
          isNotNull);
    });

    test('jumlah lebih dari total ditolak', () {
      expect(
          checkPaymentLines(const [
            PaymentLine(method: 'cash', amount: 25000),
          ], 20000),
          isNotNull);
    });

    test('selisih setengah sen masih dianggap pas', () {
      expect(
          checkPaymentLines(const [
            PaymentLine(method: 'cash', amount: 19999.996),
          ], 20000),
          isNull);
    });

    test('total nol dibayar penuh dengan poin lolos (satu baris nol)', () {
      expect(
          checkPaymentLines(const [
            PaymentLine(method: 'cash', amount: 0),
          ], 0),
          isNull);
    });

    test('dalam split, nominal nol atau negatif ditolak', () {
      expect(
          checkPaymentLines(const [
            PaymentLine(method: 'cash', amount: 20000),
            PaymentLine(method: 'qris', amount: 0),
          ], 20000),
          isNotNull);
      expect(
          checkPaymentLines(const [
            PaymentLine(method: 'cash', amount: 30000),
            PaymentLine(method: 'qris', amount: -10000),
          ], 20000),
          isNotNull);
    });

    test('satu baris dengan nominal negatif ditolak', () {
      expect(
          checkPaymentLines(const [
            PaymentLine(method: 'cash', amount: -5000),
          ], 0),
          isNotNull);
    });

    test('metode tidak dikenal ditolak', () {
      expect(
          checkPaymentLines(const [
            PaymentLine(method: 'pulsa', amount: 20000),
          ], 20000),
          isNotNull);
    });

    test('daftar kosong ditolak', () {
      expect(checkPaymentLines(const [], 20000), isNotNull);
    });

    test('ringkasan: satu metode tetap metodenya, lebih dari satu jadi split',
        () {
      expect(
          summaryMethod(const [PaymentLine(method: 'qris', amount: 5000)]),
          'qris');
      expect(
          summaryMethod(const [
            PaymentLine(method: 'cash', amount: 1000),
            PaymentLine(method: 'qris', amount: 4000),
          ]),
          'split');
    });
  });

  group('placeOrder dengan split payment', () {
    late AppDatabase db;
    late AuditService audit;

    setUp(() {
      db = openInMemoryDatabase();
      audit = AuditService(db);
    });
    tearDown(() async => db.close());

    CartItem item(double price, int qty) => CartItem(
          productId: 1,
          name: 'Bakso Urat',
          unitPrice: price,
          quantity: qty,
          isTaxable: false,
        );

    Future<void> seedProduct() async {
      await db.customStatement(
          "INSERT INTO products (id, sku, name, price, purchase_price, unit, "
          "conversion_rate, stock_quantity, is_taxable, is_composite, "
          "is_hidden_in_pos, is_out_of_stock, is_active, created_at, updated_at) "
          "VALUES (1, 'BS-1', 'Bakso Urat', 20000, 0, 'pcs', 1, 100, 1, 0, 0, 0, 1, 0, 0)");
    }

    final session = CartSession(
      ticketNumber: 'T-1',
      openedAt: DateTime(2026, 12, 23),
      taxEnabled: false,
    );

    CartSummary summaryFor(List<CartItem> cart) => CartCalculator.compute(
          items: cart,
          session: session,
          selectedRates: const [],
        );

    test('penjualan split dicatat sebagai beberapa baris pembayaran', () async {
      await seedProduct();
      final cart = [item(20000, 1)];
      final id = await placeOrder(
        db,
        audit,
        cart: cart,
        summary: summaryFor(cart),
        session: session,
        paymentMethod: 'split',
        tenderedAmount: 15000,
        payments: const [
          PaymentLine(method: 'cash', amount: 15000),
          PaymentLine(method: 'qris', amount: 5000),
        ],
      );
      final order = await (db.select(db.orders)..where((o) => o.id.equals(id)))
          .getSingle();
      expect(order.paymentMethod, 'split');
      expect(order.total, 20000);
      final lines = await (db.select(db.orderPayments)
            ..where((p) => p.orderId.equals(id))
            ..orderBy([(p) => OrderingTerm.asc(p.id)]))
          .get();
      expect(lines.map((l) => (l.method, l.amount)).toList(),
          [('cash', 15000.0), ('qris', 5000.0)]);
    });

    test('pembayaran yang tidak pas ditolak dan tidak menulis apa pun',
        () async {
      await seedProduct();
      final cart = [item(20000, 1)];
      await expectLater(
        placeOrder(
          db,
          audit,
          cart: cart,
          summary: summaryFor(cart),
          session: session,
          paymentMethod: 'split',
          tenderedAmount: 10000,
          payments: const [
            PaymentLine(method: 'cash', amount: 10000),
          ],
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(await db.select(db.orders).get(), isEmpty);
      expect(await db.select(db.orderPayments).get(), isEmpty);
    });

    test('penjualan satu metode tanpa daftar tetap punya satu baris', () async {
      await seedProduct();
      final cart = [item(20000, 1)];
      final id = await placeOrder(
        db,
        audit,
        cart: cart,
        summary: summaryFor(cart),
        session: session,
        paymentMethod: 'qris',
        tenderedAmount: 0,
      );
      final lines = await (db.select(db.orderPayments)
            ..where((p) => p.orderId.equals(id)))
          .get();
      expect(lines, hasLength(1));
      expect(lines.single.method, 'qris');
      expect(lines.single.amount, 20000);
    });

    test('mode layanan tersimpan di order dan tidak mengubah stok', () async {
      await seedProduct();
      final cart = [item(20000, 1)];
      final id = await placeOrder(
        db,
        audit,
        cart: cart,
        summary: summaryFor(cart),
        session: session,
        paymentMethod: 'cash',
        tenderedAmount: 20000,
        serviceMode: 'bungkus',
      );
      final order = await (db.select(db.orders)..where((o) => o.id.equals(id)))
          .getSingle();
      expect(order.serviceMode, 'bungkus');
      final product = await (db.select(db.products)
            ..where((p) => p.id.equals(1)))
          .getSingle();
      expect(product.stockQuantity, 99);
    });
  });
}

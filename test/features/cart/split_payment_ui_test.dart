import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/providers/audit_service_provider.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/core/services/audit_service.dart';
import 'package:pos_app/features/cart/domain/cart_item.dart';
import 'package:pos_app/features/cart/presentation/payment_screen.dart';
import 'package:pos_app/features/cart/presentation/providers/cart_notifier.dart';
import 'package:pos_app/features/cart/presentation/providers/held_orders_notifier.dart';

import '../../_support/sales.dart';
import '../../_support/test_db.dart';

/// BLP-14: the split payment screen. Two lines (cash + QRIS) must add up to
/// the sale before the sale can be placed; a wrong sum is refused, and a
/// right one is saved with one payment row per method.
void main() {
  late Directory tmp;
  late Box<dynamic> heldBox;
  late Box<dynamic> settingsBox;
  late AppDatabase db;
  late int productId;
  late ProviderContainer c;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('pos_split_');
    Hive.init(tmp.path);
    heldBox = await Hive.openBox<dynamic>('held_orders', bytes: Uint8List(0));
    settingsBox = await Hive.openBox<dynamic>('settings', bytes: Uint8List(0));
    db = openInMemoryDatabase();
    productId = await seedProduct(db, sku: 'TEA', stock: 0, price: 10);
    c = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      auditServiceProvider.overrideWithValue(AuditService(db)),
      settingsBoxProvider.overrideWithValue(settingsBox),
      heldOrdersBoxProvider.overrideWithValue(heldBox),
    ]);
  });

  tearDown(() async {
    c.dispose();
    await db.close();
    await Hive.close();
    await tmp.delete(recursive: true);
  });

  void addToCart({required double price, int qty = 1}) =>
      c.read(cartProvider.notifier).restoreItem(CartItem(
          productId: productId,
          name: 'Tea',
          unitPrice: price,
          quantity: qty,
          isTaxable: false));

  Widget app() {
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, __) => const PaymentScreen()),
        GoRoute(
            path: '/receipt/:id',
            builder: (_, s) => Text('receipt ${s.pathParameters['id']}')),
      ],
    );
    return UncontrolledProviderScope(
      container: c,
      child: MaterialApp.router(routerConfig: router),
    );
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('split: the two parts must add up, a wrong sum is refused',
      (tester) async {
    addToCart(price: 20);
    await tester.pumpWidget(app());
    await tester.pump();

    // Choose Split: the two default rows (cash + qris) appear.
    await tester.tap(find.text('Split'));
    await tester.pump();
    expect(find.byKey(const ValueKey('split-method-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('split-amount-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('split-amount-1')), findsOneWidget);

    // 5 + 5 is not the 20 sale: refused, nothing saved.
    await tester.enterText(find.byKey(const ValueKey('split-amount-0')), '5');
    await tester.enterText(find.byKey(const ValueKey('split-amount-1')), '5');
    await tester.pump();
    await tester.tap(find.textContaining('Confirm & Charge'));
    await settle(tester);
    expect(c.read(cartProvider), isNotEmpty, reason: 'the cart is still here');
    final none = await tester.runAsync(() => db.select(db.orders).get());
    expect(none, isEmpty);

    // 15 + 5 is the sale: placed, with one payment row per method.
    await tester.enterText(
        find.byKey(const ValueKey('split-amount-0')), '15');
    await tester.enterText(find.byKey(const ValueKey('split-amount-1')), '5');
    await tester.pump();
    await tester.tap(find.textContaining('Confirm & Charge'));
    await settle(tester);

    final order =
        (await tester.runAsync(() => db.select(db.orders).getSingle()))!;
    expect(order.paymentMethod, 'split');
    expect(order.total, 20);
    final lines = (await tester.runAsync(() => db.select(db.orderPayments).get()))!;
    expect(lines.map((l) => (l.method, l.amount)).toList(),
        [('cash', 15.0), ('qris', 5.0)]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('split chip is offered beside the single methods',
      (tester) async {
    addToCart(price: 20);
    await tester.pumpWidget(app());
    await tester.pump();
    expect(find.text('Split'), findsOneWidget);
    // Not split: no split rows are drawn.
    expect(find.byKey(const ValueKey('split-amount-0')), findsNothing);
  });
}

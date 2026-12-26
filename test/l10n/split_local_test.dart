import 'package:pos_app/l10n/pos_locale.dart';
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

import '../_support/sales.dart';
import '../_support/test_db.dart';

/// BLP-14: the split payment screen. Two lines (cash + QRIS) must add up to
/// the sale before the sale can be placed; a wrong sum is refused, and a
/// right one is saved with one payment row per method.
void main() {
  if (!indonesiaOnly) return;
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

  testWidgets('Gabungan dengan kembalian dan konfirmasi ulang', (tester) async {
    addToCart(price: 50000);
    await tester.pumpWidget(app());
    await settle(tester);
    Future<void> tap(Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await settle(tester);
    }

    await tap(find.text('Gabungan'));
    final cash = find.byKey(const ValueKey('split-amount-0'));
    final qris = find.byKey(const ValueKey('split-amount-1'));
    final check = find.byKey(const ValueKey('konfirmasi-gabungan'));
    await tester.enterText(qris, '30000');
    await tester.pump();
    await tap(find.byKey(const ValueKey('split-cash-quick-50000')));
    expect(tester.widget<TextField>(cash).controller!.text, '20000');
    expect(find.textContaining('Kembalian tunai'), findsOneWidget);
    await tap(check);
    expect(tester.widget<CheckboxListTile>(check).value, isTrue);
    await tester.enterText(qris, '25000');
    await tester.pump();
    await tap(find.byKey(const ValueKey('split-cash-exact')));
    expect(tester.widget<CheckboxListTile>(check).value, isFalse);
    await tap(check);
    await tap(find.textContaining('Terima  '));
    final payments =
        await tester.runAsync(() => db.select(db.orderPayments).get());
    expect(payments!.map((p) => p.amount), [25000, 25000]);
  });
}

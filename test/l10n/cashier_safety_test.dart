import 'package:pos_app/core/utils/rupiah_input.dart';
import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:pos_app/features/cart/presentation/widgets/barcode_scan_dialog.dart';
import 'package:drift/drift.dart' show Value;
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

  testWidgets('A16 nominal bertahap di layar pembayaran', (tester) async {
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

    String value() => tester.widget<TextField>(cash).controller!.text;
    await tester.enterText(cash, '');
    for (final ch in '1.250.000'.split('')) {
      await tester.enterText(cash, value() + ch);
      await tester.pump();
    }
    final typed = value();
    await tester.enterText(cash, '1.250.000');
    await tester.pump();
    debugPrintSynchronously('AUDIT A16 typed=$typed pasted=${value()}');
    expect(readMoney(typed), 1250000);
    expect(readMoney(value()), 1250000);
  });
  testWidgets('A20 stok habis setelah keranjang terisi', (tester) async {
    await settingsBox.put(kFeaturesKey, {Feature.stockTracking.name: true});
    await tester.runAsync(() => db.productsDao
        .setStockState(productId, stockQuantity: 1, isOutOfStock: false));
    addToCart(price: 50000);
    await tester.runAsync(() => db.productsDao
        .setStockState(productId, stockQuantity: 0, isOutOfStock: true));
    expect(c.read(featureOnProvider(Feature.stockTracking)), isTrue);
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
    final orders = await tester.runAsync(() => db.select(db.orders).get());
    final prod = await tester.runAsync(() => db.productsDao.getById(productId));
    debugPrintSynchronously(
        'AUDIT A20 tracking=true qtyAtPayment=0 outBefore=true orders=${orders!.length} payments=${payments!.length} finalStock=${prod!.stockQuantity} finalOut=${prod.isOutOfStock}');
    expect(orders, isEmpty);
    expect(payments, isEmpty);
    expect(c.read(cartProvider), isNotEmpty);
  });

  testWidgets('A25 kode produk nonaktif pada layar kasir', (tester) async {
    await tester.runAsync(() => db.productsDao.softDelete(productId));
    await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
            home: Scaffold(
                body: Builder(
                    builder: (context) => TextButton(
                        onPressed: () => showBarcodeScanDialog(context),
                        child: const Text('Kode')))))));
    await tester.tap(find.text('Kode'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('barcode-scan-field')), 'TEA');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    await tester.pumpAndSettle();
    final cart = c.read(cartProvider);
    expect(cart, isEmpty);
    debugPrintSynchronously(
        'AUDIT A25 deactivated=true cartItems=${cart.length} match=${cart.any((i) => i.productId == productId)}');
  });
  testWidgets('A26 penjualan saat stok bahan kurang', (tester) async {
    await settingsBox.put(kFeaturesKey, {Feature.stockTracking.name: true});
    final ing = await tester.runAsync(() async {
      await db.productsDao
          .setStockState(productId, stockQuantity: 10, isOutOfStock: false);
      final id = await db.ingredientsDao.insertIngredient(
          IngredientsCompanion.insert(
              name: 'Daging',
              unit: const Value('gram'),
              stockQuantity: const Value(1000),
              costPerUnit: const Value(30)));
      await db.ingredientsDao.setRecipe(productId, [
        RecipeItemsCompanion.insert(
            productId: productId, ingredientId: id, quantity: 600)
      ]);
      return id;
    });
    addToCart(price: 25000, qty: 2);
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
    final left =
        await tester.runAsync(() => db.ingredientsDao.getIngredient(ing!));
    debugPrintSynchronously(
        'AUDIT A26 needed=1200 available=1000 after=${left!.stockQuantity} payments=${payments!.length}');
    expect(left.stockQuantity, 1000);
    expect(payments, isEmpty);
    expect(c.read(cartProvider), isNotEmpty);
  });
  testWidgets('A27 dua ketukan beruntun di tombol pembayaran', (tester) async {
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
    final done = find.textContaining('Terima  ');
    await tester.ensureVisible(done);
    await tester.pumpAndSettle();
    await tester.tap(done);
    await tester.tap(done);
    await settle(tester);
    final count = await tester.runAsync(() => db.select(db.orders).get());
    debugPrintSynchronously('AUDIT A27 taps=2 orders=${count!.length}');
    expect(count.length, 1);
    final payments =
        await tester.runAsync(() => db.select(db.orderPayments).get());
    expect(payments!.map((p) => p.amount), [25000, 25000]);
  });
}

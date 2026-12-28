import 'package:pos_app/l10n/pos_locale.dart' show indonesiaOnly;
import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/features/cart/presentation/providers/held_orders_notifier.dart';
import 'package:pos_app/features/products/presentation/product_form_screen.dart';

import '../_support/temp_hive.dart';
import '../_support/test_db.dart';

void main() {
  if (!indonesiaOnly) return;
  late AppDatabase db;
  late Box<dynamic> settings;
  setUp(() async {
    db = openInMemoryDatabase();
    settings = await openTempSettingsBox(more: ['held_orders']);
  });
  tearDown(() => db.close());

  Future<void> pumpForm(WidgetTester tester, int productId,
      {bool taxes = true}) async {
    if (!taxes) {
      await settings.put(
          kFeaturesKey,
          FeatureFlags.only(Feature.values.toSet()..remove(Feature.taxes))
              .toStored());
    }
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 3000);
    addTearDown(tester.view.reset);
    final c = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      settingsBoxProvider.overrideWithValue(settings),
      heldOrdersBoxProvider.overrideWithValue(Hive.box('held_orders')),
    ]);
    addTearDown(c.dispose);
    final router = GoRouter(initialLocation: '/edit', routes: [
      GoRoute(
          path: '/',
          builder: (_, __) => const Scaffold(body: Text('list')),
          routes: [
            GoRoute(
                path: 'edit',
                builder: (_, __) => ProductFormScreen(productId: productId)),
          ]),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: c, child: MaterialApp.router(routerConfig: router)));
    await tester.pumpAndSettle();
  }

  testWidgets('A21 harga bertahap dan isi ulang stok lewat edit produk',
      (tester) async {
    final p = await db.productsDao.upsert(ProductsCompanion.insert(
        sku: 'TEST',
        name: 'Paket',
        price: 25000,
        isOutOfStock: const Value(true),
        stockQuantity: const Value(0)));
    await pumpForm(tester, p, taxes: false);
    final price = find.widgetWithText(TextFormField, 'Harga jual *');
    final editor =
        find.descendant(of: price, matching: find.byType(EditableText));
    await tester.enterText(price, '');
    for (final ch in '1.250.000'.split('')) {
      await tester.enterText(
          price, tester.widget<EditableText>(editor).controller.text + ch);
      await tester.pump();
    }
    final inventory = find.byKey(const ValueKey('product-inventory'));
    expect(
        tester
            .widget<Switch>(
                find.descendant(of: inventory, matching: find.byType(Switch)))
            .value,
        isTrue);
    await tester.pumpAndSettle();
    await tester.enterText(
        find.descendant(of: inventory, matching: find.byType(TextFormField)),
        '6');
    await tester.tap(find.text('Simpan perubahan'));
    await tester.pumpAndSettle();
    final prod = await db.productsDao.getById(p);
    debugPrintSynchronously(
        'AUDIT A21 price=${prod!.price} quantity=${prod.stockQuantity} soldOut=${prod.isOutOfStock} adjustmentCount=${(await db.select(db.stockAdjustments).get()).length}');
    expect(prod.price, 1250000);
    expect(prod.isOutOfStock, isFalse);
    expect(await db.select(db.stockAdjustments).get(), hasLength(1));
    expect(prod.stockQuantity, 6);
  });
}

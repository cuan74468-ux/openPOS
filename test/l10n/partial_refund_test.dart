import 'package:pos_app/l10n/pos_locale.dart' show indonesiaOnly;
import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/core/services/audit_service.dart';
import 'package:pos_app/features/orders/presentation/order_detail_screen.dart';

import '../_support/sales.dart';
import '../_support/temp_hive.dart';
import '../_support/test_db.dart';

void main() {
  if (!indonesiaOnly) return;
  late AppDatabase db;

  setUp(() async {
    db = openInMemoryDatabase();
    addTearDown(db.close);
  });

  /// Lets real database futures finish between frames.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// [order] creates the order shown; by default a legacy one (no
  /// stock_linked), with [points] earned.
  Future<void> pump(WidgetTester tester,
      {required bool stock,
      int points = 0,
      String prefix = '',
      Future<int> Function()? order}) async {
    final settings = await tester.runAsync(openTempSettingsBox);
    await settings!.put(
        kFeaturesKey,
        {for (final f in Feature.values) f.name: true}..['stockTracking'] =
            stock);
    final id = await tester.runAsync(order ??
        () => db.ordersDao.insertOrder(OrdersCompanion.insert(
            subtotal: 10,
            total: 10,
            paymentMethod: 'cash',
            invoicePrefix: Value(prefix),
            pointsEarned: Value(points))));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(900, 1600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        settingsBoxProvider.overrideWithValue(settings),
      ],
      // Pushed over a home route, as in the app, so a void can pop it.
      child: MaterialApp(
        initialRoute: '/order',
        routes: {
          '/': (_) => const Scaffold(),
          '/order': (_) => OrderDetailScreen(orderId: id!),
        },
      ),
    ));
    await settle(tester);
  }

  Future<void> open(WidgetTester tester, String button) async {
    await tester.tap(find.text(button));
    await tester.pumpAndSettle();
  }

  testWidgets('A17 retur satu dari dua via layar nota', (tester) async {
    late int p;
    await pump(tester, stock: true, order: () async {
      p = await seedProduct(db, sku: 'TEST', stock: 10, price: 10000);
      return sell(db, AuditService(db), [line(p, qty: 2, price: 10000)]);
    });
    await open(tester, 'Kembalikan uang');
    final toggle = find.byKey(const ValueKey('refund-restock'));
    await tester.enterText(
        find.widgetWithText(TextField, 'Jumlah pengembalian'), '10000');
    await tester.pumpAndSettle();
    final auto = tester.widget<SwitchListTile>(toggle).value;
    await tester.tap(toggle);
    await tester.enterText(
        find.widgetWithText(TextField, 'Alasan (wajib)'), 'Uji satu porsi');
    await tester.pumpAndSettle();
    final manual = tester.widget<SwitchListTile>(toggle).value;
    await tester.tap(find.widgetWithText(FilledButton, 'Kembalikan uang'));
    await settle(tester);
    await tester.pumpAndSettle();
    final actual = await tester
        .runAsync(() async => (await db.productsDao.getById(p))!.stockQuantity);
    debugPrintSynchronously(
        'AUDIT A17 partial automatic=$auto manual=$manual stockBeforeRefund=8 stockAfterRefund=$actual');
    expect(auto, isFalse);
    expect(manual, isFalse);
    expect(actual, 8);
  });
}

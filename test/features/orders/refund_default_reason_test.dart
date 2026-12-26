import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/core/services/audit_service.dart';
import 'package:pos_app/features/orders/presentation/order_detail_screen.dart';
import 'package:pos_app/l10n/pos_locale.dart';

import '../../_support/sales.dart';
import '../../_support/temp_hive.dart';
import '../../_support/test_db.dart';

/// Ketentuan 1.7: every void and refund carries a reason. The void dialog
/// already filled an empty box with "(tanpa alasan)"; the refund now does
/// the same, so its approval row and audit entry are never blank.
void main() {
  late AppDatabase db;
  late int orderId;

  setUp(() async {
    db = openInMemoryDatabase();
    addTearDown(db.close);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('a refund with an empty reason records "(tanpa alasan)"',
      (tester) async {
    final settings = await tester.runAsync(openTempSettingsBox);
    await settings!.put(kFeaturesKey,
        {for (final f in Feature.values) f.name: true}..['stockTracking'] = false);
    final p = await tester.runAsync(
        () => seedProduct(db, sku: 'P', stock: 0, price: 10));
    final id = await tester.runAsync(
        () => sell(db, AuditService(db), [line(p!, qty: 2)], ));
    orderId = id!;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(900, 1600);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        settingsBoxProvider.overrideWithValue(settings),
      ],
      child: MaterialApp(
        initialRoute: '/order',
        routes: {
          '/': (_) => const Scaffold(),
          '/order': (_) => OrderDetailScreen(orderId: orderId),
        },
      ),
    ));
    await settle(tester);

    await tester.tap(find.text('Refund'));
    await tester.pumpAndSettle();
    // Leave the reason box empty and confirm the refund.
    await tester.tap(find.widgetWithText(FilledButton, 'Refund').last);
    await settle(tester);
    await tester.pumpAndSettle();

    final approvals =
        await tester.runAsync(() => db.approvalsDao.forOrder(orderId));
    expect(approvals, isNotEmpty);
    expect(approvals!.single.reason, posStrings.localNoReasonGiven,
        reason: 'the refund reason is never blank');
  });
}

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/services/audit_service.dart';
import 'package:pos_app/features/returns/domain/process_return.dart';
import 'package:pos_app/features/returns/domain/void_order.dart';
import '../../_support/test_db.dart';

void main() {
  late AppDatabase db;
  final day = DateTime(2026, 12, 26);
  final next = day.add(const Duration(days: 1));
  final end = next.add(const Duration(days: 1));
  setUp(() => db = openInMemoryDatabase());
  tearDown(() => db.close());

  Future<int> sale(String mode, {double tip = 0}) async {
    final id = await db.ordersDao.insertOrder(OrdersCompanion.insert(
        subtotal: 50000,
        total: 50000,
        paymentMethod: mode,
        tipAmount: Value(tip),
        createdAt: Value(day),
        stockLinked: const Value(1)));
    if (mode == 'split') {
      await db.ordersDao.replacePayments(id, [
        OrderPaymentsCompanion.insert(
            orderId: id, method: 'cash', amount: 20000),
        OrderPaymentsCompanion.insert(
            orderId: id, method: 'qris', amount: 30000),
      ]);
    }
    return id;
  }

  Future<void> reverse(int id, String kind, DateTime at,
      {double amount = 50000}) async {
    if (kind == 'refund') {
      await processReturn(db, AuditService(db),
          orderId: id,
          amount: amount,
          restock: false,
          trackStock: true,
          at: at,
          reason: 'Salah jumlah');
    } else if (kind == 'void') {
      await voidOrder(db, AuditService(db),
          orderId: id, reason: 'Batal', trackStock: true, at: at);
    }
  }

  test('a stale split preview cannot return the wrong method', () async {
    final id = await sale('split');
    await reverse(id, 'refund', day, amount: 20000);
    await expectLater(
        processReturn(db, AuditService(db),
            orderId: id,
            amount: 10000,
            restock: false,
            trackStock: true,
            at: day,
            expectedRefundable: 50000),
        throwsStateError);
    expect((await db.select(db.returns).get()).length, 1);
  });

  for (final method in ['cash', 'qris', 'split']) {
    for (final action in ['sale', 'void', 'refund']) {
      test('$method $action: cash and QRIS reconcile', () async {
        final id = await sale(method);
        await reverse(id, action, day);
        final sales = await db.shiftsDao.salesInWindow(day, next);
        final refunds = await db.shiftsDao.refundsInWindow(day, next);
        final voids = await db.shiftsDao.voidsInWindow(day, next);
        final cash = sales.cash.total - refunds.cash.total - voids.cash.total;
        expect(
            cash,
            action != 'sale' || method == 'qris'
                ? 0
                : method == 'cash'
                    ? 50000
                    : 20000);
        expect(
            sales['qris'].total - refunds['qris'].total - voids['qris'].total,
            action != 'sale' || method == 'cash'
                ? 0
                : method == 'qris'
                    ? 50000
                    : 30000);
        expect(refunds.count + voids.count, action == 'sale' ? 0 : 1);
      });
    }
  }

  for (final kind in ['void', 'refund']) {
    test('split $kind after close returns only the cash taken', () async {
      final id = await sale('split');
      await reverse(id, kind, next);
      final reversal = kind == 'refund'
          ? db.shiftsDao.refundsInWindow
          : db.shiftsDao.voidsInWindow;
      expect((await reversal(day, next)).cash.total, 0);
      final f = await reversal(next, end);
      expect(f.cash.total, 20000);
      expect(f['qris'].total, 30000);
    });
  }
  test('previous refunds and tips cannot be reversed twice', () async {
    final id = await sale('split', tip: 1500);
    await reverse(id, 'refund', day, amount: 12000);
    final net = await db.ordersDao.paymentBreakdownForPeriod(day, next);
    expect({for (final e in net) e['method']: e['total']},
        {'cash': 8000, 'qris': 30000});
    await reverse(id, 'refund', next, amount: 13000);
    await reverse(id, 'void', next);
    final refunds = await db.shiftsDao.refundsInWindow(next, end);
    expect(refunds.cash.total, 8000);
    expect(refunds['qris'].amount, 5000);
    final voids = await db.shiftsDao.voidsInWindow(next, end);
    expect(voids.cash.total, 1500);
    expect(voids['qris'].amount, 25000);
    expect(voids.count, 1);
  });
}

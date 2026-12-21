import 'package:pos_app/features/shifts/domain/shift_summary.dart';
import 'package:pos_app/core/utils/currency_formatter.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/database/daos/shifts_dao.dart';

import '../_support/test_db.dart';
import 'package:pos_app/l10n/pos_locale.dart';

/// Till sessions and the drawer-close aggregates (schema v16).
void main() {
  if (!indonesiaOnly) return;
  late AppDatabase db;
  late ShiftsDao dao;

  setUp(() {
    db = openInMemoryDatabase();
    dao = db.shiftsDao;
  });
  tearDown(() => db.close());

  final day = DateTime(2026, 6, 10);
  DateTime at(int h, [int m = 0, int s = 0]) =>
      DateTime(day.year, day.month, day.day, h, m, s);

  Future<int> order({
    required double total,
    String method = 'cash',
    String status = 'completed',
    double tip = 0,
    double tax = 0,
    String prefix = '',
    int? stockLinked,
    DateTime? when,
  }) =>
      db.ordersDao.insertOrder(OrdersCompanion.insert(
        stockLinked: Value(stockLinked),
        subtotal: total - tax,
        taxTotal: Value(tax),
        total: total,
        tipAmount: Value(tip),
        paymentMethod: method,
        status: Value(status),
        invoicePrefix: Value(prefix),
        createdAt: Value(when ?? at(12)),
      ));

  Future<void> refund(int orderId, double amount,
          {double tip = 0, DateTime? when}) =>
      db.ordersDao.insertReturn(ReturnsCompanion.insert(
        orderId: orderId,
        amount: amount,
        tipAmount: Value(tip),
        createdAt: Value(when ?? at(13)),
      ));

  test('Rekap Warung Musi, uang tunai, QRIS, transfer dan pengembalian dana',
      () async {
    final shift = await dao.openShift(openingCash: 100000, openedAt: at(8));
    await order(total: 35000);
    final qris = await order(total: 50000, method: 'qris');
    await order(total: 20000, method: 'transfer');
    await refund(qris, 5000);
    final c = await dao.closeShift(shift,
        countedCash: 125000,
        paidOut: 10000,
        at: at(20),
        summary: (close) => buildShiftSummary(close,
            shopName: 'Warung Uji',
            taxName: 'Pajak',
            fmt: CurrencyFormatter(
                symbol: 'Rp ', locale: 'id_ID', currencyCode: 'IDR')));
    expect(c.expectedCash, 125000);
    expect(c.overShort, 0);
    final totals = (await dao.lastClosedShift())!;
    expect(totals.netSales, 100000);
    expect(totals.cashSales, 35000);
    expect(totals.cashRefunds, 0);
    for (final tag in [
      'Tunai',
      'QRIS',
      'Transfer',
      '45.000,00',
      '125.000,00',
      '100.000,00'
    ]) {
      expect(totals.summaryText, contains(tag));
    }
  });
}

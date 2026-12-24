import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/services/audit_service.dart';
import 'package:pos_app/features/reports/domain/report_data.dart';
import 'package:pos_app/features/returns/domain/void_order.dart';
import 'package:pos_app/features/staff/domain/staff_service.dart';

import '../../_support/sales.dart';
import '../../_support/test_db.dart';

/// BLP-13 and BLP-16b in the daily report: sales grouped by service mode,
/// and every void/refund counted by who approved it.
void main() {
  late AppDatabase db;
  late AuditService audit;

  setUp(() async {
    db = openInMemoryDatabase();
    audit = AuditService(db);
    await StaffService(db).add(name: 'Bu Sri', pin: '1234', role: kRoleOwner);
  });
  tearDown(() => db.close());

  final from = DateTime(2026, 6, 10);
  final to = DateTime(2026, 6, 10, 23, 59, 59);

  Future<int> sale(double total, {String? mode}) async {
    final pid = await seedProduct(db, sku: 'S-$total-${mode ?? 'x'}', price: total);
    final id = await db.ordersDao.insertOrder(OrdersCompanion.insert(
      subtotal: total,
      total: total,
      paymentMethod: 'cash',
      serviceMode: Value(mode),
      createdAt: Value(DateTime(2026, 6, 10, 12)),
    ));
    await db.ordersDao.insertItems([
      OrderItemsCompanion.insert(
        orderId: id,
        productId: pid,
        productName: 'Bakso',
        unitPrice: total,
        quantity: 1,
        lineTotal: total,
      ),
    ]);
    return id;
  }

  Future<ReportData> report() =>
      loadReport(db, ReportQuery(from: from, to: to, label: 'today'),
          ReportSections.all);

  test('sales are grouped by service mode', () async {
    await sale(20000, mode: 'dine-in');
    await sale(30000, mode: 'bungkus');
    await sale(15000); // no mode picked
    final r = await report();
    final byMode = {for (final m in r.modeBreakdown) m.mode: m};
    expect(byMode['dine-in']!.count, 1);
    expect(byMode['dine-in']!.total, 20000);
    expect(byMode['bungkus']!.total, 30000);
    expect(byMode['']!.total, 15000, reason: 'no mode is its own row');
  });

  test('voids and refunds are counted by who approved them', () async {
    final small = await sale(50000, mode: 'bungkus');
    final big = await sale(150000, mode: 'bungkus');
    await voidOrder(db, audit,
        orderId: small,
        reason: 'x',
        trackStock: false,
        at: DateTime(2026, 6, 10, 13));
    await voidOrder(db, audit,
        orderId: big,
        reason: 'x',
        trackStock: false,
        ownerPin: '1234',
        at: DateTime(2026, 6, 10, 14));
    final r = await report();
    final rows = {for (final a in r.approvals) '${a.approvedBy}/${a.kind}': a};
    expect(rows['staf/void']!.count, 1);
    expect(rows['staf/void']!.amount, 50000);
    expect(rows['Bu Sri/void']!.count, 1);
    expect(rows['Bu Sri/void']!.amount, 150000);
  });
}

import 'package:pos_app/features/backup/data/csv_text.dart';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/features/backup/data/backup_repository.dart';

import '../../_support/sales.dart';
import '../../_support/test_db.dart';

/// BLP-17: the general journal export (jurnal umum). One debit per payment
/// line (a split sale has one per method), sales net of tax and the tax
/// collected on the credit side, voided sales left out.
void main() {
  late AppDatabase db;
  late Directory tmp;

  setUp(() async {
    db = openInMemoryDatabase();
    tmp = await Directory.systemTemp.createTemp('pos_journal_');
  });
  tearDown(() async {
    await db.close();
    await tmp.delete(recursive: true);
  });

  Future<String> journal() async {
    final file = File('${tmp.path}/jurnal.csv');
    await BackupRepository(db).writeAccountingJournalCsv(file);
    return file.readAsString();
  }

  Future<int> sale({
    required double total,
    double tax = 0,
    String method = 'cash',
    List<(String, double)>? payments,
    String status = 'completed',
  }) async {
    final productId =
        await seedProduct(db, sku: 'P-$total-$method', price: total);
    final id = await db.ordersDao.insertOrder(OrdersCompanion.insert(
      subtotal: total - tax,
      taxTotal: Value(tax),
      total: total,
      paymentMethod: method,
      status: Value(status),
      invoiceNo: const Value(1),
    ));
    await db.ordersDao.insertItems([
      OrderItemsCompanion.insert(
        orderId: id,
        productId: productId,
        productName: 'Barang',
        unitPrice: total,
        quantity: 1,
        lineTotal: total,
      ),
    ]);
    if (payments != null) {
      await db.ordersDao.replacePayments(id, [
        for (final (m, a) in payments)
          OrderPaymentsCompanion.insert(orderId: id, method: m, amount: a),
      ]);
    }
    return id;
  }

  test('a single-method sale: one debit, sales and tax on the credit side',
      () async {
    await sale(total: 113, tax: 13, method: 'cash');
    final csv = await journal();
    final lines = csv.split('\r\n').where((l) => l.isNotEmpty).toList();
    expect(lines.first, contains('Account'));
    expect(csv, contains('Kas / Bank (cash)'));
    expect(csv, contains('Penjualan'));
    expect(csv, contains('Pajak'));
    // debit 113, sales credit 100, tax credit 13
    expect(csv, contains('113.0'));
    expect(csv, contains('100.0'));
    expect(csv, contains('13.0'));
  });

  test('a split sale writes one debit per payment method', () async {
    await sale(
        total: 200, method: 'split', payments: [('cash', 150), ('qris', 50)]);
    final csv = await journal();
    expect(csv, contains('Kas / Bank (cash)'));
    expect(csv, contains('Kas / Bank (qris)'));
    expect(csv, contains('150.0'));
    expect(csv, contains('50.0'));
    // The sales side is written once per order.
    expect(RegExp('Penjualan').allMatches(csv).length, 1);
  });

  test('a voided sale writes no journal rows', () async {
    await sale(total: 500, method: 'cash', status: 'voided');
    final csv = await journal();
    expect(csv, isNot(contains('Penjualan')));
    expect(csv, isNot(contains('Kas / Bank')));
  });

  test('split journal round-trips with eight columns and refund credits',
      () async {
    final id = await sale(
        total: 50000,
        method: 'split',
        tax: 5000,
        payments: [('cash', 20000), ('qris', 30000)]);
    await db.ordersDao
        .insertReturn(ReturnsCompanion.insert(orderId: id, amount: 25000));
    final rows = parseCsvText(await journal());
    expect(rows, hasLength(9));
    expect(rows.every((r) => r.length == 8), isTrue);
    double sum(int index) =>
        rows.skip(1).fold(0.0, (n, r) => n + double.parse(r[index]));
    expect(sum(4), 75000);
    expect(sum(5), 75000);
    expect(rows.where((r) => r[3] == 'Kas / Bank (cash)').last[5], '20000.0');
    expect(rows.where((r) => r[3] == 'Kas / Bank (qris)').last[5], '5000.0');
  });
}

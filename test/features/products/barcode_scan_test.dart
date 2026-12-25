import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'package:pos_app/core/database/app_database.dart';

import '../../_support/sales.dart';
import '../../_support/test_db.dart';

/// BLP-24: a product's own barcode, and the till finding a product by a
/// scanned or typed code (barcode first, then SKU).
void main() {
  late AppDatabase db;
  late int tea;
  late int bakso;

  setUp(() async {
    db = openInMemoryDatabase();
    tea = await seedProduct(db, sku: 'TEA-01', stock: 10, price: 5000);
    bakso = await seedProduct(db, sku: 'BS-01', stock: 10, price: 20000);
    await db.productsDao.updateProduct(
      tea,
      const ProductsCompanion(barcode: Value('8991234567890')),
    );
  });
  tearDown(() => db.close());

  test('a product is found by its own barcode', () async {
    final p = await db.productsDao.findByScan('8991234567890');
    expect(p!.id, tea);
  });

  test('a product without a barcode is found by its SKU', () async {
    final p = await db.productsDao.findByScan('BS-01');
    expect(p!.id, bakso);
  });

  test('a product with a barcode is still found by its SKU', () async {
    final p = await db.productsDao.findByScan('TEA-01');
    expect(p!.id, tea);
  });

  test('a code that matches nothing finds nothing', () async {
    expect(await db.productsDao.findByScan('0000000000000'), isNull);
    expect(await db.productsDao.findByScan('   '), isNull);
  });

  test('the code is trimmed before it is looked up', () async {
    expect((await db.productsDao.findByScan(' 8991234567890 '))!.id, tea);
  });
}

import 'package:pos_app/l10n/pos_locale.dart' show indonesiaOnly;
import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:pos_app/features/reports/domain/report_data.dart';
import 'package:drift/native.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:pos_app/features/backup/data/snapshot_service.dart';
import 'dart:io';
import 'dart:convert';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/services/audit_service.dart';
import 'package:pos_app/core/utils/rupiah_input.dart';
import 'package:pos_app/features/cart/data/place_order.dart';
import 'package:pos_app/features/cart/domain/cart_calculator.dart';
import 'package:pos_app/features/cart/domain/cart_session.dart';
import 'package:pos_app/features/cart/domain/stock_cap.dart';
import 'package:pos_app/features/cart/domain/split_payment.dart';
import 'package:pos_app/features/returns/domain/process_return.dart';
import 'package:pos_app/features/returns/domain/void_order.dart';
import 'package:pos_app/features/production/domain/batch_stock.dart';
import 'package:pos_app/features/production/domain/production_service.dart';
import 'package:pos_app/features/backup/data/backup_repository.dart';
import 'package:pos_app/features/vouchers/domain/voucher_service.dart';
import '../_support/sales.dart';
import '../_support/test_db.dart';

void main() {
  if (!indonesiaOnly) return;
  late AppDatabase db;
  late AuditService audit;
  late int p, b;
  late Directory tmp;
  final t = DateTime(2026, 12, 26, 10);
  final d = t.subtract(const Duration(hours: 1)),
      e = t.add(const Duration(hours: 3)),
      z = t.add(const Duration(days: 2));
  Future<double> beef() async =>
      (await db.ingredientsDao.getIngredient(b))!.stockQuantity;
  Future<int> stock() async => (await db.productsDao.getById(p))!.stockQuantity;
  Future<void> recipe(double q) => db.ingredientsDao.setRecipe(p, [
        RecipeItemsCompanion.insert(productId: p, ingredientId: b, quantity: q)
      ]);
  Future<void> setStock(int q) =>
      db.productsDao.setStockState(p, stockQuantity: q, isOutOfStock: q == 0);
  Future<int> sale(
      {int qty = 1,
      String? key,
      double? paid,
      String? voucher,
      bool split = false,
      bool track = true}) {
    final cart = [line(p, qty: qty, price: 10000)];
    final session = CartSession(
        ticketNumber: 'uji',
        openedAt: t,
        taxEnabled: false,
        voucherCode: voucher,
        voucherDiscount: voucher == null ? 0 : 1000);
    final summary = CartCalculator.compute(
        items: cart, session: session, selectedRates: const []);
    return placeOrder(db, audit,
        cart: cart,
        session: session,
        summary: summary,
        now: t,
        saleKey: key,
        trackStock: track,
        paymentMethod: split ? 'split' : 'cash',
        tenderedAmount: paid ?? summary.total,
        payments: split
            ? const [
                PaymentLine(method: 'cash', amount: 20000),
                PaymentLine(method: 'qris', amount: 30000)
              ]
            : null);
  }

  Future<void> cancel(int id, {DateTime? time}) async {
    await voidOrder(db, audit,
        orderId: id, trackStock: true, reason: 'Uji', at: time ?? t);
  }

  Future<void> refund(int id, double q, {bool restock = false}) async {
    await processReturn(db, audit,
        orderId: id,
        amount: q,
        restock: restock,
        trackStock: true,
        reason: 'Uji',
        at: t);
  }

  Future<double> cost() async =>
      (await db.ordersDao.costOfGoodsForPeriod(d, e)).cost;
  Future<String> export(String which) async {
    final repo = BackupRepository(db), file = File('${tmp.path}/$which.csv');
    if (which == 'journal') await repo.writeAccountingJournalCsv(file);
    if (which == 'sales') await repo.writeSalesReportCsv(file);
    if (which == 'orders') await repo.writeOrdersCsv(file);
    return file.readAsString();
  }

  void show(String tag, Map<String, Object?> data) {
    debugPrintSynchronously('AUDIT $tag ${jsonEncode(data)}');
  }

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('blp28-');
    db = openInMemoryDatabase();
    audit = AuditService(db);
    p = await seedProduct(db, sku: 'BAKSO', stock: 10, price: 10000);
    b = await db.ingredientsDao.insertIngredient(IngredientsCompanion.insert(
        name: 'Daging',
        unit: const Value('gram'),
        stockQuantity: const Value(1000),
        costPerUnit: const Value(30)));
    await recipe(100);
  });
  tearDown(() async {
    await db.close();
    await tmp.delete(recursive: true);
  });
  for (final photos in [true, false]) {
    final tag = photos ? 'A18' : 'A19';
    test('$tag ZIP split + refund + foto', () async {
      await db.close();
      const svc = SnapshotService();
      const name = 'product-01234567-abcd-4321-b09d-111111111111.jpg';
      final from = Directory('${tmp.path}/source')..createSync();
      final dest = Directory('${tmp.path}/dest')..createSync();
      final pic = File('${from.path}/receipts/$name')
        ..createSync(recursive: true)
        ..writeAsStringSync('test-photo-bytes');
      final src = File('${from.path}/app.db'),
          out = File('${dest.path}/app.db');
      db = AppDatabase(NativeDatabase(src));
      audit = AuditService(db);
      p = await seedProduct(db, sku: 'uji', price: 10000, stock: 10);
      await db.customStatement(
          'UPDATE products SET image_path=? WHERE id=?', [name, p]);
      final id = await sale(qty: 5, split: true);
      await refund(id, 10000);
      final net = await db.ordersDao.totalRevenueForPeriod(d, e);
      await db.customStatement('PRAGMA wal_checkpoint(TRUNCATE)');
      await db.close();
      Hive.init(from.path);
      final box = await Hive.openBox<dynamic>('settings');
      await box.put('business_name', 'TEST');
      await Hive.close();
      final zip = await svc.create(
          dbFile: src,
          hiveBoxFiles: {'settings': '${from.path}/settings.hive'},
          outDir: Directory('${tmp.path}/out'),
          schemaVersion: AppDatabase.currentSchemaVersion,
          receiptsDir: pic.parent,
          includePhotos: photos);
      await svc.commit(await svc.restore(
          zip: zip,
          dbFile: out,
          hiveBoxFiles: {'settings': '${dest.path}/settings.hive'},
          currentSchemaVersion: AppDatabase.currentSchemaVersion,
          receiptsDir: Directory('${dest.path}/receipts')));
      db = AppDatabase(NativeDatabase(out));
      final otherPic = File('${dest.path}/receipts/$name');
      final parts = await db.select(db.orderPayments).get();
      final returned = await db.select(db.returns).get();
      final reconstructed = await db.ordersDao.totalRevenueForPeriod(d, e);
      show(tag, {
        'photos': photos,
        'oldNet': net,
        'newNet': reconstructed,
        'parts': parts.map((x) => [x.method, x.amount]).toList(),
        'returns': returned.length,
        'productPhotoBytesRestored': otherPic.existsSync() &&
            pic.readAsStringSync() == otherPic.readAsStringSync(),
        'photoReference': (await db.productsDao.getById(p))!.imagePath == name
      });
      expect(reconstructed, 40000);
      expect(parts.length, 2);
      expect(returned.length, 1);
      expect(otherPic.existsSync(), photos);
    });
  }
  test('A1 ingredient shortage', () async {
    await recipe(600);
    await expectLater(sale(qty: 2), throwsA(isA<SaleChanged>()));
    expect(await stock(), 10);
    expect(await beef(), 1000);
    expect(await db.select(db.orders).get(), isEmpty);
    expect(await db.select(db.stockAdjustments).get(), isEmpty);
    expect(await db.select(db.orderPayments).get(), isEmpty);
  });
  test('A2 prepared items and inventory changes', () async {
    await setStock(0);
    await ProductionService(db, audit)
        .produce(productId: p, portions: 2, at: t);
    await setStock(0);
    final count = await preparedUnits(db, p);
    await setStock(1);
    final before = await beef();
    await sale();
    expect(count, 0);
    expect(await beef(), 700);
    show('A2', {
      'preparedAtZero': count,
      'before': before,
      'after': await beef(),
      'preparedAfter': await preparedUnits(db, p),
      'stock': await stock()
    });
  });
  test('A3 cost after recipe change', () async {
    await setStock(0);
    await ProductionService(db, audit)
        .produce(productId: p, portions: 2, at: t);
    await recipe(200);
    await sale();
    expect(await cost(), 3000);
    show('A3', {
      'stock': await stock(),
      'ingredient': await beef(),
      'oldCost': 3000,
      'costAtSale': await cost()
    });
  });
  test('A4 partial refund plus restock', () async {
    final id = await sale(qty: 2);
    await expectLater(refund(id, 10000, restock: true), throwsStateError);
    await refund(id, 10000);
    expect(await stock(), 8);
    expect(await beef(), 800);
    expect(await cost(), 6000);
    show('A4', {
      'stock': await stock(),
      'ingredient': await beef(),
      'net': await db.ordersDao.totalRevenueForPeriod(d, e),
      'cogs': await cost(),
      'csv': (await export("sales")).split('\n').last
    });
  });
  test('A5 full refund with consumed goods', () async {
    final id = await sale(qty: 2);
    await refund(id, 20000);
    expect(await cost(), 6000);
    show('A5', {
      'stock': await stock(),
      'ingredient': await beef(),
      'net': await db.ordersDao.totalRevenueForPeriod(d, e),
      'cogs': await cost(),
      'waste': (await db.select(db.productionEntries).get()).length
    });
  });
  test('A6 sold-out edit', () async {
    await setStock(1);
    await sale();
    await db.productsDao.setStock(p, 6);
    final product = (await db.productsDao.getById(p))!;
    expect(stockCapFor(product), 6);
    show('A6', {
      'stock': product.stockQuantity,
      'out': product.isOutOfStock,
      'cap': stockCapFor(product)
    });
  });
  test('A7 barcode duplicate and lookup', () async {
    final other = await seedProduct(db, sku: 'MIE', price: 15000);
    await db.productsDao
        .updateProduct(other, const ProductsCompanion(barcode: Value('BAKSO')));
    final cross = (await db.productsDao.findByScan('BAKSO'))?.sku;
    await db.productsDao
        .updateProduct(p, const ProductsCompanion(barcode: Value('BAKSO')));
    Object? duplicate;
    try {
      duplicate = (await db.productsDao.findByScan('BAKSO'))?.sku;
    } catch (ex) {
      duplicate = ex.runtimeType.toString();
    }
    await db.productsDao.softDelete(other);
    final removed = await db.productsDao.findByScan('MIE');
    expect(cross, isNull);
    expect(duplicate, isNull);
    expect(removed, isNull);
    expect(await db.productsDao.codeTaken('BAKSO', except: other), isTrue);
    show('A7', {
      'barcodeVersusSku': cross,
      'duplicate': duplicate,
      'deletedFound': removed != null,
      'active': removed?.isActive
    });
  });
  test('A8 use limit after cancellation', () async {
    final svc = VoucherService(db);
    final vid =
        await svc.add(code: 'SATU', kind: 'amount', value: 1000, maxUses: 1);
    final id = await sale(voucher: 'SATU');
    await cancel(id);
    expect(await db.ordersDao.totalRevenueForPeriod(d, e), 0);
    show('A8', {
      'uses': await svc.usesOf(vid),
      'reason': await svc.problem('SATU', 10000),
      'net': await db.ordersDao.totalRevenueForPeriod(d, e)
    });
  });
  test('A9 held payment replay at persistence boundary', () async {
    await sale(key: 'UJI001');
    await expectLater(sale(key: 'UJI001'), throwsA(isA<SaleChanged>()));
    expect(await stock(), 9);
    show('A9', {
      'orders': (await db.select(db.orders).get()).length,
      'stock': await stock(),
      'net': await db.ordersDao.totalRevenueForPeriod(d, e)
    });
  });
  test('A10 insufficient cash at persistence boundary', () async {
    await expectLater(sale(paid: 9000), throwsA(isA<SaleChanged>()));
    expect(await db.select(db.orders).get(), isEmpty);
  });
  test('A11 cross-day split void and journal', () async {
    final id = await sale(qty: 5, split: true);
    final journal1 = await export('journal');
    await cancel(id, time: t.add(const Duration(days: 1)));
    final journal2 = await export('journal');
    final day1 = await db.shiftsDao.salesInWindow(d, e);
    final day2 = await db.shiftsDao.voidsInWindow(e, z);
    expect(day2['qris'].total, 30000);
    show('A11', {
      'journalBefore': journal1.trim().split('\n').length - 1,
      'journalAfter': journal2.trim().split('\n').length - 1,
      'cashDay1': day1.cash.total,
      'cashVoidDay2': day2.cash.total,
      'qrisDay1': day1['qris'].total,
      'qrisVoidDay2': day2['qris'].total
    });
  });
  test('A12 CSV roundtrip split partial', () async {
    final id = await sale(qty: 5, split: true);
    await refund(id, 10000);
    final csv = await export('orders');
    final before = await db.ordersDao.totalRevenueForPeriod(d, e);
    await db.close();
    db = openInMemoryDatabase();
    final count = await BackupRepository(db).importOrders(csv);
    final parts = await db.select(db.orderPayments).get();
    expect(count, 0);
    expect(before, 40000);
    expect(await db.select(db.orders).get(), isEmpty);
    show('A12', {
      'imported': count,
      'oldNet': before,
      'newNet': await db.ordersDao.totalRevenueForPeriod(d, e),
      'parts': parts.map((x) => [x.method, x.amount]).toList(),
      'returns': (await db.select(db.returns).get()).length
    });
  });
  test('A13 pasted vs typed Rupiah', () {
    String type(String s) {
      var v = TextEditingValue.empty;
      for (final char in s.split('')) {
        final n = v.text + char;
        v = moneyEntry.formatEditUpdate(
            v,
            TextEditingValue(
                text: n, selection: TextSelection.collapsed(offset: n.length)));
      }
      return v.text;
    }

    expect(readMoney(type('1.250.000')), 1250000);
    expect(readMoney(type('Rp 1.250.000,75')), 1250000.75);
    expect(readMoney(type('12.34.500')), isNull);
    expect(readMoney(type('1.250.')), isNull);
    expect(readMoney(type('1,234')), isNull);
    expect(readMoney(type('15000.25')), 15000.25);
    expect(readMoney('1250000'), 1250000);
    show('A13', {
      'thousand': type('15.000'),
      'typedMillion': type('1.250.000'),
      'pastedMillion': normaliseRupiah('1.250.000'),
      'raw': type('1250000')
    });
  });
  test('A14 sale when stock already changed', () async {
    await setStock(1);
    await sale();
    await expectLater(sale(), throwsA(isA<SaleChanged>()));
    expect(await db.select(db.orders).get(), hasLength(1));
    expect(await beef(), 900);
    show('A14', {
      'orders': (await db.select(db.orders).get()).length,
      'stock': await stock(),
      'ingredient': await beef(),
      'stockMoves': (await db.select(db.stockAdjustments).get()).length
    });
  });
  test('A15 recipe change then full void', () async {
    final id = await sale(qty: 2);
    await recipe(240);
    await cancel(id);
    expect(await beef(), 1000);
    expect(await stock(), 10);
    show('A15', {
      'stock': await stock(),
      'ingredient': await beef(),
      'cogs': await cost()
    });
  });

  test('A22 transaksi hari 1 diretur hari 2', () async {
    final id = await sale(qty: 5, split: true);
    final query = ReportQuery(from: d, to: e, label: '1');
    final before = (await loadReport(db, query, ReportSections.all)).revenue;
    await processReturn(db, audit,
        orderId: id,
        amount: 10000,
        restock: false,
        trackStock: true,
        reason: 'Uji',
        at: t.add(const Duration(days: 1)));
    final after = await loadReport(db, query, ReportSections.all);
    final flow = await db.shiftsDao.refundsInWindow(e, z);
    final logs = await db.select(db.approvals).get();
    expect(after.revenue, 40000);
    show('A22', {
      'day1Before': before,
      'day1After': after.revenue,
      'day2Revenue': await db.ordersDao.totalRevenueForPeriod(e, z),
      'day1NetParts': await db.ordersDao.paymentBreakdownForPeriod(d, e),
      'day2CashRefund': flow.cash.total,
      'day2QrisRefund': flow['qris'].total,
      'requestedBy': logs.single.requestedBy,
      'approvedBy': logs.single.approvedBy,
      'journal': await export('journal')
    });
  });
  test('A23 laba, HPP dan retur makanan tanpa stok kembali', () async {
    final id = await sale(qty: 2);
    final q = ReportQuery(from: d, to: e, label: '1');
    final before = await loadReport(db, q, ReportSections.all);
    await refund(id, 20000);
    final after = await loadReport(db, q, ReportSections.all);
    expect(after.costOfGoods, 6000);
    expect(after.profit, -6000);
    show('A23', {
      'cogsBefore': before.costOfGoods,
      'profitBefore': before.profit,
      'cogsAfter': after.costOfGoods,
      'expensesAfter': after.expenses,
      'profitAfter': after.profit,
      'left': await beef()
    });
  });
  test('A24 nominal beda, retur atas satu produk', () async {
    final p2 = await seedProduct(db, sku: 'MINUM', price: 5000);
    await db.productsDao
        .updateProduct(p2, const ProductsCompanion(purchasePrice: Value(1000)));
    final id =
        await sell(db, audit, [line(p, price: 10000), line(p2, price: 5000)]);
    final ci = await db.ordersDao.getById(id);
    final start = ci!.createdAt.subtract(const Duration(days: 1)),
        end = ci.createdAt.add(const Duration(days: 1));
    await processReturn(db, audit,
        orderId: id,
        amount: 5000,
        restock: false,
        trackStock: true,
        reason: 'Pengembalian uang sebagian');
    final report = await loadReport(
        db, ReportQuery(from: start, to: end, label: '2'), ReportSections.all);
    expect(report.costOfGoods, 4000);
    expect(report.profit, 6000);
    expect(await stock(), 9);
    expect(await beef(), 900);
    show('A24', {
      'stockFood': await stock(),
      'stockDrink': (await db.productsDao.getById(p2))!.stockQuantity,
      'ingredient': await beef(),
      'cogsAfter': report.costOfGoods,
      'net': report.revenue,
      'profitAfter': report.profit
    });
  });

  test('Dua keranjang berebut satu porsi terakhir', () async {
    await setStock(1);
    final both = await Future.wait([
      for (var i = 0; i < 2; i++)
        sale().then((_) => true).onError<SaleChanged>((_, __) => false)
    ]);
    expect(both.where((x) => x), hasLength(1));
    expect(await stock(), 0);
    expect(await beef(), 900);
  });
  test('Produk tersembunyi dan bahan campuran dalam paket', () async {
    await db.productsDao
        .updateProduct(p, const ProductsCompanion(isHiddenInPos: Value(true)));
    expect(await db.productsDao.findByScan('BAKSO'), isNull);
    await expectLater(sale(), throwsA(isA<SaleChanged>()));
    final pack = await seedProduct(db, sku: 'PAKET', composite: true);
    await db.productsDao.replaceComponents(pack, [
      ProductComponentsCompanion.insert(
          compositeProductId: pack,
          componentProductId: p,
          quantity: const Value(2))
    ]);
    await setStock(1);
    await expectLater(
        sell(db, audit, [line(pack)]), throwsA(isA<SaleChanged>()));
    expect(await stock(), 1);
    expect(await beef(), 1000);
  });
  test('Biaya produksi tersimpan saat dibatalkan dan dijual lagi', () async {
    await setStock(0);
    await ProductionService(db, audit)
        .produce(productId: p, portions: 2, at: t);
    await recipe(200);
    final id = await sale(qty: 2);
    expect(await cost(), 6000);
    await cancel(id);
    expect(await preparedUnits(db, p), 2);
    await sale();
    expect(await cost(), 3000);
    expect(await beef(), 800);
  });
}

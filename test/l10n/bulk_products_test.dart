import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/features/products/bulk/bulk_products_screen.dart';
import 'package:pos_app/features/products/bulk/catalog_import.dart';
import 'package:pos_app/features/products/bulk/product_sheet.dart';
import 'package:pos_app/l10n/pos_locale.dart';

import '../_support/temp_hive.dart';
import '../_support/test_db.dart';
import '../layout/layout_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('Katalog massal', () {
    late AppDatabase db;
    setUp(() => db = openInMemoryDatabase());
    tearDown(() => db.close());
    Future<CatalogPlan> plan(List<List<String>> data,
            {bool prices = false, bool stock = false}) =>
        CatalogPlan.review(db, data, prices: prices, replaceStock: stock);
    Future<void> save(CatalogPlan p) => p.save(db, backup: () async {});
    Future<Product> first() async => (await db.productsDao.getBySku('00001'))!;
    const item = [
      '00001',
      'Bakso, "A" & B',
      '15000',
      'Utama',
      '21',
      '8500',
      '00066',
      'porsi'
    ];
    const input = [sheetHeaders, item];
    for (final excel in [true, false]) {
      test(
          '${excel ? "XLSX" : "CSV"} 500 produk dan kenaikan harga tidak mengubah stok',
          () async {
        final rows = [
          sheetHeaders,
          item,
          for (int i = 2; i <= 500; i++)
            [
              'P$i',
              'Produk $i',
              '12000',
              'Kategori ${i % 10}',
              '20',
              '7500',
              'B$i',
              'pcs'
            ]
        ];
        final decoded =
            readProductSheet(productFile(rows, excel: excel), excel: excel);
        expect(decoded, rows);
        final p = await plan(decoded);
        expect(p.errors, isEmpty);
        expect(p.added, 500);
        expect(await db.select(db.products).get(), isEmpty);
        await save(p);
        expect((await plan(decoded)).unchanged, 500);
        final old = await first();
        expect(old.barcode, '00066');
        expect(old.purchasePrice, 8500);
        final allRows = await exportCatalog(db, prices: false);
        final roundTrip = await plan(
            readProductSheet(productFile(allRows, excel: excel), excel: excel));
        expect(roundTrip.unchanged, 500);
        expect(old.unit, 'porsi');
        expect(old.stockQuantity, 21);
        final prices = await exportCatalog(db, prices: true);
        for (final r in prices.skip(1)) {
          r[2] = '17000';
        }
        final q = await plan(
            readProductSheet(productFile(prices, excel: excel), excel: excel),
            prices: true);
        expect(q.updated, 500);
        await save(q);
        final all = await db.select(db.products).get();
        expect(all.length, 500);
        expect(all.every((r) => r.price == 17000), isTrue);
        expect((await first()).id, old.id);
        expect((await first()).stockQuantity, 21);
        expect((await first()).purchasePrice, 8500);
        expect((await first()).barcode, '00066');
        expect((await db.select(db.auditLog).get()).length, 2);
      });
    }
    test('Stok lama tetap kecuali disetujui, nol habis, kosong tanpa batas',
        () async {
      await save(await plan(input));
      const data = [
        ['SKU', 'Name', 'Price', 'Stock'],
        ['00001', 'Baru', '17000', '0'],
        ['B', 'Teh', '5000', '0'],
        ['C', 'Susu', '5000', '']
      ];
      await save(await plan(data));
      expect((await first()).stockQuantity, 21);
      expect((await db.productsDao.getBySku('B'))!.isOutOfStock, isTrue);
      expect((await db.productsDao.getBySku('C'))!.isOutOfStock, isFalse);
      await save(await plan(data, stock: true));
      expect((await first()).stockQuantity, 0);
      expect((await first()).isOutOfStock, isTrue);
      expect(
          (await db.inventoryDao.getAdjustmentsForProduct((await first()).id))
              .any((r) => r.delta == -21),
          isTrue);
    });
    test('Tidak ada impor parsial atau SKU ambigu', () async {
      final data = [
        priceHeaders,
        ['A', 'Teh', '9000'],
        for (final value in [
          '',
          '15.000',
          '-5',
          '10000000',
          'Rp4500',
          '0',
          '=1+1',
          '5.4',
          '3e4'
        ])
          ['B$value', 'Air', value],
        ['a', 'Es', '5000']
      ];
      final p = await plan(data);
      expect(p.errors.length, 10);
      expect(p.ready, isFalse);
      await expectLater(save(p), throwsA(isA<SheetError>()));
      expect(await db.select(db.products).get(), isEmpty);
      await save(await plan(input));
      expect(
          (await plan([
            priceHeaders,
            ['00066', 'Air', '2000']
          ]))
              .errors,
          isNotEmpty);
      expect(
          (await plan([
            priceHeaders,
            ['X', 'Air', '2000']
          ], prices: true))
              .ready,
          isFalse);
      expect(
          (await plan([
            priceHeaders,
            ['00001', 'Salah', '2000']
          ], prices: true))
              .ready,
          isFalse);
      await db.productsDao.softDelete((await first()).id);
      expect((await plan(input)).errors, isNotEmpty);
    });
    test('Cadangan gagal, perubahan bersamaan, dan simpan dua kali', () async {
      final p = await plan(input);
      await expectLater(p.save(db, backup: () async => throw Exception('disk')),
          throwsA(isA<SheetError>()));
      expect(await db.select(db.products).get(), isEmpty);
      final gate = Completer<void>();
      final saving = p.save(db, backup: () => gate.future);
      await expectLater(save(p), throwsA(isA<SheetError>()));
      gate.complete();
      await saving;
      await expectLater(save(p), throwsA(isA<SheetError>()));
      final q = await plan([
        priceHeaders,
        ['00001', '', '18000']
      ], prices: true);
      await db.productsDao.setStock((await first()).id, 13);
      await expectLater(save(q), throwsA(isA<SheetError>()));
      expect((await first()).price, 15000);
      expect((await first()).stockQuantity, 13);
    });
    test('Kegagalan baris terakhir membatalkan produk, kategori dan log stok',
        () async {
      await db.customStatement(
          "CREATE TRIGGER uji BEFORE INSERT ON products WHEN NEW.sku = 'FAIL' BEGIN SELECT RAISE(ABORT,'uji'); END");
      final p = await plan([
        sheetHeaders,
        item,
        ['FAIL', 'Air', '3000', 'Minuman', '3', '', '', '']
      ]);
      await expectLater(save(p), throwsA(anything));
      expect(await db.select(db.products).get(), isEmpty);
      expect(await db.select(db.categories).get(), isEmpty);
      expect(await db.select(db.stockAdjustments).get(), isEmpty);
      expect(await db.select(db.auditLog).get(), isEmpty);
    });
    test('CSV titik koma, BOM, file rusak, judul ganda, batas dan rumus',
        () async {
      final p = await plan(readProductSheet(
          utf8.encode('\uFEFFKode;Nama;Harga jual\r\n001;Susu;7500\r\n'),
          excel: false));
      expect(p.added, 1);
      await expectLater(
          plan([
            ['SKU', 'Kode', 'Price'],
            ['x', 'x', '1']
          ]),
          throwsA(isA<SheetError>()));
      expect(() => readProductSheet(Uint8List(17), excel: true),
          throwsA(isA<SheetError>()));
      expect(() => readProductSheet(Uint8List(maxSheetBytes + 1), excel: false),
          throwsA(isA<SheetError>()));
      expect(
          () => productFile([
                priceHeaders,
                ['X', '=1+2', '5']
              ], excel: false),
          throwsA(isA<SheetError>()));
    });
  });

  for (final width in [360.0, 412.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('Pratinjau, batal dan simpan $width × $scale', (t) async {
        useScreen(t, size: Size(width, 760), textScale: scale);
        final db = openInMemoryDatabase();
        addTearDown(db.close);
        final box = await t.runAsync(() => openTempSettingsBox());
        int backups = 0;
        await t.pumpWidget(ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              settingsBoxProvider.overrideWithValue(box!),
              pickProductTableProvider.overrideWithValue(() async => [
                    priceHeaders,
                    ['001', 'Contoh nama menu panjang', '15000']
                  ]),
              catalogBackupProvider.overrideWithValue(() async {
                backups++;
              })
            ],
            child: MaterialApp(
                locale: posLocale,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: const BulkProductsScreen())));
        await t.pumpAndSettle();
        Future<void> tap(String label) async {
          final finder = find.text(label);
          if (finder.evaluate().isEmpty) {
            await t.scrollUntilVisible(finder, 180,
                scrollable: find.byType(Scrollable).first);
          }
          await t.ensureVisible(finder);
          await t.pumpAndSettle();
          await t.tap(finder);
          await t.pumpAndSettle();
        }

        await tap('Pilih Excel atau CSV');
        await tap('Simpan 1 produk');
        await tap('Batal');
        expect(backups, 0);
        await tap('Simpan 1 produk');
        await tap('Ya, simpan');
        expect(backups, 1);
        expect(find.text('Impor selesai'), findsOneWidget);
        expect(t.takeException(), isNull);
      });
    }
  }
}

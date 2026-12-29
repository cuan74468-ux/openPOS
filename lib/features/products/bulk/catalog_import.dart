import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show listEquals, mapEquals;
import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/utils/money.dart';
import 'package:pos_app/features/backup/data/backup_repository.dart';
import 'package:pos_app/features/products/bulk/product_sheet.dart';
import 'package:pos_app/features/tax/domain/tax_mix.dart';

String _amount(double value) => value == value.truncateToDouble()
    ? value.toInt().toString()
    : value.toString();
String _stock(Product p) => p.isOutOfStock
    ? '0'
    : p.stockQuantity == 0
        ? ''
        : '${p.stockQuantity}';

class _Catalog {
  _Catalog(this.products, this.categories, this.rates, this.taxes);
  final List<Product> products;
  final List<Category> categories;
  final List<TaxRate> rates;
  final Map<int, List<int>> taxes;

  static Future<_Catalog> read(AppDatabase db) async => _Catalog(
      await db.select(db.products).get(),
      await db.productsDao.getAllCategories(),
      await db.taxDao.getActive(),
      await db.taxDao.getAllProductTaxes());

  bool sameAs(_Catalog other) =>
      listEquals(products, other.products) &&
      listEquals(categories, other.categories) &&
      listEquals(rates, other.rates) &&
      mapEquals(taxes.map((k, v) => MapEntry(k, v.join(','))),
          other.taxes.map((k, v) => MapEntry(k, v.join(','))));
}

Future<List<List<String>>> exportCatalog(AppDatabase db,
    {required bool prices}) async {
  final catalog = await db.transaction(() => _Catalog.read(db));
  final cats = {for (final c in catalog.categories) c.id: c.name};
  final rows = [
    prices
        ? priceHeaders
        : [
            ...sheetHeaders,
            'Is Taxable',
            'Tax Rates',
            'Is Hidden',
            'Is Composite'
          ]
  ];
  for (final p in catalog.products.where((p) => p.isActive)) {
    rows.add([
      p.sku,
      p.name,
      _amount(p.price),
      if (!prices) ...[
        cats[p.categoryId] ?? '',
        _stock(p),
        _amount(p.purchasePrice),
        p.barcode,
        p.unit,
        p.isTaxable ? '1' : '0',
        [
          for (final tax in catalog.rates)
            if (catalog.taxes[p.id]?.contains(tax.id) ?? false)
              productTaxCsvName(tax, catalog.rates)
        ].join('; '),
        p.isHiddenInPos ? '1' : '0',
        p.isComposite ? '1' : '0'
      ]
    ]);
  }
  return rows;
}

class ProductChange {
  ProductChange._(
      this.row,
      this.sku,
      this.name,
      this.price,
      this.previous,
      this.details,
      this._category,
      this._stockCount,
      this._fields,
      this._taxes);
  final int row;
  final String sku, name;
  final double price;
  final Product? previous;
  final List<String> details;
  final String? _category;
  final int? _stockCount;
  final ProductsCompanion _fields;
  final List<int>? _taxes;
  bool get changed => previous == null || details.isNotEmpty;
}

class CatalogPlan {
  CatalogPlan._(this._baseline, this.changes, this.errors, this.prices,
      this.replaceStock);
  final _Catalog _baseline;
  final List<ProductChange> changes;
  final List<String> errors;
  final bool prices, replaceStock;
  int get added => changes.where((r) => r.previous == null).length;
  int get updated =>
      changes.where((r) => r.previous != null && r.changed).length;
  int get unchanged => changes.where((r) => !r.changed).length;
  bool get ready => errors.isEmpty && changes.any((r) => r.changed);
  bool _running = false;
  bool _applied = false;

  static Future<CatalogPlan> review(AppDatabase db, List<List<String>> rows,
      {required bool prices, bool replaceStock = false}) async {
    final before = await db.transaction(() => _Catalog.read(db));
    return _Review(before, prices, replaceStock && !prices).parse(rows);
  }

  /// Snapshot uses VACUUM INTO and must run outside the write transaction.
  /// Re-read after it, inside the same transaction as all catalog writes.
  Future<void> save(AppDatabase db,
      {required Future<void> Function() backup}) async {
    if (!ready || _running || _applied) {
      throw const SheetError('Periksa kembali berkas sebelum menyimpan.');
    }
    _running = true;
    try {
      try {
        await backup();
      } catch (_) {
        throw const SheetError(
            'Cadangan gagal dibuat atau diverifikasi. Periksa ruang HP. Data belum diubah.');
      }
      await db.transaction(() async {
        if (!_baseline.sameAs(await _Catalog.read(db))) {
          throw const SheetError(
              'Katalog atau stok berubah. Pilih ulang berkas untuk melihat angka terbaru.');
        }
        final cats = {for (final c in _baseline.categories) c.name: c.id};
        for (final row in changes.where((r) => r.changed)) {
          final old = row.previous;
          final category = row._category;
          if (category != null && !cats.containsKey(category)) {
            cats[category] = await db.productsDao
                .upsertCategory(CategoriesCompanion.insert(name: category));
          }
          final fields = row._fields.copyWith(
              categoryId: category == null
                  ? const Value.absent()
                  : Value(cats[category]));
          final int id;
          if (old == null) {
            id = await db.into(db.products).insert(fields);
          } else {
            id = old.id;
            await db.productsDao.updateProduct(id, fields);
          }
          final count = row._stockCount;
          if (count != null &&
              (old == null ||
                  old.stockQuantity != count ||
                  old.isOutOfStock != (count == 0))) {
            await db.productsDao.setStock(id, count);
            await db.inventoryDao.logAdjustment(
                StockAdjustmentsCompanion.insert(
                    productId: id,
                    delta: count - (old?.stockQuantity ?? 0),
                    reasonCode: 'count',
                    notes: const Value('Impor produk massal')));
          }
          if (row._taxes != null) {
            await db.taxDao.setProductTaxes(id, row._taxes);
          }
        }
        await db.auditDao.log(AuditLogCompanion.insert(
            entityType: 'product',
            action: 'update',
            metadata: Value(jsonEncode({
              'operation': prices ? 'bulk_price' : 'bulk_products',
              'added': added,
              'updated': updated,
              'stock': replaceStock
            }))));
      });
      _applied = true;
    } finally {
      _running = false;
    }
  }
}

class _Review {
  _Review(this.base, this.prices, this.replaceStock);
  final _Catalog base;
  final bool prices, replaceStock;
  final codes = <String, int>{};
  final catalogCodes = <String, Set<int>>{};
  final categories = <String, List<Category>>{};
  final incomingCategories = <String, String>{};
  final bySku = <String, Product>{};
  late final List<String> columns;

  CatalogPlan parse(List<List<String>> rows) {
    if (rows.length < 2 || rows.length > maxSheetRows + 1) {
      throw const SheetError('Isi 1 hingga 2.000 produk.');
    }
    const aliases = {
      'kode': 'sku',
      'kode produk': 'sku',
      'nama': 'name',
      'nama produk': 'name',
      'harga': 'price',
      'harga jual': 'price',
      'kategori': 'category',
      'stok': 'stock',
      'stok awal': 'stock',
      'harga beli': 'purchase price',
      'modal': 'purchase price',
      'kode batang': 'barcode',
      'satuan': 'unit'
    };
    const allowed = {
      'sku',
      'name',
      'price',
      'category',
      'stock',
      'purchase price',
      'barcode',
      'unit',
      'is taxable',
      'tax rates',
      'is hidden',
      'is composite'
    };
    columns = rows.first.map((h) {
      final key = h.trim().toLowerCase();
      return aliases[key] ?? key;
    }).toList();
    if (!columns.contains('sku') ||
        !columns.contains('price') ||
        (!prices && !columns.contains('name')) ||
        columns.toSet().length != columns.length ||
        columns.any((c) => !allowed.contains(c))) {
      throw const SheetError(
          'Periksa judul kolom. Gunakan templat tanpa judul ganda atau kolom tambahan.');
    }
    for (final p in base.products) {
      bySku[p.sku] = p;
      for (final code in [p.sku, p.barcode]) {
        if (code.trim().isNotEmpty) {
          (catalogCodes[code.trim().toUpperCase()] ??= {}).add(p.id);
        }
      }
    }
    for (final c in base.categories) {
      (categories[c.name.trim().toLowerCase()] ??= []).add(c);
    }
    final errors = <String>[];
    final changes = <ProductChange>[];
    for (var i = 1; i < rows.length; i++) {
      if (rows[i].every((s) => s.trim().isEmpty)) continue;
      try {
        changes.add(_check(i + 1, rows[i]));
      } on SheetError catch (e) {
        errors.add('Baris ${i + 1} · ${e.message}');
      }
    }
    return CatalogPlan._(base, List.unmodifiable(changes),
        List.unmodifiable(errors), prices, replaceStock);
  }

  ProductChange _check(int line, List<String> cells) {
    if (cells.length != columns.length) {
      throw const SheetError('Jumlah kolom berbeda dari judul.');
    }
    String val(String key) {
      final i = columns.indexOf(key);
      final v = i < 0 ? '' : cells[i].trim();
      if (unsafeCell(v) || v.length > 250) {
        throw SheetError(
            'Periksa kolom $key. Gunakan teks biasa hingga 250 karakter.');
      }
      return v;
    }

    int? number(String key, String label, {bool required = false}) {
      final raw = val(key);
      if (raw.isEmpty && !required) return null;
      final s = raw.replaceFirst(RegExp(r'\.0{1,2}$'), '');
      final n = int.tryParse(s);
      if (!RegExp(r'^[0-9]+$').hasMatch(s) ||
          n == null ||
          n > kMaxMoneyAmount ||
          required && n == 0) {
        throw SheetError(
            '$label harus ${required ? "1" : "0"}–9999999 tanpa Rp atau titik. Contoh 15000.');
      }
      return n;
    }

    final sku = val('sku');
    if (sku.isEmpty) {
      throw const SheetError('Isi SKU unik untuk setiap produk.');
    }
    final old = bySku[sku];
    if (old != null && !old.isActive) {
      throw const SheetError('SKU milik produk nonaktif.');
    }
    if (prices && old == null) {
      throw const SheetError('SKU tidak ditemukan. Gunakan ekspor toko ini.');
    }
    final barcode = prices ? '' : val('barcode');
    for (final code in [sku, if (barcode.isNotEmpty) barcode]) {
      final key = code.toUpperCase();
      if (RegExp(r'^\d+([.,]\d+)?E[+-]?\d+$').hasMatch(key)) {
        throw const SheetError('Periksa kode. Gunakan format teks.');
      }
      if (codes.containsKey(key) && codes[key] != line) {
        throw SheetError('SKU atau barcode sama dengan baris ${codes[key]}.');
      }
      codes[key] = line;
      if (catalogCodes[key]?.any((id) => id != old?.id) ?? false) {
        throw const SheetError(
            'SKU atau barcode sudah dipakai produk lain. Periksa huruf besar dan kecil.');
      }
    }
    final name = val('name');
    if (old == null && name.isEmpty) {
      throw const SheetError('Isi nama produk baru.');
    }
    if (prices && name.isNotEmpty && old!.name != name) {
      throw const SheetError(
          'Nama tidak cocok dengan SKU di toko. Ekspor ulang produk.');
    }
    final price = number('price', 'Harga jual', required: true)!.toDouble();
    final details = <String>[];
    void diff(String key, Object? a, Object? b) {
      if (b != null && a != b) {
        details.add(a == null || a == '' ? '$key $b' : '$key $a → $b');
      }
    }

    final priceText = 'Rp${_amount(price)}';
    diff('Harga', old == null ? null : 'Rp${_amount(old.price)}', priceText);
    ProductsCompanion fields = ProductsCompanion(
        price: Value(price), updatedAt: Value(DateTime.now()));
    if (prices) {
      return ProductChange._(line, sku, old!.name, price, old,
          List.unmodifiable(details), null, null, fields, null);
    }
    final cost = number('purchase price', 'Harga beli')?.toDouble();
    final unit = val('unit');
    final stock = number('stock', 'Stok');
    final targetStock = old == null || replaceStock ? stock : null;
    if (old != null && unit.isNotEmpty && unit != old.unit) {
      throw const SheetError(
          'Ubah satuan produk lama dari detail produk agar konversi tetap benar.');
    }
    String? category;
    final cat = val('category');
    if (cat.isNotEmpty && cat != 'Uncategorized') {
      final key = cat.toLowerCase();
      final matches = categories[key] ?? [];
      if (matches.length > 1) {
        throw const SheetError('Nama kategori ganda. Rapikan kategori dahulu.');
      }
      category = matches.firstOrNull?.name ??
          incomingCategories.putIfAbsent(key, () => cat);
    }
    bool? flag(String key) => switch (val(key).toLowerCase()) {
          '' => null,
          '1' || 'true' || 'yes' => true,
          '0' || 'false' || 'no' => false,
          _ => throw SheetError('Isi $key dengan 1 atau 0.')
        };
    final composite = flag('is composite');
    if (composite != null && composite != (old?.isComposite ?? false)) {
      throw const SheetError('Atur isi paket di detail produk.');
    }
    final taxable = flag('is taxable'), hidden = flag('is hidden');
    final rateIds = <int>{};
    for (final name in splitProductTaxCsvNames(val('tax rates'))) {
      if (name.isEmpty) continue;
      final found = matchProductTaxCsvName(name, base.rates);
      if (found == null) throw const SheetError('Tarif pajak tidak ditemukan.');
      rateIds.add(found.id);
    }
    final problem =
        taxMixProblem(base.rates.where((r) => rateIds.contains(r.id)));
    if (problem != null) throw SheetError(problem);
    final ids = rateIds.toList()..sort();
    if (ids.isNotEmpty && !listEquals(ids, base.taxes[old?.id])) {
      details.add('Tarif pajak ${val("tax rates")}');
    }
    if (name.isNotEmpty && old != null) diff('Nama', old.name, name);
    if (category != null) {
      diff(
          'Kategori',
          base.categories
              .where((c) => c.id == old?.categoryId)
              .firstOrNull
              ?.name,
          category);
    }
    if (targetStock != null) {
      diff(
          'Stok',
          old == null
              ? null
              : (_stock(old).isEmpty ? 'tanpa batas' : _stock(old)),
          '$targetStock');
    }
    if (old == null && targetStock == null) details.add('Stok tanpa batas');
    if (cost != null) {
      diff('Modal', old == null ? null : _amount(old.purchasePrice),
          _amount(cost));
    }
    if (barcode.isNotEmpty) diff('Barcode', old?.barcode, barcode);
    if (unit.isNotEmpty) diff('Satuan', old?.unit, unit);
    if (hidden != null && hidden != old?.isHiddenInPos) {
      details.add(hidden ? 'Disembunyikan dari kasir' : 'Tampil di kasir');
    }
    if (taxable != null && taxable != old?.isTaxable) {
      details.add(taxable ? 'Kena pajak' : 'Bebas pajak');
    }
    fields = fields.copyWith(
        sku: Value(sku),
        name: name.isEmpty ? const Value.absent() : Value(name),
        purchasePrice: Value.absentIfNull(cost),
        barcode: barcode.isEmpty ? const Value.absent() : Value(barcode),
        unit: unit.isEmpty ? const Value.absent() : Value(unit),
        isTaxable: Value.absentIfNull(taxable),
        isHiddenInPos: Value.absentIfNull(hidden));
    return ProductChange._(
        line,
        sku,
        name.isEmpty ? old!.name : name,
        price,
        old,
        List.unmodifiable(details),
        category,
        targetStock,
        fields,
        ids.isEmpty ? null : ids);
  }
}

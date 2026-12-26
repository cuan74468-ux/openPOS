import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/core/utils/currency_formatter.dart';
import 'package:pos_app/features/cart/presentation/widgets/modifier_picker_sheet.dart';
import 'package:pos_app/features/ingredients/presentation/recipes_screen.dart';
import 'package:pos_app/features/products/domain/products_provider.dart';
import 'package:pos_app/features/products/presentation/product_options.dart';
import 'package:pos_app/features/settings/presentation/widgets/staff_section.dart';
import 'package:pos_app/features/staff/domain/staff_service.dart';
import 'package:pos_app/features/vouchers/presentation/vouchers_screen.dart';
import 'package:pos_app/l10n/pos_locale.dart';

import '../_support/sales.dart';
import '../_support/test_db.dart';
import '../layout/layout_support.dart';

void main() {
  if (!indonesiaOnly) return;
  late AppDatabase db;
  late int id;
  final fmt =
      CurrencyFormatter(symbol: 'Rp', locale: 'id_ID', decimalDigits: 0);
  setUp(() async {
    db = openInMemoryDatabase();
    id = await seedProduct(db, sku: 'Bakso', stock: 10, price: 18000);
  });
  tearDown(() => db.close());
  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 18; ++i) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 6)));
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> start(WidgetTester t, Widget screen) async {
    useScreen(t, size: const Size(360, 760), textScale: 1);
    await t.pumpWidget(ProviderScope(overrides: [
      databaseProvider.overrideWithValue(db),
      currencyFormatterProvider.overrideWithValue(fmt),
    ], child: MaterialApp(home: screen)));
    await settle(t);
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await settle(t);
  }

  Future<void> submit(WidgetTester t, List<String> values,
      {String action = 'Simpan'}) async {
    for (final (i, s) in values.indexed) {
      await t.enterText(find.byType(TextFormField).at(i), s);
    }
    await tap(t, find.text(action).last);
  }

  testWidgets('Varian wajib, pilihan tunggal dan toping opsional', (t) async {
    await start(t, ProductOptions(db: db, productId: id));
    await tap(t, find.text('Tambah kelompok varian'));
    await submit(t, ['Porsi']);
    await tap(t, find.text('Tambah pilihan'));
    await submit(t, ['Biasa', '0']);
    await tap(t, find.text('Tambah pilihan'));
    await submit(t, ['Besar', '5.000']);
    await tap(t, find.text('Tambah kelompok toping'));
    await submit(t, ['Ekstra']);
    await tap(t, find.text('Tambah pilihan').last);
    await submit(t, ['Telur', '3000']);
    await tap(t, find.text('Simpan pilihan'));
    final groups = await t.runAsync(() => loadModifierChoices(db, id));
    expect(groups, hasLength(2));
    expect(groups!.first.options.last.priceDelta, 5000);
    final p = await t.runAsync(() => db.productsDao.getById(id));
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ModifierPickerSheet(product: p!, groups: groups, fmt: fmt))));
    await settle(t);
    expect(t.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    await tap(t, find.text('Biasa'));
    await tap(t, find.text('Besar'));
    await tap(t, find.text('Telur'));
    expect(
        t
            .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
            .map((c) => c.value),
        [false, true, true]);
    expect(
        t.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);
  });
  testWidgets(
      'Pengaturan voucher menerima nominal lokal dan dapat menonaktifkan kode',
      (t) async {
    await start(t, const VouchersScreen());
    await tap(t, find.text('Tambah potongan rupiah'));
    await submit(t, ['hemat', '5.000', '20.000', '5', '30']);
    final v = await t.runAsync(() => db.vouchersDao.byCode('HEMAT'));
    expect(v!.value, 5000);
    expect(v.minSpend, 20000);
    await tap(t, find.byType(Switch));
    final off = await t.runAsync(() => db.vouchersDao.byCode('HEMAT'));
    expect(off!.isActive, isFalse);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpAndSettle();
  });
  testWidgets(
      'Resep desimal, produksi dan susut memperbarui stok nyata di SQLite',
      (t) async {
    final ing = await t.runAsync(() => db.ingredientsDao.insertIngredient(
        IngredientsCompanion.insert(
            name: 'Daging',
            unit: const Value('gram'),
            stockQuantity: const Value(1000))));
    await start(t, const RecipesScreen());
    await tap(t, find.byKey(ValueKey('recipe-product-$id')));
    await tap(t, find.byKey(ValueKey('recipe-add-$ing')));
    await submit(t, ['75,5']);
    await tap(t, find.text('Catat produksi'));
    await submit(t, ['2'], action: 'Gunakan bahan');
    final after = await t.runAsync(() => db.ingredientsDao.getIngredient(ing!));
    expect(after!.stockQuantity, 849);
    await tap(t, find.byTooltip('Kelola Daging'));
    await tap(t, find.text('Catat susut'));
    await submit(t, ['12,5', 'Bahan rusak']);
    final left = await t.runAsync(() => db.ingredientsDao.getIngredient(ing!));
    expect(left!.stockQuantity, 836.5);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpAndSettle();
  });
  testWidgets(
      'Pemilik pertama, tolak PIN keliru dan pertahankan pemilik terakhir',
      (t) async {
    await start(
        t, const Scaffold(body: SingleChildScrollView(child: StaffSection())));
    await tap(t, find.byKey(const ValueKey('staff-add-tile')));
    await t.enterText(
        find.byKey(const ValueKey('staff-name-field')), 'Pemilik');
    final temporary =
        DateTime.now().millisecondsSinceEpoch.toString().substring(5, 12);
    await t.enterText(find.byKey(const ValueKey('staff-pin-field')), temporary);
    await tap(t, find.byKey(const ValueKey('staff-save')));
    expect(await t.runAsync(() => StaffService(db).hasOwner()), isTrue);
    await tap(t, find.byKey(const ValueKey('threshold-tile')));
    await t.enterText(find.byKey(const ValueKey('owner-pin-field')),
        temporary.substring(0, 4));
    await tap(t, find.byKey(const ValueKey('owner-pin-ok')));
    expect(find.byKey(const ValueKey('threshold-field')), findsNothing);
    await tap(t, find.byIcon(Icons.delete_outline_rounded));
    expect(await t.runAsync(() => StaffService(db).hasOwner()), isTrue);
  });
}

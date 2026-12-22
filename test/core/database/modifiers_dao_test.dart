import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';

import 'package:pos_app/core/database/app_database.dart';

import '../../_support/test_db.dart';

/// Penambah / topping per produk (schema v18). Grup dan opsinya milik satu
/// produk; tidak ada yang wajib dipilih, jadi berbeda dari varian.
void main() {
  late AppDatabase db;

  setUp(() => db = openInMemoryDatabase());
  tearDown(() => db.close());

  Future<int> product(String sku, [String name = 'Bakso']) =>
      db.into(db.products).insert(
            ProductsCompanion.insert(sku: sku, name: name, price: 20000),
          );

  test('a saved group keeps its options and their price deltas', () async {
    final id = await product('BS-1');
    await db.productsDao.replaceModifiers(id, [
      (
        name: 'Topping',
        options: [
          (name: 'Telur', priceDelta: 3000.0),
          (name: 'Bakso tambahan', priceDelta: 5000.0),
        ],
      ),
      (
        name: 'Level kuah',
        options: [(name: 'Tanpa sayur', priceDelta: -1000.0)],
      ),
    ]);

    final saved = await db.productsDao.getModifiersForProduct(id);
    expect(saved.map((m) => m.group.name), ['Topping', 'Level kuah']);
    expect(saved.first.options.map((o) => o.name), ['Telur', 'Bakso tambahan']);
    expect(saved.first.options.map((o) => o.priceDelta), [3000.0, 5000.0]);
    expect(saved.last.options.single.priceDelta, -1000.0);
  });

  test('a group whose options are all inactive is not offered', () async {
    final id = await product('BS-2');
    await db.productsDao.replaceModifiers(id, [
      (
        name: 'Topping',
        options: [(name: 'Telur', priceDelta: 3000.0)],
      ),
    ]);
    final groupId = (await db.productsDao.getModifierGroups(id)).single.id;
    await (db.update(db.productModifierOptions)
          ..where((o) => o.groupId.equals(groupId)))
        .write(const ProductModifierOptionsCompanion(isActive: Value(false)));

    // The product is still sellable: nothing is required, so the group just
    // disappears from the kasir rather than blocking the item.
    expect(await db.productsDao.getModifiersForProduct(id), isEmpty);
    // The group row itself is untouched — only its options went inactive.
    expect(await db.productsDao.getModifierGroups(id), hasLength(1));
  });

  test('an inactive group is hidden even with active options', () async {
    final id = await product('BS-3');
    await db.productsDao.replaceModifiers(id, [
      (
        name: 'Topping',
        options: [(name: 'Telur', priceDelta: 3000.0)],
      ),
    ]);
    await (db.update(db.productModifierGroups)
          ..where((g) => g.productId.equals(id)))
        .write(const ProductModifierGroupsCompanion(isActive: Value(false)));

    expect(await db.productsDao.getModifiersForProduct(id), isEmpty);
    expect(await db.productsDao.getModifierGroups(id), isEmpty);
    // The option row survives: switching the group back on restores it.
    expect(await db.select(db.productModifierOptions).get(), hasLength(1));
  });

  test('saving again replaces the old groups instead of doubling them',
      () async {
    final id = await product('BS-4');
    await db.productsDao.replaceModifiers(id, [
      (
        name: 'Topping',
        options: [(name: 'Telur', priceDelta: 3000.0)],
      ),
    ]);
    await db.productsDao.replaceModifiers(id, [
      (
        name: 'Ekstra',
        options: [(name: 'Mie', priceDelta: 2000.0)],
      ),
    ]);

    final saved = await db.productsDao.getModifiersForProduct(id);
    expect(saved.map((m) => m.group.name), ['Ekstra']);
    expect(saved.single.options.single.name, 'Mie');
    // The old option rows are gone, not orphaned.
    expect(await db.select(db.productModifierOptions).get(), hasLength(1));
  });

  test('a modifier belongs to one product only', () async {
    final bakso = await product('BS-5');
    final es = await product('ES-1', 'Es Teh');
    await db.productsDao.replaceModifiers(bakso, [
      (
        name: 'Topping',
        options: [(name: 'Telur', priceDelta: 3000.0)],
      ),
    ]);

    expect(await db.productsDao.getModifiersForProduct(es), isEmpty);
  });

  test('a factory reset clears modifiers before their products', () async {
    final id = await product('BS-6');
    await db.productsDao.replaceModifiers(id, [
      (
        name: 'Topping',
        options: [(name: 'Telur', priceDelta: 3000.0)],
      ),
    ]);

    await db.eraseAllData();

    expect(await db.select(db.productModifierOptions).get(), isEmpty);
    expect(await db.select(db.productModifierGroups).get(), isEmpty);
    expect(await db.select(db.products).get(), isEmpty);
  });
}

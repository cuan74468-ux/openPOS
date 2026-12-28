import 'package:drift/drift.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/database/tables/categories_table.dart';
import 'package:pos_app/core/database/tables/product_components_table.dart';
import 'package:pos_app/core/database/tables/product_taxes_table.dart';
import 'package:pos_app/core/database/tables/product_variant_groups_table.dart';
import 'package:pos_app/core/database/tables/product_modifier_groups_table.dart';
import 'package:pos_app/core/database/tables/product_modifier_options_table.dart';
import 'package:pos_app/core/database/tables/product_variant_options_table.dart';
import 'package:pos_app/core/database/tables/products_table.dart';

part 'products_dao.g.dart';

@DriftAccessor(
  tables: [
    Products,
    ProductComponents,
    ProductTaxes,
    Categories,
    ProductVariantGroups,
    ProductVariantOptions,
    ProductModifierGroups,
    ProductModifierOptions,
  ],
)
class ProductsDao extends DatabaseAccessor<AppDatabase>
    with _$ProductsDaoMixin {
  ProductsDao(super.db);

  // ── Watch ──────────────────────────────────────────────────────────────

  Stream<List<Product>> watchAll() =>
      (select(products)..where((p) => p.isActive.equals(true))).watch();

  /// POS-facing stream: excludes soft-deleted AND hidden-in-pos products.
  Stream<List<Product>> watchAllForPos() => (select(products)
        ..where((p) => p.isActive.equals(true) & p.isHiddenInPos.equals(false)))
      .watch();

  Stream<List<Product>> watchByCategory(int categoryId) => (select(products)
        ..where(
            (p) => p.categoryId.equals(categoryId) & p.isActive.equals(true)))
      .watch();

  // ── Read ───────────────────────────────────────────────────────────────

  Future<Product?> getBySku(String sku) =>
      (select(products)..where((p) => p.sku.equals(sku))).getSingleOrNull();

  Future<Product?> getById(int id) =>
      (select(products)..where((p) => p.id.equals(id))).getSingleOrNull();

  // SKU and barcode share one namespace at the till. Never guess if
  // multiple sellable products point at the same label.
  Future<List<Product>> scanMatches(String code) async {
    final key = code.trim();
    if (key.isEmpty) return [];
    return (select(products)
          ..where((p) =>
              p.isActive.equals(true) &
              p.isHiddenInPos.equals(false) &
              (p.barcode.trim().equals(key) | p.sku.trim().equals(key)))
          ..limit(2))
        .get();
  }

  Future<Product?> findByScan(String code) async {
    final found = await scanMatches(code);
    return found.length == 1 ? found.first : null;
  }

  Future<bool> codeTaken(String code, {int? except}) async {
    final key = code.trim();
    if (key.isEmpty) return false;
    final q = select(products)
      ..where((p) => p.barcode.trim().equals(key) | p.sku.trim().equals(key))
      ..limit(1);
    if (except != null) q.where((p) => p.id.equals(except).not());
    return await q.getSingleOrNull() != null;
  }

  Future<int> upsert(ProductsCompanion entry) =>
      into(products).insertOnConflictUpdate(entry);

  /// Targeted update for edit mode — only touches columns present in [companion].
  Future<void> updateProduct(int id, ProductsCompanion companion) =>
      (update(products)..where((p) => p.id.equals(id))).write(companion);

  /// Soft-delete: sets is_active = false. Hard deletes break order history.
  Future<void> softDelete(int id) async {
    await (update(products)..where((p) => p.id.equals(id)))
        .write(const ProductsCompanion(isActive: Value(false)));
  }

  /// Deduct stock on sale and return the units actually removed, so the
  /// caller can log exactly what changed (0 = nothing to log).
  ///
  /// Only deducts when stock is being counted (stock_quantity > 0); a value
  /// of 0 without the out-of-stock flag means "untracked / unlimited" and is
  /// never touched. Stock never goes below 0, and a tracked product that
  /// reaches 0 is flagged out of stock — otherwise selling the last unit
  /// would silently turn it into an unlimited product.
  /// Adds [quantity] units to a product's stock (a production batch). A
  /// product that was marked out of stock comes back on the shelf.
  Future<void> addStock(int productId, int quantity) async {
    if (quantity <= 0) return;
    final product = await getById(productId);
    if (product == null) return;
    final now = product.stockQuantity + quantity;
    await (update(products)..where((p) => p.id.equals(productId))).write(
      ProductsCompanion(
        stockQuantity: Value(now),
        isOutOfStock: now > 0 ? const Value(false) : const Value.absent(),
      ),
    );
  }

  Future<int> deductStock(int productId, int quantity) async {
    final product = await getById(productId);
    if (product == null || quantity <= 0 || product.stockQuantity <= 0) {
      return 0;
    }
    final taken =
        quantity < product.stockQuantity ? quantity : product.stockQuantity;
    final left = product.stockQuantity - taken;
    await (update(products)..where((p) => p.id.equals(productId))).write(
      ProductsCompanion(
        stockQuantity: Value(left),
        isOutOfStock: left == 0 ? const Value(true) : const Value.absent(),
      ),
    );
    return taken;
  }

  /// Put [quantity] units back after a void or refund and return the units
  /// actually added (0 = nothing to log).
  ///
  /// Untracked products (stock 0, not flagged out of stock) are left alone:
  /// the sale never deducted from them, and giving them a quantity would
  /// start capping an unlimited product. A product that had sold out
  /// (nothing left) becomes sellable again; a product the owner flagged out
  /// of stock while it still had units keeps the flag.
  Future<int> restock(int productId, int quantity) async {
    final product = await getById(productId);
    if (product == null || quantity <= 0) return 0;
    final untracked = product.stockQuantity == 0 && !product.isOutOfStock;
    if (untracked) return 0;
    final hadNone = product.stockQuantity <= 0;
    final base = hadNone ? 0 : product.stockQuantity;
    await (update(products)..where((p) => p.id.equals(productId))).write(
      ProductsCompanion(
        stockQuantity: Value(base + quantity),
        isOutOfStock: hadNone ? const Value(false) : const Value.absent(),
      ),
    );
    return quantity;
  }

  /// A stock correction is different from a sale. Never retain prepared
  /// portions that were removed in a recount, even after a later refill.
  Future<void> setStock(int productId, int quantity) => setStockState(productId,
      stockQuantity: quantity, isOutOfStock: quantity <= 0);

  Future<void> setStockState(
    int productId, {
    required int stockQuantity,
    required bool isOutOfStock,
  }) =>
      transaction(() async {
        final key = 'prepared_units:$productId';
        final previous = await getById(productId);
        final prepared =
            int.tryParse(await attachedDatabase.settingsByKey(key) ?? '') ?? 0;
        final bound = (previous?.stockQuantity ?? 0)
            .clamp(0, stockQuantity < 0 ? 0 : stockQuantity);
        if (prepared > bound) {
          await attachedDatabase.setSetting(key, bound.toString());
        }
        await (update(products)..where((p) => p.id.equals(productId))).write(
            ProductsCompanion(
                stockQuantity: Value(stockQuantity),
                isOutOfStock: Value(isOutOfStock)));
      });

  // ── Composite components ────────────────────────────────────────────────

  Future<List<ProductComponent>> getComponents(int compositeId) =>
      (select(productComponents)
            ..where((c) => c.compositeProductId.equals(compositeId)))
          .get();

  Future<void> replaceComponents(
      int compositeId, List<ProductComponentsCompanion> entries) async {
    await (delete(productComponents)
          ..where((c) => c.compositeProductId.equals(compositeId)))
        .go();
    if (entries.isNotEmpty) {
      await batch((b) => b.insertAll(productComponents, entries));
    }
  }

  // ── Product variants (schema 17) ───────────────────────────────────────

  /// Active variant groups of one product, with their active options.
  Future<List<ProductVariantGroup>> getVariantGroups(int productId) =>
      (select(productVariantGroups)
            ..where(
                (g) => g.productId.equals(productId) & g.isActive.equals(true))
            ..orderBy([(g) => OrderingTerm(expression: g.id)]))
          .get();

  Future<List<ProductVariantOption>> getVariantOptions(int groupId) =>
      (select(productVariantOptions)
            ..where((o) => o.groupId.equals(groupId) & o.isActive.equals(true))
            ..orderBy([(o) => OrderingTerm(expression: o.id)]))
          .get();

  /// Every active group of [productId] paired with its active options.
  /// A group with no active option is left out: nothing to pick there.
  Future<
      List<
          ({
            ProductVariantGroup group,
            List<ProductVariantOption> options
          })>> getVariantsForProduct(int productId) async {
    final groups = await getVariantGroups(productId);
    final result =
        <({ProductVariantGroup group, List<ProductVariantOption> options})>[];
    for (final g in groups) {
      final options = await getVariantOptions(g.id);
      if (options.isNotEmpty) result.add((group: g, options: options));
    }
    return result;
  }

  /// Replaces a product's variant groups and options with [groups].
  Future<void> replaceVariants(
      int productId,
      List<
              ({
                String name,
                List<({String name, double priceDelta})> options,
              })>
          groups) async {
    final old = await (select(productVariantGroups)
          ..where((g) => g.productId.equals(productId)))
        .get();
    for (final g in old) {
      await (delete(productVariantOptions)
            ..where((o) => o.groupId.equals(g.id)))
          .go();
    }
    await (delete(productVariantGroups)
          ..where((g) => g.productId.equals(productId)))
        .go();
    for (final g in groups) {
      final groupId = await into(productVariantGroups).insert(
          ProductVariantGroupsCompanion.insert(
              productId: productId, name: g.name));
      for (final o in g.options) {
        await into(productVariantOptions).insert(
            ProductVariantOptionsCompanion.insert(
                groupId: groupId,
                name: o.name,
                priceDelta: Value(o.priceDelta)));
      }
    }
  }

  // ── Product modifiers / toppings (schema 18) ───────────────────────────

  /// Active modifier groups of one product, with their active options.
  Future<List<ProductModifierGroup>> getModifierGroups(int productId) =>
      (select(productModifierGroups)
            ..where(
                (g) => g.productId.equals(productId) & g.isActive.equals(true))
            ..orderBy([(g) => OrderingTerm(expression: g.id)]))
          .get();

  Future<List<ProductModifierOption>> getModifierOptions(int groupId) =>
      (select(productModifierOptions)
            ..where((o) => o.groupId.equals(groupId) & o.isActive.equals(true))
            ..orderBy([(o) => OrderingTerm(expression: o.id)]))
          .get();

  /// Every active group of [productId] paired with its active options.
  /// Unlike a variant, a group with no active option is not offered at all,
  /// but the others still are: nothing here is required.
  Future<
      List<
          ({
            ProductModifierGroup group,
            List<ProductModifierOption> options
          })>> getModifiersForProduct(int productId) async {
    final groups = await getModifierGroups(productId);
    final result =
        <({ProductModifierGroup group, List<ProductModifierOption> options})>[];
    for (final g in groups) {
      final options = await getModifierOptions(g.id);
      if (options.isNotEmpty) result.add((group: g, options: options));
    }
    return result;
  }

  /// Replaces a product's modifier groups and options with [groups].
  Future<void> replaceModifiers(
      int productId,
      List<
              ({
                String name,
                List<({String name, double priceDelta})> options,
              })>
          groups) async {
    final old = await (select(productModifierGroups)
          ..where((g) => g.productId.equals(productId)))
        .get();
    for (final g in old) {
      await (delete(productModifierOptions)
            ..where((o) => o.groupId.equals(g.id)))
          .go();
    }
    await (delete(productModifierGroups)
          ..where((g) => g.productId.equals(productId)))
        .go();
    for (final g in groups) {
      final groupId = await into(productModifierGroups).insert(
          ProductModifierGroupsCompanion.insert(
              productId: productId, name: g.name));
      for (final o in g.options) {
        await into(productModifierOptions).insert(
            ProductModifierOptionsCompanion.insert(
                groupId: groupId,
                name: o.name,
                priceDelta: Value(o.priceDelta)));
      }
    }
  }

  // ── Categories ──────────────────────────────────────────────────────────

  Stream<List<Category>> watchAllCategories() => (select(categories)
        ..orderBy([
          (c) => OrderingTerm(expression: c.sortOrder),
          (c) => OrderingTerm(expression: c.name),
        ]))
      .watch();

  Future<List<Category>> getAllCategories() => select(categories).get();

  Future<int> upsertCategory(CategoriesCompanion entry) =>
      into(categories).insertOnConflictUpdate(entry);

  Future<int> deleteCategory(int id) =>
      (delete(categories)..where((c) => c.id.equals(id))).go();
}

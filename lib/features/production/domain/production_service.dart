import 'package:pos_app/features/production/domain/batch_stock.dart';
import 'package:drift/drift.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/services/audit_service.dart';

/// Why a production or waste entry cannot be recorded, or null when it can.
String? productionProblem(
    {required String kind, required double quantity, required String reason}) {
  if (kind != 'produce' && kind != 'waste') return 'Jenis tidak dikenal: $kind';
  if (!quantity.isFinite || !(quantity > 0)) {
    return 'Jumlah harus lebih dari nol.';
  }
  if (kind == 'produce' && quantity != quantity.truncateToDouble()) {
    return 'Gunakan porsi utuh.';
  }
  if (kind == 'waste' && reason.trim().isEmpty) {
    return 'Isi alasan susut.';
  }
  return null;
}

/// Production and waste (BLP-18b). Each call is one transaction.
class ProductionService {
  ProductionService(this.db, this.audit);
  final AppDatabase db;
  final AuditService audit;

  /// Makes [portions] of a product: each portion uses its recipe, taken from
  /// the ingredients on the shelf. Refused (and nothing changes) when any
  /// ingredient is short, so a batch is never recorded half-made.
  Future<void> produce({
    required int productId,
    required double portions,
    DateTime? at,
  }) async {
    final problem =
        productionProblem(kind: 'produce', quantity: portions, reason: '');
    if (problem != null) throw ArgumentError(problem);
    await db.transaction(() async {
      final product = await db.productsDao.getById(productId);
      if (product == null || !product.isActive) {
        throw StateError('Produk #$productId tidak ada.');
      }
      final recipe = await db.ingredientsDao.recipeFor(productId);
      if (product.isComposite || recipe.isEmpty) {
        throw StateError('Pilih produk biasa dengan resep.');
      }
      final prior = await preparedUnits(db, productId);
      var unitCost = 0.0;
      var costKnown = true;
      // Check first, then take: an ingredient short for the batch refuses the
      // whole batch before anything is written.
      for (final line in recipe) {
        final ing = await db.ingredientsDao.getIngredient(line.ingredientId);
        final need = line.quantity * portions;
        if (ing == null ||
            !need.isFinite ||
            need <= 0 ||
            ing.stockQuantity + 1e-9 < need) {
          throw StateError(
              'Bahan kurang: ${ing?.name ?? 'tidak dikenal'} (perlu $need).');
        }
        unitCost += ing.costPerUnit * line.quantity;
        if (ing.costPerUnit <= 0) costKnown = false;
      }
      for (final line in recipe) {
        final need = line.quantity * portions;
        final taken =
            await db.ingredientsDao.takeIngredient(line.ingredientId, need);
        if (need - taken > 1e-9) {
          throw StateError('Bahan tidak cukup untuk produksi.');
        }
      }
      await db.productsDao.addStock(productId, portions.round());
      await addPrepared(
          db,
          productId,
          prior.clamp(0, product.stockQuantity < 0 ? 0 : product.stockQuantity),
          portions.round(),
          costKnown ? unitCost : null);
      await db
          .into(db.productionEntries)
          .insert(ProductionEntriesCompanion.insert(
            kind: 'produce',
            productId: Value(productId),
            quantity: portions,
            createdAt: at == null ? const Value.absent() : Value(at),
          ));
      await audit.log(
        entityType: 'production',
        entityId: productId,
        action: 'produce',
        newValue: {'portions': portions},
        at: at,
      );
    });
  }

  /// Writes off [quantity] of an ingredient (spoiled, dropped). Never more
  /// than is on the shelf; the reason is required.
  Future<double> wasteIngredient({
    required int ingredientId,
    required double quantity,
    required String reason,
    DateTime? at,
  }) async {
    final problem =
        productionProblem(kind: 'waste', quantity: quantity, reason: reason);
    if (problem != null) throw ArgumentError(problem);
    return db.transaction(() async {
      final wasted =
          await db.ingredientsDao.takeIngredient(ingredientId, quantity);
      await db
          .into(db.productionEntries)
          .insert(ProductionEntriesCompanion.insert(
            kind: 'waste',
            ingredientId: Value(ingredientId),
            quantity: wasted,
            reason: Value(reason.trim()),
            createdAt: at == null ? const Value.absent() : Value(at),
          ));
      await audit.log(
        entityType: 'ingredient',
        entityId: ingredientId,
        action: 'waste',
        newValue: {'quantity': wasted},
        metadata: {'reason': reason.trim()},
        at: at,
      );
      return wasted;
    });
  }

  /// Entries in [from, to], newest first (the production report).
  Future<List<ProductionEntry>> entriesInPeriod(DateTime from, DateTime to) =>
      (db.select(db.productionEntries)
            ..where((e) =>
                e.createdAt.isBiggerOrEqualValue(from) &
                e.createdAt.isSmallerOrEqualValue(to))
            ..orderBy([(e) => OrderingTerm.desc(e.createdAt)]))
          .get();
}

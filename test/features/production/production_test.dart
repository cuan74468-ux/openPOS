import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/services/audit_service.dart';
import 'package:pos_app/features/production/domain/production_service.dart';

import '../../_support/sales.dart';
import '../../_support/test_db.dart';

/// BLP-18b: production batches and waste. A batch uses its recipe and is
/// refused as a whole when an ingredient is short; a waste needs a reason
/// and never takes more than is on the shelf.
void main() {
  late AppDatabase db;
  late AuditService audit;
  late ProductionService svc;
  late int bakso;
  late int daging;
  late int mie;

  setUp(() async {
    db = openInMemoryDatabase();
    audit = AuditService(db);
    svc = ProductionService(db, audit);
    daging = await db.ingredientsDao.insertIngredient(IngredientsCompanion.insert(
        name: 'Daging', unit: const Value('gram'), stockQuantity: const Value(300)));
    mie = await db.ingredientsDao.insertIngredient(IngredientsCompanion.insert(
        name: 'Mie', unit: const Value('gram'), stockQuantity: const Value(200)));
    bakso = await seedProduct(db, sku: 'BS', stock: 0, price: 20000);
    await db.ingredientsDao.setRecipe(bakso, [
      RecipeItemsCompanion.insert(productId: bakso, ingredientId: daging, quantity: 100),
      RecipeItemsCompanion.insert(productId: bakso, ingredientId: mie, quantity: 50),
    ]);
  });
  tearDown(() => db.close());

  Future<int> stockOf(int id) async =>
      (await db.productsDao.getById(id))!.stockQuantity;

  group('validation', () {
    test('a waste needs a reason', () {
      expect(productionProblem(kind: 'waste', quantity: 1, reason: '  '),
          isNotNull);
      expect(productionProblem(kind: 'waste', quantity: 1, reason: 'basi'),
          isNull);
    });

    test('quantity must be above zero', () {
      expect(productionProblem(kind: 'produce', quantity: 0, reason: ''),
          isNotNull);
      expect(productionProblem(kind: 'produce', quantity: -1, reason: ''),
          isNotNull);
    });

    test('unknown kind is refused', () {
      expect(productionProblem(kind: 'jual', quantity: 1, reason: ''),
          isNotNull);
    });
  });

  group('produce', () {
    test('two portions use the recipe twice and add two to the stock',
        () async {
      await svc.produce(productId: bakso, portions: 2);
      expect(await stockOf(bakso), 2);
      expect((await db.ingredientsDao.getIngredient(daging))!.stockQuantity, 100);
      expect((await db.ingredientsDao.getIngredient(mie))!.stockQuantity, 100);
      final entries = await db.select(db.productionEntries).get();
      expect(entries.single.kind, 'produce');
    });

    test('a batch short of one ingredient is refused and nothing changes',
        () async {
      // 4 portions need 400 g beef but only 300 g is there.
      await expectLater(svc.produce(productId: bakso, portions: 4),
          throwsA(isA<StateError>()));
      expect(await stockOf(bakso), 0);
      expect((await db.ingredientsDao.getIngredient(daging))!.stockQuantity, 300,
          reason: 'the noodles were not taken either');
      expect((await db.ingredientsDao.getIngredient(mie))!.stockQuantity, 200);
      expect(await db.select(db.productionEntries).get(), isEmpty);
    });

    test('a product out of stock comes back on the shelf after a batch',
        () async {
      await (db.update(db.products)..where((p) => p.id.equals(bakso))).write(
          const ProductsCompanion(isOutOfStock: Value(true)));
      await svc.produce(productId: bakso, portions: 1);
      expect((await db.productsDao.getById(bakso))!.isOutOfStock, isFalse);
    });
  });

  group('waste', () {
    test('a waste takes the amount and records the reason', () async {
      final wasted = await svc.wasteIngredient(
          ingredientId: daging, quantity: 50, reason: 'basi');
      expect(wasted, 50);
      expect((await db.ingredientsDao.getIngredient(daging))!.stockQuantity, 250);
      final log = await (db.select(db.auditLog)
            ..where((a) => a.action.equals('waste')))
          .getSingle();
      expect(log.metadata, contains('basi'));
    });

    test('a waste larger than the shelf takes only what is there', () async {
      final wasted = await svc.wasteIngredient(
          ingredientId: mie, quantity: 500, reason: 'tumpah');
      expect(wasted, 200);
      expect((await db.ingredientsDao.getIngredient(mie))!.stockQuantity, 0);
    });

    test('a waste without a reason is refused and writes nothing', () async {
      await expectLater(
        svc.wasteIngredient(ingredientId: daging, quantity: 10, reason: ''),
        throwsArgumentError,
      );
      expect((await db.ingredientsDao.getIngredient(daging))!.stockQuantity, 300);
      expect(await db.select(db.productionEntries).get(), isEmpty);
    });
  });
}

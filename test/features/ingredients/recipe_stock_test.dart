import 'package:pos_app/features/production/domain/production_service.dart';
import 'package:pos_app/features/returns/domain/process_return.dart';
import 'package:pos_app/features/returns/domain/void_order.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/services/audit_service.dart';
import 'package:pos_app/features/cart/data/place_order.dart';
import 'package:pos_app/features/cart/domain/cart_calculator.dart'
    show CartCalculator;
import 'package:pos_app/features/cart/domain/cart_calculator.dart';
import 'package:pos_app/features/cart/domain/cart_item.dart';
import 'package:pos_app/features/cart/domain/cart_session.dart';

import '../../_support/sales.dart';
import '../../_support/test_db.dart';

/// BLP-18a: raw materials and recipes. A sale of a product with a recipe
/// takes its ingredients per portion, never more than is on the shelf; a
/// product without a recipe sells exactly as before.
void main() {
  late AppDatabase db;
  late AuditService audit;
  late int bakso;
  late int tea;
  late int daging;
  late int mie;

  final session = CartSession(
    ticketNumber: 'T-1',
    openedAt: DateTime(2026, 12, 24),
    taxEnabled: false,
  );

  setUp(() async {
    db = openInMemoryDatabase();
    audit = AuditService(db);
    daging = await db.ingredientsDao.insertIngredient(
        IngredientsCompanion.insert(
            name: 'Daging sapi',
            unit: const Value('gram'),
            stockQuantity: const Value(1000)));
    mie = await db.ingredientsDao.insertIngredient(IngredientsCompanion.insert(
        name: 'Mie',
        unit: const Value('gram'),
        stockQuantity: const Value(500)));
    bakso = await seedProduct(db, sku: 'BS', stock: 100, price: 20000);
    tea = await seedProduct(db, sku: 'TEA', stock: 100, price: 5000);
    // One bowl of bakso uses 100 g beef and 50 g noodles.
    await db.ingredientsDao.setRecipe(bakso, [
      RecipeItemsCompanion.insert(
          productId: bakso, ingredientId: daging, quantity: 100),
      RecipeItemsCompanion.insert(
          productId: bakso, ingredientId: mie, quantity: 50),
    ]);
  });

  tearDown(() => db.close());

  CartItem item(int productId, double price, int qty) => CartItem(
      productId: productId,
      name: 'x',
      unitPrice: price,
      quantity: qty,
      isTaxable: false);

  Future<void> sell(List<CartItem> cart) => placeOrder(
        db,
        audit,
        cart: cart,
        summary: CartCalculator.compute(
          items: cart,
          session: session,
          selectedRates: const [],
        ),
        session: session,
        paymentMethod: 'cash',
        tenderedAmount: 0,
        trackStock: true,
      );

  test('a sale takes the recipe per portion', () async {
    await sell([item(bakso, 20000, 2)]);
    expect((await db.ingredientsDao.getIngredient(daging))!.stockQuantity, 800);
    expect((await db.ingredientsDao.getIngredient(mie))!.stockQuantity, 400);
  });

  test('an ingredient never goes below zero', () async {
    await db.ingredientsDao.insertIngredient(IngredientsCompanion.insert(
        name: 'Garam',
        unit: const Value('gram'),
        stockQuantity: const Value(30)));
    final garam = (await db.ingredientsDao.activeIngredients())
        .firstWhere((i) => i.name == 'Garam')
        .id;
    await db.ingredientsDao.setRecipe(tea, [
      RecipeItemsCompanion.insert(
          productId: tea, ingredientId: garam, quantity: 50),
    ]);
    await sell([item(tea, 5000, 1)]);
    expect((await db.ingredientsDao.getIngredient(garam))!.stockQuantity, 0,
        reason: 'only the 30 on the shelf is taken, not 50');
  });

  test('a product without a recipe moves no ingredient', () async {
    await sell([item(tea, 5000, 3)]);
    expect(
        (await db.ingredientsDao.getIngredient(daging))!.stockQuantity, 1000);
    expect((await db.ingredientsDao.getIngredient(mie))!.stockQuantity, 500);
  });

  test('the use is written to the audit log with the order', () async {
    await sell([item(bakso, 20000, 1)]);
    final uses = await (db.select(db.auditLog)
          ..where((a) => a.entityType.equals('ingredient')))
        .get();
    expect(uses, hasLength(2));
    expect(uses.every((u) => u.action == 'use'), isTrue);
    expect(uses.every((u) => (u.newValue ?? '').contains('order_id')), isTrue);
  });

  test('a recipe is replaced whole, and an empty one clears it', () async {
    await db.ingredientsDao.setRecipe(bakso, [
      RecipeItemsCompanion.insert(
          productId: bakso, ingredientId: daging, quantity: 10),
    ]);
    expect(await db.ingredientsDao.recipeFor(bakso), hasLength(1));
    await db.ingredientsDao.setRecipe(bakso, const []);
    expect(await db.ingredientsDao.recipeFor(bakso), isEmpty);
  });

  test('changed recipe: return stock once, even with a subsequent void',
      () async {
    await sell([item(bakso, 20000, 2)]);
    final id = (await db.select(db.orders).getSingle()).id;
    await db.ingredientsDao.setRecipe(bakso, []);
    await processReturn(db, audit,
        orderId: id,
        amount: 5000,
        restock: true,
        trackStock: true,
        reason: 'Batal sebagian');
    expect(
        (await db.ingredientsDao.getIngredient(daging))!.stockQuantity, 1000);
    await voidOrder(db, audit, orderId: id, reason: 'Batal', trackStock: true);
    expect((await db.ingredientsDao.getIngredient(mie))!.stockQuantity, 500);
    expect(
        (await db.ingredientsDao.getIngredient(daging))!.stockQuantity, 1000);
  });
  test('prepared stock is used once, including after a void', () async {
    await ProductionService(db, audit).produce(productId: bakso, portions: 2);
    await sell([item(bakso, 20000, 3)]);
    expect((await db.ingredientsDao.getIngredient(daging))!.stockQuantity, 700);
    final id = (await db.select(db.orders).getSingle()).id;
    await voidOrder(db, audit, orderId: id, reason: 'Batal', trackStock: true);
    expect((await db.ingredientsDao.getIngredient(daging))!.stockQuantity, 800);
    await sell([item(bakso, 20000, 2)]);
    expect((await db.ingredientsDao.getIngredient(daging))!.stockQuantity, 800);
  });

  test('bundle consumes ingredients once and snapshots full recipe cost',
      () async {
    await (db.update(db.ingredients)..where((i) => i.id.equals(daging)))
        .write(const IngredientsCompanion(costPerUnit: Value(100)));
    await (db.update(db.ingredients)..where((i) => i.id.equals(mie)))
        .write(const IngredientsCompanion(costPerUnit: Value(20)));
    final set =
        await seedProduct(db, sku: 'paket', composite: true, price: 40000);
    await db.productsDao.replaceComponents(set, [
      ProductComponentsCompanion.insert(
          compositeProductId: set,
          componentProductId: bakso,
          quantity: const Value(2))
    ]);
    await sell([item(set, 40000, 1)]);
    final id = (await db.select(db.orders).getSingle()).id;
    expect((await db.ordersDao.getItems(id)).single.unitCost, 22000);
    expect((await db.ingredientsDao.getIngredient(daging))!.stockQuantity, 800);
    await voidOrder(db, audit, orderId: id, reason: 'Batal', trackStock: true);
    expect(
        (await db.ingredientsDao.getIngredient(daging))!.stockQuantity, 1000);
  });
}

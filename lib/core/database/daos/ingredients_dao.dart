import 'package:drift/drift.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/database/tables/ingredients_table.dart';

part 'ingredients_dao.g.dart';

/// Raw materials and product recipes (BLP-18a).
@DriftAccessor(tables: [Ingredients, RecipeItems])
class IngredientsDao extends DatabaseAccessor<AppDatabase>
    with _$IngredientsDaoMixin {
  IngredientsDao(super.db);

  Future<int> insertIngredient(IngredientsCompanion entry) =>
      into(ingredients).insert(entry);

  Future<Ingredient?> getIngredient(int id) =>
      (select(ingredients)..where((i) => i.id.equals(id))).getSingleOrNull();

  Stream<List<Ingredient>> watchIngredients() => (select(ingredients)
        ..where((i) => i.isActive.equals(true))
        ..orderBy([(i) => OrderingTerm.asc(i.name)]))
      .watch();

  Future<List<Ingredient>> activeIngredients() => (select(ingredients)
        ..where((i) => i.isActive.equals(true))
        ..orderBy([(i) => OrderingTerm.asc(i.name)]))
      .get();

  /// Replaces a product's whole recipe with [lines] (or clears it when
  /// empty). One write, so a recipe is never half-saved.
  Future<void> setRecipe(int productId, List<RecipeItemsCompanion> lines) =>
      transaction(() async {
        await (delete(recipeItems)..where((r) => r.productId.equals(productId)))
            .go();
        if (lines.isNotEmpty) {
          await batch((b) => b.insertAll(recipeItems, lines));
        }
      });

  Future<List<RecipeItem>> recipeFor(int productId) =>
      (select(recipeItems)..where((r) => r.productId.equals(productId))).get();

  /// Takes [quantity] of an ingredient off the shelf, never more than is
  /// there, and returns how much was actually taken. The caller logs it.
  Future<double> takeIngredient(int ingredientId, double quantity) async {
    final row = await getIngredient(ingredientId);
    if (row == null || quantity <= 0 || row.stockQuantity <= 0) return 0;
    final taken =
        quantity < row.stockQuantity ? quantity : row.stockQuantity;
    final left = row.stockQuantity - taken;
    await (update(ingredients)..where((i) => i.id.equals(ingredientId)))
        .write(IngredientsCompanion(stockQuantity: Value(left)));
    return taken;
  }

  /// Puts [quantity] of an ingredient back (a void or a refund restocking
  /// the sale that took it).
  Future<void> returnIngredient(int ingredientId, double quantity) async {
    if (quantity <= 0) return;
    final row = await getIngredient(ingredientId);
    if (row == null) return;
    await (update(ingredients)..where((i) => i.id.equals(ingredientId)))
        .write(IngredientsCompanion(
            stockQuantity: Value(row.stockQuantity + quantity)));
  }
}

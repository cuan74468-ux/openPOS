import 'package:drift/drift.dart';

/// A raw material the shop buys and uses up (BLP-18a): flour, beef, cups.
///
/// Stock is in [unit] (gram, ml, pcs …) and never negative by a sale: a
/// sale that would take more than is left takes what is there and the
/// shortfall is shown on the stock screen, the same way product stock works.
/// [costPerUnit] is what one unit cost when it was last bought; a sale
/// snapshots it on the line so a later price change never rewrites a past
/// profit.
class Ingredients extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get unit => text().withDefault(const Constant('pcs'))();
  RealColumn get stockQuantity => real().withDefault(const Constant(0.0))();
  RealColumn get costPerUnit => real().withDefault(const Constant(0.0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt =>
      dateTime().withDefault(currentDateAndTime)();
}

/// One line of a product's recipe (BLP-18a): how much of an ingredient one
/// portion of the product uses. A product with no rows here sells exactly as
/// before; stock for it is still counted on the product.
@TableIndex(name: 'idx_recipe_items_product', columns: {#productId})
class RecipeItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get productId => integer()();
  IntColumn get ingredientId => integer().references(Ingredients, #id)();
  RealColumn get quantity => real()();
}

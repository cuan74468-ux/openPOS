import 'package:drift/drift.dart';

/// One production or waste entry (BLP-18b).
///
/// kind: 'produce' (a batch of a product is made, using its recipe and
/// adding [quantity] portions to the product's stock) or 'waste' (ingredients
/// or product lost: spoiled, dropped, over-made). [ingredientId] is set for a
/// waste of raw material; [productId] for a produce or a waste of a product.
/// [reason] is required for a waste so the report can say why.
@TableIndex(name: 'idx_production_created_at', columns: {#createdAt})
class ProductionEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get kind => text()();
  IntColumn get productId => integer().nullable()();
  IntColumn get ingredientId => integer().nullable()();
  RealColumn get quantity => real()();
  TextColumn get reason => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt =>
      dateTime().withDefault(currentDateAndTime)();
}

import 'package:drift/drift.dart';

import 'package:pos_app/core/database/tables/products_table.dart';

/// Grup varian untuk satu produk, mis. "Ukuran" atau "Level Pedas".
///
/// Satu produk dapat punya beberapa grup; di kasir, setiap grup aktif
/// mewajibkan pemilihan satu opsi sebelum item masuk keranjang
/// (lihat docs/fitur-varian-desain.md).
@TableIndex(name: 'idx_variant_groups_product', columns: {#productId})
class ProductVariantGroups extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get productId => integer().references(Products, #id)();
  TextColumn get name => text()();
  BoolColumn get isActive =>
      boolean().withDefault(const Constant(true))();
}

import 'package:drift/drift.dart';

import 'package:pos_app/core/database/tables/products_table.dart';

/// Grup penambah (modifier) untuk satu produk, mis. "Topping" atau
/// "Level kuah".
///
/// Beda dari varian: grup varian mewajibkan satu pilihan sebelum item masuk
/// keranjang, sedangkan grup penambah boleh dilewati dan boleh dipilih lebih
/// dari satu opsi (lihat docs/fitur-modifier-desain.md).
@TableIndex(name: 'idx_modifier_groups_product', columns: {#productId})
class ProductModifierGroups extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get productId => integer().references(Products, #id)();
  TextColumn get name => text()();
  BoolColumn get isActive =>
      boolean().withDefault(const Constant(true))();
}

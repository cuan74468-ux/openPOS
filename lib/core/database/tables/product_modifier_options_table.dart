import 'package:drift/drift.dart';

import 'package:pos_app/core/database/tables/product_modifier_groups_table.dart';

/// Opsi penambah di dalam satu grup, mis. "Telur" atau "Bakso tambahan".
///
/// [priceDelta] ditambahkan ke harga dasar produk saat opsi dipilih
/// (boleh 0 atau negatif, mis. tanpa sayur lebih murah).
@TableIndex(name: 'idx_modifier_options_group', columns: {#groupId})
class ProductModifierOptions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get groupId =>
      integer().references(ProductModifierGroups, #id)();
  TextColumn get name => text()();
  RealColumn get priceDelta =>
      real().withDefault(const Constant(0.0))();
  BoolColumn get isActive =>
      boolean().withDefault(const Constant(true))();
}

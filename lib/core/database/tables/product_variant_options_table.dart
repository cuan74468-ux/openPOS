import 'package:drift/drift.dart';

import 'package:pos_app/core/database/tables/product_variant_groups_table.dart';

/// Opsi di dalam satu grup varian, mis. "Kecil" / "Besar".
///
/// [priceDelta] ditambahkan ke harga dasar produk saat opsi dipilih
/// (boleh 0 atau negatif, mis. ukuran kecil lebih murah).
@TableIndex(name: 'idx_variant_options_group', columns: {#groupId})
class ProductVariantOptions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get groupId =>
      integer().references(ProductVariantGroups, #id)();
  TextColumn get name => text()();
  RealColumn get priceDelta =>
      real().withDefault(const Constant(0.0))();
  BoolColumn get isActive =>
      boolean().withDefault(const Constant(true))();
}

import 'package:drift/drift.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/database/tables/vouchers_table.dart';

part 'vouchers_dao.g.dart';

/// Vouchers and their uses (BLP-23).
@DriftAccessor(tables: [Vouchers, VoucherRedemptions])
class VouchersDao extends DatabaseAccessor<AppDatabase>
    with _$VouchersDaoMixin {
  VouchersDao(super.db);

  Future<Voucher?> byCode(String code) => (select(vouchers)
        ..where((v) => v.code.equals(code.trim().toUpperCase())))
      .getSingleOrNull();

  Future<Voucher?> getById(int id) =>
      (select(vouchers)..where((v) => v.id.equals(id))).getSingleOrNull();

  Stream<List<Voucher>> watchAll() => (select(vouchers)
        ..orderBy([(v) => OrderingTerm.asc(v.code)]))
      .watch();

  Future<int> insertVoucher(VouchersCompanion entry) =>
      into(vouchers).insert(entry);

  Future<void> setActive(int id, bool active) =>
      (update(vouchers)..where((v) => v.id.equals(id)))
          .write(VouchersCompanion(isActive: Value(active)));

  Future<int> usesOf(int voucherId) async =>
      (await (select(voucherRedemptions)
                ..where((r) => r.voucherId.equals(voucherId)))
              .get())
          .length;

  Future<int> insertRedemption(VoucherRedemptionsCompanion entry) =>
      into(voucherRedemptions).insert(entry);

  /// Uses of every voucher in one go: voucherId → uses.
  Future<Map<int, int>> usesByVoucher() async {
    final rows = await customSelect(
      'SELECT voucher_id, COUNT(*) AS c FROM voucher_redemptions '
      'GROUP BY voucher_id',
      readsFrom: {voucherRedemptions},
    ).get();
    return {
      for (final r in rows)
        r.read<int>('voucher_id'): r.read<int>('c'),
    };
  }
}

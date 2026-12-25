import 'package:drift/drift.dart';

import 'package:pos_app/core/database/tables/orders_table.dart';

/// A discount code the shop hands out (BLP-23): "HEMAT10" takes 10% off, or
/// "POTONG5000" takes 5 000 off an order of at least [minSpend].
///
/// kind: 'percent' (value is a percentage) or 'amount' (value is money).
/// A voucher is usable while it is active, inside its dates (when set) and
/// under [maxUses] (when above zero). The code is stored upper-case, the
/// way the cashier types it.
@TableIndex(name: 'idx_vouchers_code', columns: {#code}, unique: true)
class Vouchers extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get code => text()();
  TextColumn get kind => text()();
  RealColumn get value => real()();
  RealColumn get minSpend => real().withDefault(const Constant(0.0))();
  IntColumn get maxUses => integer().withDefault(const Constant(0))();
  DateTimeColumn get validFrom => dateTime().nullable()();
  DateTimeColumn get validUntil => dateTime().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt =>
      dateTime().withDefault(currentDateAndTime)();
}

/// One use of a voucher on a sale (BLP-23). Rows are counted for the use
/// limit and kept for the report.
@TableIndex(name: 'idx_voucher_redemptions_voucher', columns: {#voucherId})
class VoucherRedemptions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get voucherId => integer().references(Vouchers, #id)();
  IntColumn get orderId => integer().references(Orders, #id)();
  RealColumn get discount => real()();
  DateTimeColumn get createdAt =>
      dateTime().withDefault(currentDateAndTime)();
}

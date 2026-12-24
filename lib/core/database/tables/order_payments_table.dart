import 'package:drift/drift.dart';

import 'package:pos_app/core/database/tables/orders_table.dart';

/// One payment line of a sale. A sale paid in one go has one row; a split
/// sale (cash + QRIS, say) has one row per method. The rows of an order add
/// up to its amount paid, so the drawer close and the per-method reports
/// read money from here instead of from `orders.payment_method`.
///
/// method: 'cash' | 'qris' | 'transfer' | 'card' (trimmed, lower-case).
/// amount: what this line counts toward the sale (never the change given back).
// Payment lines of one order: receipts, the drawer close, per-method reports.
@TableIndex(name: 'idx_order_payments_order_id', columns: {#orderId})
// Per-method reports walk payments by date through their order.
@TableIndex(name: 'idx_order_payments_method', columns: {#method})
class OrderPayments extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get orderId => integer().references(Orders, #id)();
  TextColumn get method => text()();
  RealColumn get amount => real()();
  DateTimeColumn get createdAt =>
      dateTime().withDefault(currentDateAndTime)();
}

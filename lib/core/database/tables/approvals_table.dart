import 'package:drift/drift.dart';

import 'package:pos_app/core/database/tables/orders_table.dart';

/// One void or refund that happened, with who asked and who approved it
/// (BLP-16b, Ketentuan 1.7).
///
/// Every void/refund writes a row, whatever its size: `approvedBy` is the
/// owner's name when the amount was above the shop's threshold (and the
/// owner's PIN was entered), or 'staf' when it was at or below it.
///
/// kind: 'void' | 'refund'.
// Tied to its order; shown in the daily report and the audit trail.
@TableIndex(name: 'idx_approvals_order_id', columns: {#orderId})
// The daily report walks approvals by the day they happened.
@TableIndex(name: 'idx_approvals_created_at', columns: {#createdAt})
class Approvals extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get orderId => integer().references(Orders, #id)();
  TextColumn get kind => text()();
  RealColumn get amount => real()();
  TextColumn get requestedBy =>
      text().withDefault(const Constant('staf'))();
  TextColumn get approvedBy =>
      text().withDefault(const Constant('staf'))();
  TextColumn get reason => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt =>
      dateTime().withDefault(currentDateAndTime)();
}

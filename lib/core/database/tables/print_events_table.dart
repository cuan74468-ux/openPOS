import 'package:drift/drift.dart';

import 'package:pos_app/core/database/tables/orders_table.dart';

/// One attempt to print an order's receipt (BLP-08c), so a reprint can be
/// traced: who asked, when, which kind and whether the printer took it.
///
/// kind: 'receipt' | 'copy' | 'kitchen' (the app writes 'receipt' now).
/// result: 'ok' | 'failed'.
class PrintEvents extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get orderId => integer().references(Orders, #id)();
  TextColumn get kind => text().withDefault(const Constant('receipt'))();
  DateTimeColumn get attemptedAt =>
      dateTime().withDefault(currentDateAndTime)();
  TextColumn get result => text().withDefault(const Constant('ok'))();
  TextColumn get note => text().withDefault(const Constant(''))();
}

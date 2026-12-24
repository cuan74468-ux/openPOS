import 'package:drift/drift.dart';

/// One person who works the till (BLP-16a).
///
/// The PIN is never stored as typed: only `pin_salt` (a random hex string)
/// and `pin_hash` (SHA-256 of the salt + PIN) are kept, so a copy of the
/// database never reveals a PIN.
///
/// role: 'owner' | 'staff'. Only an active owner's PIN approves a void or
/// refund above the shop's threshold.
class Staff extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get pinSalt => text()();
  TextColumn get pinHash => text()();
  TextColumn get role => text().withDefault(const Constant('staff'))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt =>
      dateTime().withDefault(currentDateAndTime)();
}

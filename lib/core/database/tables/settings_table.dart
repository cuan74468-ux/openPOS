import 'package:drift/drift.dart';

/// Default approval threshold for a void or a refund, in the shop's currency
/// (Ferry's decision, 23 Dec 2026): above this the owner's PIN is needed, at
/// or below it staff may do it. Stored in the [Settings] table under
/// [kApprovalThresholdKey] and changeable by the owner in Settings.
const double kDefaultApprovalThreshold = 100000;

/// The [Settings] key that holds the approval threshold.
const String kApprovalThresholdKey = 'approval_threshold';

/// Shop-level settings that live in the database (schema 23).
///
/// Kept in the database, not in the device boxes, so a backup carries them
/// and a report can read them: today the approval threshold for voids and
/// refunds (`approval_threshold`, default 100000, set by the owner in
/// Settings). Values are stored as text; the reader parses and falls back
/// to the default on anything it cannot read.
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

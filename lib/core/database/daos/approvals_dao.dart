import 'package:drift/drift.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/database/tables/approvals_table.dart';
import 'package:pos_app/core/database/tables/orders_table.dart';
import 'package:pos_app/core/database/tables/print_events_table.dart';
import 'package:pos_app/core/utils/money.dart';

part 'approvals_dao.g.dart';

/// Who approved each void and refund (BLP-16b), and the receipt print log
/// (BLP-08c).
@DriftAccessor(tables: [Approvals, PrintEvents, Orders])
class ApprovalsDao extends DatabaseAccessor<AppDatabase>
    with _$ApprovalsDaoMixin {
  ApprovalsDao(super.db);

  Future<int> insertApproval(ApprovalsCompanion entry) =>
      into(approvals).insert(entry);

  /// Every approval of one order, oldest first.
  Future<List<Approval>> forOrder(int orderId) => (select(approvals)
        ..where((a) => a.orderId.equals(orderId))
        ..orderBy([(a) => OrderingTerm.asc(a.id)]))
      .get();

  /// Approvals in [from, to] (inclusive), newest first — the report's list.
  Future<List<Approval>> inPeriod(DateTime from, DateTime to) =>
      (select(approvals)
            ..where((a) =>
                a.createdAt.isBiggerOrEqualValue(from) &
                a.createdAt.isSmallerOrEqualValue(to))
            ..orderBy([(a) => OrderingTerm.desc(a.createdAt)]))
          .get();

  /// Count and amount of voids and refunds in [from, to], split by who
  /// approved them: one row for 'staf' (at or below the threshold) and one
  /// per owner who approved. Empty when nothing happened.
  Future<List<({String approvedBy, String kind, int count, double amount})>>
      summaryInPeriod(DateTime from, DateTime to) async {
    final rows = await customSelect(
      'SELECT a.approved_by AS approved_by, a.kind AS kind, '
      '  COUNT(*) AS c, COALESCE(SUM(a.amount), 0.0) AS amount '
      'FROM approvals a '
      'WHERE a.created_at >= ? AND a.created_at <= ? '
      'GROUP BY 1, 2 '
      'ORDER BY 2, 1',
      variables: [Variable(from), Variable(to)],
      readsFrom: {approvals},
    ).get();
    return [
      for (final r in rows)
        (
          approvedBy: r.read<String>('approved_by'),
          kind: r.read<String>('kind'),
          count: r.read<int>('c'),
          amount: roundMoney(r.read<double>('amount')),
        ),
    ];
  }

  // ── Receipt print history (schema 26) ───────────────────────────────────

  Future<int> insertPrintEvent(PrintEventsCompanion entry) =>
      into(printEvents).insert(entry);

  /// Every print attempt of one order, oldest first.
  Future<List<PrintEvent>> printsForOrder(int orderId) =>
      (select(printEvents)
            ..where((p) => p.orderId.equals(orderId))
            ..orderBy([(p) => OrderingTerm.asc(p.id)]))
          .get();

  /// Prints in [from, to], newest first.
  Future<List<PrintEvent>> printsInPeriod(DateTime from, DateTime to) =>
      (select(printEvents)
            ..where((p) =>
                p.attemptedAt.isBiggerOrEqualValue(from) &
                p.attemptedAt.isSmallerOrEqualValue(to))
            ..orderBy([(p) => OrderingTerm.desc(p.attemptedAt)]))
          .get();
}

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/services/audit_service.dart';
import 'package:pos_app/core/utils/money.dart';
import 'package:pos_app/features/returns/domain/reverse_sale.dart';
import 'package:pos_app/features/staff/domain/approval_gate.dart';

/// Atomically voids a previously-completed order.
///
/// Puts back what the sale still owes the shelf (see [RestockPlan]: a
/// stock-linked order from its own adjustment rows, a CSV import nothing,
/// another legacy order its lines while [trackStock] is on), reverses the
/// order's loyalty points, flips the order status to `'voided'`, and writes
/// one audit-log entry. All inside a single transaction. Returns what was
/// actually put back, read inside it (it may differ from what the screen
/// showed when it opened).
///
/// No manager PIN gate and no typed confirmation: the order screen asks
/// "Void transaction?" with an optional reason.
///
/// Throws if the order doesn't exist or is not `completed` (already voided,
/// fully refunded, or still held).
Future<RestockResult> voidOrder(
  AppDatabase db,
  AuditService audit, {
  required int orderId,
  required String reason,
  required bool trackStock,
  /// The owner's PIN. Needed when the order's total is above the shop's
  /// approval threshold; ignored at or below it.
  String? ownerPin,
  /// Who asked for it (a staff name), recorded with the approval.
  String requestedBy = 'staf',
  /// When it happened. Omitted: the database's own clock (every till void).
  DateTime? at,
  /// Skip the owner-PIN gate. Only the sample-shop loader passes this: its
  /// sales are made up and no owner exists yet, so a changed threshold must
  /// never stop the demo from loading. Recorded as approved by 'contoh'.
  bool approvalBypass = false,
}) {
  return db.transaction(() async {
    final order = await db.ordersDao.getById(orderId);
    if (order == null) {
      throw StateError('Order #$orderId not found');
    }
    if (order.status != 'completed') {
      throw StateError(
          'Order #$orderId is already ${order.status} and cannot be voided');
    }
    // Above the threshold the owner's PIN is required; every void records
    // who approved it (BLP-16b). The sample shop's own loader may skip the
    // gate (no owner exists for a made-up shop); it is marked 'contoh'.
    final String approvedBy;
    if (approvalBypass) {
      approvedBy = 'contoh';
    } else {
      final problem =
          await approvalProblem(db, amount: order.total, ownerPin: ownerPin);
      if (problem != null) throw StateError(problem);
      approvedBy =
          await approverName(db, amount: order.total, ownerPin: ownerPin);
    }

    // Read inside the transaction: a concurrent refund can't restock twice.
    final plan = await readRestockPlan(db, order, trackStock: trackStock);
    final restocked = await applyRestock(db, order, plan,
        reasonCode: 'void', note: 'Void Order');
    await reverseLoyalty(db, order);

    await db.ordersDao.voidOrder(orderId, at: at);

    // The tip not yet handed back by a refund goes back with the void.
    final tipLeft = roundMoney(
        order.tipAmount - await db.ordersDao.refundedTipTotal(orderId));
    await recordApproval(db,
        orderId: orderId,
        kind: 'void',
        amount: order.total,
        requestedBy: requestedBy,
        approvedBy: approvedBy,
        reason: reason,
        at: at);
    await audit.orderVoided(orderId,
        reason: reason,
        tip: tipLeft > 0 ? tipLeft : 0,
        approvedBy: approvedBy);
    return restocked;
  });
}

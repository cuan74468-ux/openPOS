import 'package:drift/drift.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/features/staff/domain/staff_service.dart';

/// What the caller learned before the transaction: who approved and why.
///
/// [approvedBy] is the owner's name for an approval above the threshold,
/// or 'staf' when the amount was at or below it. [reason] is required and
/// never empty (the screens fill in "Tanpa alasan" when the cashier typed
/// nothing, as before).
class ApprovalDecision {
  const ApprovalDecision({
    required this.approvedBy,
    required this.reason,
    this.approvalNeeded = false,
  });

  final String approvedBy;
  final String reason;
  final bool approvalNeeded;
}

/// Why a void/refund may not go ahead, or null when it may.
///
/// The rule (Ketentuan 1.7): an amount above the shop's threshold needs an
/// active owner's PIN. At or below it, staff may do it — no PIN.
Future<String?> approvalProblem(
  AppDatabase db, {
  required double amount,
  required String? ownerPin,
}) async {
  final threshold = await ApprovalThreshold.read(db);
  if (!needsOwnerApproval(amount, threshold)) return null;
  final pin = ownerPin?.trim() ?? '';
  if (pin.isEmpty) {
    return 'Nominal di atas batas Rp ${threshold.toStringAsFixed(0)}: '
        'wajib PIN pemilik.';
  }
  final staff = StaffService(db);
  if (!await staff.hasOwner()) {
    return 'Belum ada pemilik yang terdaftar. Tambahkan pemilik di '
        'Pengaturan → Staf dan PIN terlebih dahulu.';
  }
  final owner = await staff.findByPin(pin, role: kRoleOwner);
  if (owner == null) return 'PIN pemilik tidak cocok.';
  return null;
}

/// The person who approved (owner name) or 'staf'.
Future<String> approverName(
  AppDatabase db, {
  required double amount,
  required String? ownerPin,
}) async {
  final threshold = await ApprovalThreshold.read(db);
  if (!needsOwnerApproval(amount, threshold)) return 'staf';
  final pin = ownerPin?.trim() ?? '';
  if (pin.isEmpty) return 'staf';
  final owner = await StaffService(db).findByPin(pin, role: kRoleOwner);
  return owner?.name ?? 'staf';
}

/// Records one approval row. Called inside the same transaction as the
/// void/refund, so an approval can never exist without its sale action.
Future<void> recordApproval(
  AppDatabase db, {
  required int orderId,
  required String kind,
  required double amount,
  required String requestedBy,
  required String approvedBy,
  required String reason,
  DateTime? at,
}) async {
  await db.approvalsDao.insertApproval(ApprovalsCompanion.insert(
    orderId: orderId,
    kind: kind,
    amount: amount,
    requestedBy: Value(requestedBy),
    approvedBy: Value(approvedBy),
    reason: Value(reason),
    createdAt: at == null ? const Value.absent() : Value(at),
  ));
}

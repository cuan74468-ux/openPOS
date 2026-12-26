import 'package:drift/drift.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/utils/money.dart';

/// Vouchers (BLP-23): codes the cashier types at checkout for a discount.
///
/// A voucher is usable while it is active, inside its dates (when set), under
/// its use limit (when above zero) and when the sale meets its minimum. The
/// discount is a percentage of the sale or a flat amount, never more than
/// the sale itself, and it is recorded as the order's discount so every
/// figure (tax, total, receipt) follows the existing discount rules.
class VoucherService {
  VoucherService(this.db);
  final AppDatabase db;

  /// Normalises a typed code the way it is stored: upper-case, trimmed.
  static String normalise(String code) => code.trim().toUpperCase();

  Future<Voucher?> byCode(String code) =>
      db.vouchersDao.byCode(normalise(code));

  Future<List<Voucher>> all() => db.vouchersDao.watchAll().first;

  Future<int> add({
    required String code,
    required String kind,
    required double value,
    double minSpend = 0,
    int maxUses = 0,
    DateTime? validFrom,
    DateTime? validUntil,
  }) async {
    final problem = voucherSpecProblem(
        code: code,
        kind: kind,
        value: value,
        minSpend: minSpend,
        maxUses: maxUses);
    if (problem != null) throw ArgumentError(problem);
    return db.vouchersDao.insertVoucher(VouchersCompanion.insert(
      code: normalise(code),
      kind: kind,
      value: value,
      minSpend: Value(minSpend),
      maxUses: Value(maxUses),
      validFrom: Value(validFrom),
      validUntil: Value(validUntil),
    ));
  }

  Future<void> setActive(int id, bool active) =>
      db.vouchersDao.setActive(id, active);

  Future<int> usesOf(int voucherId) => db.vouchersDao.usesOf(voucherId);

  /// Why [code] cannot be used for [subtotal] right now, or null when it can.
  /// [now] is the check's clock (the till's today).
  Future<String?> problem(String code, double subtotal, {DateTime? now}) async {
    final v = await byCode(code);
    if (v == null) return 'Kode voucher tidak ditemukan.';
    return voucherProblem(v, subtotal, uses: await usesOf(v.id), now: now);
  }

  /// The discount [code] gives on [subtotal], or null with the reason when
  /// it cannot be used. Never more than the sale and never negative.
  Future<({double discount, String? problem})> discountFor(
      String code, double subtotal,
      {DateTime? now}) async {
    final v = await byCode(code);
    if (v == null) {
      return (discount: 0.0, problem: 'Kode voucher tidak ditemukan.');
    }
    final why = voucherProblem(v, subtotal, uses: await usesOf(v.id), now: now);
    if (why != null) return (discount: 0.0, problem: why);
    return (discount: voucherDiscount(v, subtotal), problem: null);
  }

  /// Records one use against an order (inside the sale's own transaction).
  Future<void> redeem({
    required int voucherId,
    required int orderId,
    required double discount,
    DateTime? at,
  }) =>
      db.vouchersDao.insertRedemption(VoucherRedemptionsCompanion.insert(
        voucherId: voucherId,
        orderId: orderId,
        discount: roundMoney(discount),
        createdAt: at == null ? const Value.absent() : Value(at),
      ));
}

/// A voucher's own settings must make sense: a code, a known kind, a
/// positive value (a percentage at most 100), no negative minimum or limit.
String? voucherSpecProblem({
  required String code,
  required String kind,
  required double value,
  double minSpend = 0,
  int maxUses = 0,
}) {
  if (normaliseCode(code).isEmpty) return 'Kode voucher wajib diisi.';
  if (kind != 'percent' && kind != 'amount') {
    return 'Jenis voucher tidak dikenal: $kind';
  }
  if (!value.isFinite || !minSpend.isFinite) return 'Periksa nilai voucher.';
  if (!(value > 0)) return 'Nilai voucher harus lebih dari nol.';
  if (kind == 'percent' && value > 100) return 'Persen voucher paling 100.';
  if (minSpend < 0) return 'Minimal belanja tidak boleh negatif.';
  if (maxUses < 0) return 'Batas pakai tidak boleh negatif.';
  return null;
}

String normaliseCode(String code) => code.trim().toUpperCase();

/// Whether [v] can be used on a sale of [subtotal] with [uses] uses so far.
String? voucherProblem(Voucher v, double subtotal,
    {required int uses, DateTime? now}) {
  if (!v.isActive) return 'Voucher tidak aktif.';
  final at = now ?? DateTime.now();
  if (v.validFrom != null && at.isBefore(v.validFrom!)) {
    return 'Voucher belum berlaku.';
  }
  if (v.validUntil != null && at.isAfter(v.validUntil!)) {
    return 'Voucher sudah kedaluwarsa.';
  }
  if (v.maxUses > 0 && uses >= v.maxUses) {
    return 'Batas pakai voucher sudah habis.';
  }
  if (subtotal + 0.005 < v.minSpend) {
    return 'Minimal belanja belum terpenuhi.';
  }
  return null;
}

/// The money [v] takes off [subtotal]: a percentage or a flat amount, never
/// more than the sale, rounded to money.
double voucherDiscount(Voucher v, double subtotal) {
  if (subtotal <= 0) return 0;
  final raw = v.kind == 'percent' ? subtotal * v.value / 100 : v.value;
  final capped = raw > subtotal ? subtotal : raw;
  return roundMoney(capped < 0 ? 0 : capped);
}

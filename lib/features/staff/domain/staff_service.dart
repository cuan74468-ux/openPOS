import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/database/tables/settings_table.dart'
    show kApprovalThresholdKey, kDefaultApprovalThreshold;

export 'package:pos_app/core/database/tables/settings_table.dart'
    show kApprovalThresholdKey, kDefaultApprovalThreshold;

/// Roles a staff member may have.
const kRoleOwner = 'owner';
const kRoleStaff = 'staff';

/// The approval threshold as stored in the database settings row
/// ([Settings.kApprovalThresholdKey]). Missing or invalid means the default.
class ApprovalThreshold {
  static const String key = kApprovalThresholdKey;

  /// Reads the threshold from [db]. Never throws: a missing row, a broken
  /// value or a negative one falls back to [kDefaultApprovalThreshold].
  static Future<double> read(AppDatabase db) async {
    final row = await db.settingsByKey(key);
    final parsed = double.tryParse(row ?? '');
    if (parsed == null || parsed < 0) return kDefaultApprovalThreshold;
    return parsed;
  }

  /// Writes [value] into the settings row and returns the old value.
  static Future<double> write(AppDatabase db, double value) async {
    final old = await read(db);
    await db.setSetting(key, value.toStringAsFixed(2));
    return old;
  }
}

/// Generates a random salt for a PIN (16 bytes, hex).
String newPinSalt() {
  final rng = Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

/// SHA-256 of "salt:pin", hex. The PIN itself is never stored.
String hashPin(String pin, String salt) =>
    sha256.convert(utf8.encode('$salt:$pin')).toString();

/// What [StaffService.add] returns: the new row's id.
class StaffService {
  StaffService(this.db);
  final AppDatabase db;

  /// Adds a person. The PIN must be 4–8 digits; anything else is refused
  /// before a row is written.
  Future<int> add({
    required String name,
    required String pin,
    String role = kRoleStaff,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw ArgumentError('Nama staf wajib diisi.');
    checkPinFormat(pin);
    if (role != kRoleOwner && role != kRoleStaff) {
      throw ArgumentError('Peran tidak dikenal: $role');
    }
    final salt = newPinSalt();
    return db.into(db.staff).insert(StaffCompanion.insert(
          name: trimmed,
          pinSalt: salt,
          pinHash: hashPin(pin, salt),
          role: Value(role),
        ));
  }

  /// Changes a person's PIN.
  Future<void> setPin(int id, String pin) async {
    checkPinFormat(pin);
    final salt = newPinSalt();
    await (db.update(db.staff)..where((s) => s.id.equals(id)))
        .write(StaffCompanion(pinSalt: Value(salt), pinHash: Value(hashPin(pin, salt))));
  }

  /// Turns a person on or off. An inactive person's PIN no longer works.
  Future<void> setActive(int id, bool active) =>
      (db.update(db.staff)..where((s) => s.id.equals(id)))
          .write(StaffCompanion(isActive: Value(active)));

  /// Deletes a person. Their past approvals keep the name they had.
  Future<void> remove(int id) =>
      (db.delete(db.staff)..where((s) => s.id.equals(id))).go();

  Future<List<StaffData>> all({bool activeOnly = false}) {
    final q = db.select(db.staff)..orderBy([(s) => OrderingTerm.asc(s.id)]);
    if (activeOnly) q.where((s) => s.isActive.equals(true));
    return q.get();
  }

  /// The person whose active row matches [pin], or null. Owner rows are
  /// checked first so an owner PIN decides an approval when both could match.
  Future<StaffData?> findByPin(String pin, {String? role}) async {
    final rows = await all(activeOnly: true);
    final ordered = [
      ...rows.where((r) => r.role == kRoleOwner),
      ...rows.where((r) => r.role != kRoleOwner),
    ];
    for (final r in ordered) {
      if (role != null && r.role != role) continue;
      if (hashPin(pin, r.pinSalt) == r.pinHash) return r;
    }
    return null;
  }

  /// True when [pin] belongs to an active owner.
  Future<bool> isOwnerPin(String pin) async =>
      (await findByPin(pin, role: kRoleOwner)) != null;

  /// True when at least one active owner exists. Without one, an approval
  /// can never be given — the screens say so plainly.
  Future<bool> hasOwner() async =>
      (await all(activeOnly: true)).any((r) => r.role == kRoleOwner);
}

/// A PIN is 4 to 8 digits, nothing else.
void checkPinFormat(String pin) {
  if (!RegExp(r'^\d{4,8}$').hasMatch(pin)) {
    throw ArgumentError('PIN harus 4–8 angka.');
  }
}

/// Whether a void/refund of [amount] needs the owner's PIN under [threshold].
/// Above the threshold needs approval; at or below it does not.
bool needsOwnerApproval(double amount, double threshold) =>
    amount > threshold + 0.005;

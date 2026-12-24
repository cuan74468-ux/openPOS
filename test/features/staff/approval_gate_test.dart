import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/services/audit_service.dart';
import 'package:pos_app/features/returns/domain/process_return.dart';
import 'package:pos_app/features/returns/domain/void_order.dart';
import 'package:pos_app/features/staff/domain/approval_gate.dart';
import 'package:pos_app/features/staff/domain/staff_service.dart';

import '../../_support/sales.dart';
import '../../_support/test_db.dart';

/// BLP-16: the approval threshold for a void or a refund (Ketentuan 1.7).
/// Default 100 000, kept in the database settings table, changeable by the
/// owner. Above it the owner's PIN is required; at or below it staff may.
void main() {
  late AppDatabase db;
  late AuditService audit;
  late StaffService staff;

  setUp(() async {
    db = openInMemoryDatabase();
    audit = AuditService(db);
    staff = StaffService(db);
    await staff.add(name: 'Bu Sri', pin: '1234', role: kRoleOwner);
    await staff.add(name: 'Andi', pin: '5555', role: kRoleStaff);
  });

  tearDown(() => db.close());

  Future<int> sale(double total) async {
    final productId = await seedProduct(db, sku: 'P-$total', price: total);
    final id = await db.ordersDao.insertOrder(OrdersCompanion.insert(
      subtotal: total,
      total: total,
      paymentMethod: 'cash',
    ));
    await db.ordersDao.insertItems([
      OrderItemsCompanion.insert(
        orderId: id,
        productId: productId,
        productName: 'Barang',
        unitPrice: total,
        quantity: 1,
        lineTotal: total,
      ),
    ]);
    return id;
  }

  group('default threshold', () {
    test('the default is 100000 and lives in the settings table', () async {
      expect(await ApprovalThreshold.read(db), 100000);
      expect(await db.settingsByKey('approval_threshold'), isNotNull);
    });

    test('100000 is at the threshold: no owner PIN needed', () {
      expect(needsOwnerApproval(100000, 100000), isFalse);
      // Half a cent below the threshold is still at or below it.
      expect(needsOwnerApproval(100000.004, 100000), isFalse);
      // One cent above is above it.
      expect(needsOwnerApproval(100000.01, 100000), isTrue);
    });

    test('100001 is above the threshold: owner PIN needed', () {
      expect(needsOwnerApproval(100001, 100000), isTrue);
    });

    test('zero is never above the threshold', () {
      expect(needsOwnerApproval(0, 100000), isFalse);
    });
  });

  group('void gate', () {
    test('void of 100000 goes through with no owner PIN', () async {
      final id = await sale(100000);
      await voidOrder(db, audit, orderId: id, reason: 'salah input',
          trackStock: false);
      final order = await db.ordersDao.getById(id);
      expect(order!.status, 'voided');
      final rows = await db.approvalsDao.forOrder(id);
      expect(rows.single.approvedBy, 'staf');
      expect(rows.single.reason, 'salah input');
    });

    test('void of 100001 is refused without an owner PIN', () async {
      final id = await sale(100001);
      await expectLater(
        voidOrder(db, audit, orderId: id, reason: 'x', trackStock: false),
        throwsA(isA<StateError>()),
      );
      final order = await db.ordersDao.getById(id);
      expect(order!.status, 'completed', reason: 'nothing happened');
      expect(await db.approvalsDao.forOrder(id), isEmpty);
    });

    test('void of 100001 with the owner PIN records who approved', () async {
      final id = await sale(100001);
      await voidOrder(db, audit,
          orderId: id, reason: 'salah input', trackStock: false, ownerPin: '1234');
      final order = await db.ordersDao.getById(id);
      expect(order!.status, 'voided');
      final rows = await db.approvalsDao.forOrder(id);
      expect(rows.single.approvedBy, 'Bu Sri');
      expect(rows.single.kind, 'void');
      expect(rows.single.amount, 100001);
    });

    test('a staff PIN does not approve an owner-level void', () async {
      final id = await sale(100001);
      await expectLater(
        voidOrder(db, audit,
            orderId: id, reason: 'x', trackStock: false, ownerPin: '5555'),
        throwsA(isA<StateError>()),
      );
      expect((await db.ordersDao.getById(id))!.status, 'completed');
    });

    test('the audit log carries the approval and the reason', () async {
      final id = await sale(150000);
      await voidOrder(db, audit,
          orderId: id, reason: 'barang rusak', trackStock: false, ownerPin: '1234');
      final log = await (db.select(db.auditLog)
            ..where((a) => a.action.equals('void')))
          .getSingle();
      expect(log.metadata, contains('barang rusak'));
      expect(log.metadata, contains('Bu Sri'));
    });
  });

  group('refund gate', () {
    test('refund of 100000 goes through with no owner PIN', () async {
      final id = await sale(100000);
      await processReturn(db, audit,
          orderId: id, amount: 100000, restock: false, reason: 'oke',
          trackStock: false);
      final rows = await db.approvalsDao.forOrder(id);
      expect(rows.single.kind, 'refund');
      expect(rows.single.approvedBy, 'staf');
      expect(rows.single.amount, 100000);
    });

    test('refund of 100001 is refused without the owner PIN', () async {
      final id = await sale(100001);
      await expectLater(
        processReturn(db, audit,
            orderId: id, amount: 100001, restock: false, reason: 'x',
            trackStock: false),
        throwsA(isA<StateError>()),
      );
      expect((await db.ordersDao.getById(id))!.status, 'completed');
    });

    test('refund of 100001 with the owner PIN is recorded', () async {
      final id = await sale(100001);
      await processReturn(db, audit,
          orderId: id, amount: 100001, restock: false, reason: 'rusak',
          trackStock: false, ownerPin: '1234', requestedBy: 'Andi');
      final rows = await db.approvalsDao.forOrder(id);
      expect(rows.single.approvedBy, 'Bu Sri');
      expect(rows.single.requestedBy, 'Andi');
    });

    test('a zero refund is refused before any approval is asked for', () async {
      final id = await sale(200000);
      // A zero-amount refund is refused by processReturn itself (must be > 0),
      // with no approval row written.
      await expectLater(
        processReturn(db, audit,
            orderId: id, amount: 0, restock: false, trackStock: false),
        throwsA(isA<ArgumentError>()),
      );
      expect(await db.approvalsDao.forOrder(id), isEmpty);
    });
  });

  group('the owner can change the threshold', () {
    test('raising it to 500000 lets a 200000 void through unapproved',
        () async {
      await ApprovalThreshold.write(db, 500000);
      expect(await ApprovalThreshold.read(db), 500000);
      final id = await sale(200000);
      await voidOrder(db, audit, orderId: id, reason: 'x', trackStock: false);
      final rows = await db.approvalsDao.forOrder(id);
      expect(rows.single.approvedBy, 'staf');
    });

    test('lowering it to 10000 makes a 20000 void need the owner', () async {
      await ApprovalThreshold.write(db, 10000);
      final id = await sale(20000);
      await expectLater(
        voidOrder(db, audit, orderId: id, reason: 'x', trackStock: false),
        throwsA(isA<StateError>()),
      );
      await voidOrder(db, audit,
          orderId: id, reason: 'x', trackStock: false, ownerPin: '1234');
      expect((await db.approvalsDao.forOrder(id)).single.approvedBy, 'Bu Sri');
    });

    test('a broken stored value falls back to the default', () async {
      await db.setSetting('approval_threshold', 'bukan angka');
      expect(await ApprovalThreshold.read(db), 100000);
      await db.setSetting('approval_threshold', '-5');
      expect(await ApprovalThreshold.read(db), 100000);
    });
  });

  group('staff PINs', () {
    test('the PIN is never stored as typed', () async {
      final rows = await staff.all();
      for (final r in rows) {
        expect(r.pinHash, isNot(contains('1234')));
        expect(r.pinHash.length, 64, reason: 'SHA-256 hex');
        expect(r.pinSalt, isNotEmpty);
      }
    });

    test('a PIN finds its person; a wrong PIN finds nobody', () async {
      expect((await staff.findByPin('1234'))!.name, 'Bu Sri');
      expect(await staff.findByPin('9999'), isNull);
    });

    test('only an owner PIN counts as the owner', () async {
      expect(await staff.isOwnerPin('1234'), isTrue);
      expect(await staff.isOwnerPin('5555'), isFalse);
    });

    test('an inactive person cannot approve', () async {
      final owner = (await staff.findByPin('1234'))!;
      await staff.setActive(owner.id, false);
      expect(await staff.isOwnerPin('1234'), isFalse);
      final id = await sale(150000);
      await expectLater(
        voidOrder(db, audit,
            orderId: id, reason: 'x', trackStock: false, ownerPin: '1234'),
        throwsA(isA<StateError>()),
      );
    });

    test('a PIN is 4 to 8 digits', () {
      expect(() => staff.add(name: 'X', pin: '12'), throwsArgumentError);
      expect(() => staff.add(name: 'X', pin: '123456789'), throwsArgumentError);
      expect(() => staff.add(name: 'X', pin: 'abcd'), throwsArgumentError);
    });

    test('without any owner, an approval says so plainly', () async {
      final owner = (await staff.findByPin('1234'))!;
      await staff.remove(owner.id);
      final id = await sale(150000);
      await expectLater(
        voidOrder(db, audit,
            orderId: id, reason: 'x', trackStock: false, ownerPin: '1234'),
        throwsA(isA<StateError>()),
      );
      final problem = await approvalProblem(db,
          amount: 150000, ownerPin: '1234');
      expect(problem, contains('pemilik'));
    });
  });

  group('report: approvals per who approved', () {
    test('a day of voids counts staff and owner separately', () async {
      final a = await sale(100000);
      final b = await sale(150000);
      await voidOrder(db, audit, orderId: a, reason: 'x', trackStock: false);
      await voidOrder(db, audit,
          orderId: b, reason: 'x', trackStock: false, ownerPin: '1234');
      final rows = await db.approvalsDao.summaryInPeriod(
          DateTime(2000), DateTime(2100));
      final byKey = {for (final r in rows) '${r.approvedBy}/${r.kind}': r};
      expect(byKey['staf/void']!.count, 1);
      expect(byKey['staf/void']!.amount, 100000);
      expect(byKey['Bu Sri/void']!.count, 1);
      expect(byKey['Bu Sri/void']!.amount, 150000);
    });
  });

  group('print history (schema 26)', () {
    test('print attempts are kept per order', () async {
      final id = await sale(5000);
      await db.approvalsDao.insertPrintEvent(
          PrintEventsCompanion.insert(orderId: id));
      await db.approvalsDao.insertPrintEvent(PrintEventsCompanion.insert(
          orderId: id, kind: const Value('copy'), result: const Value('failed')));
      final rows = await db.approvalsDao.printsForOrder(id);
      expect(rows, hasLength(2));
      expect(rows.first.kind, 'receipt');
      expect(rows.last.result, 'failed');
    });
  });
}

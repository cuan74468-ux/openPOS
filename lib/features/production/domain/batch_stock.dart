import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/services/audit_service.dart';

/// Prepared units are a subset of finished goods. Their ingredients were
/// already used at production. Update this counter inside the same transaction.
Future<int> preparedUnits(AppDatabase db, int productId) async =>
    int.tryParse(await db.settingsByKey('prepared_units:$productId') ?? '') ??
    0;
Future<void> setPreparedUnits(AppDatabase db, int productId, int units) =>
    db.setSetting('prepared_units:$productId', units.toString());

// Weighted cost applies only to portions already made. Earlier releases
// did not save the unit cost. Keep it unknown until the old batch is gone.
Future<double?> preparedCost(AppDatabase db, int id) async =>
    double.tryParse(await db.settingsByKey('prepared_cost:$id') ?? '');

Future<void> addPrepared(
    AppDatabase db, int id, int existing, int incoming, double? cost) async {
  final before = existing > 0 ? await preparedCost(db, id) : 0.0;
  final total = existing + incoming;
  final average = before == null || cost == null || total <= 0
      ? null
      : (existing * before + incoming * cost) / total;
  await db.setSetting('prepared_cost:$id', average?.toString() ?? '');
  await setPreparedUnits(db, id, total);
}

Future<int> usePrepared(AppDatabase db, AuditService audit, Product product,
    int ordered, int orderId, DateTime? at) async {
  final balance = await preparedUnits(db, product.id);
  if (balance <= 0) return 0;
  final available = math.max(0, math.min(balance, product.stockQuantity));
  final used = math.min(available, ordered);
  await setPreparedUnits(db, product.id, available - used);
  if (used > 0) {
    await audit.log(
        entityType: 'batch',
        entityId: product.id,
        action: 'use',
        newValue: {
          'taken': used,
          'order_id': orderId,
          'unit_cost': await preparedCost(db, product.id)
        },
        at: at);
  }
  return used;
}

/// Use the quantities actually taken, including for 1.8.0 orders. Replacing
/// a recipe later must never change what a reversal puts back.
Future<Map<int, double>> ingredientUsage(AppDatabase db, Order order,
    {bool prepared = false, Map<int, double?>? costs}) async {
  const slack = Duration(days: 1);
  final rows = await (db.select(db.auditLog)
        ..where((a) =>
            a.createdAt.isBetweenValues(
                order.createdAt.subtract(slack), order.createdAt.add(slack)) &
            a.action.equals('use') &
            a.entityType.equals(prepared ? 'batch' : 'ingredient'))
        ..orderBy([(a) => OrderingTerm.asc(a.id)]))
      .get();
  final result = <int, double>{};
  for (final row in rows) {
    if (row.entityId == null || row.newValue == null) continue;
    Object? parsed;
    try {
      parsed = jsonDecode(row.newValue!);
    } on FormatException {
      continue;
    }
    if (parsed is Map<String, Object?> &&
        parsed['order_id'] == order.id &&
        parsed['taken'] is num) {
      final q = (parsed['taken'] as num).toDouble();
      if (costs != null) {
        costs[row.entityId!] = (parsed['unit_cost'] as num?)?.toDouble();
      }
      if (q.isFinite && q > 0) {
        result[row.entityId!] = (result[row.entityId!] ?? 0) + q;
      }
    }
  }
  return result;
}

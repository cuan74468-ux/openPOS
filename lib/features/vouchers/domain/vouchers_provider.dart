import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/providers/database_provider.dart';

/// Every voucher the shop has, watched so the Settings list updates as one
/// is switched on or off.
final vouchersProvider = StreamProvider<List<Voucher>>((ref) {
  final db = ref.watch(databaseProvider);
  return db.vouchersDao.watchAll();
});

/// Uses so far per voucher id, for the "3 of 10 used" line.
final voucherUsesProvider = FutureProvider<Map<int, int>>((ref) async {
  final db = ref.watch(databaseProvider);
  return db.vouchersDao.usesByVoucher();
});

import 'package:pos_app/l10n/pos_locale.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:drift/drift.dart' show Value;

import 'package:pos_app/core/database/app_database.dart' show PrintEventsCompanion;
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/features/printing/domain/receipt_printer.dart';
import 'package:pos_app/features/products/domain/products_provider.dart';
import 'package:pos_app/features/receipts/presentation/receipt_body.dart';
import 'package:pos_app/features/usage/usage_providers.dart';
import 'package:pos_app/features/usage/domain/usage_event.dart';

final autoPrintServiceProvider =
    Provider<AutoPrintService>((ref) => AutoPrintService(ref));

/// Loads an order + everything the receipt shows and hands it to the
/// [ReceiptPrinter] port, which renders it the way its own printer wants it
/// (ESC/POS text, or an image for graphics-only Star hardware). Kept off the
/// widget layer so it can be exercised in plain provider-container tests
/// with a fake printer.
class AutoPrintService {
  AutoPrintService(this._ref);
  final Ref _ref;

  Future<String?> printOrder(int orderId) async {
    final address = _ref.read(printerDeviceAddressProvider);
    final name = _ref.read(printerDeviceNameProvider);
    if (address == null || name == null) return null;

    try {
      final db = _ref.read(databaseProvider);
      final paper = _ref.read(printerPaperWidthProvider);
      final fmt = _ref.read(currencyFormatterProvider);

      final order = await db.ordersDao.getById(orderId);
      if (order == null) return posStrings.orderNotFoundForPrinting;
      final items = await db.ordersDao.getItems(orderId);
      final taxes = await db.ordersDao.getTaxBreakdown(orderId);
      final payments = await db.ordersDao.getPayments(orderId);
      final profile = _ref.read(settingsProvider);
      final customer = order.customerId == null
          ? null
          : await db.customersDao.getById(order.customerId!);
      final table = order.tableId == null
          ? null
          : await db.tablesDao.getById(order.tableId!);

      final data = ReceiptBodyData(
        order: order,
        items: items,
        taxes: taxes,
        businessName: profile.businessNameOrDefault,
        storeLogo: profile.storeLogo,
        customer: customer,
        table: table,
        payments: payments,
      );

      // Anything after the original is a marked copy. The count only goes up
      // once the printer has taken the job, so a failed first print (printer
      // off, out of range) does not turn the retry into a "COPY".
      await _ref.read(receiptPrinterProvider).printReceipt(
            PrinterTarget(address: address, name: name),
            ReceiptPrintJob(
              data: data,
              fmt: fmt,
              paperMm: paper,
              isCopy: order.printCount > 0,
            ),
          );
      await db.ordersDao.incrementPrintCount(orderId);
      // Receipt print history (BLP-08c): a reprint can be traced later.
      await db.approvalsDao.insertPrintEvent(PrintEventsCompanion.insert(
        orderId: orderId,
        kind: Value(order.printCount > 0 ? 'copy' : 'receipt'),
        result: const Value('ok'),
      ));
      _ref.read(usageCounterProvider).record(UsageEvent.receiptPrinted);
      return null;
    } catch (e) {
      // A failed attempt is logged too, so a printer problem is visible.
      try {
        await _ref.read(databaseProvider).approvalsDao
            .insertPrintEvent(PrintEventsCompanion.insert(
          orderId: orderId,
          result: const Value('failed'),
          note: Value(e.toString()),
        ));
      } catch (_) {/* the history must never hide the printer error */}
      return posStrings.printer((e).toString());
    }
  }
}

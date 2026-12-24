import 'package:flutter_test/flutter_test.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/utils/currency_formatter.dart';
import 'package:pos_app/l10n/pos_locale.dart' show paymentText;
import 'package:pos_app/features/cart/domain/service_mode.dart';
import 'package:pos_app/features/receipts/domain/receipt_text.dart';
import 'package:pos_app/features/receipts/presentation/receipt_body.dart';

/// BLP-13 (service mode) and BLP-14 (split payment) on the receipt text:
/// the mode shows only when the cashier picked one, and a split sale prints
/// one line per method used.
ReceiptBodyData _data({
  String? serviceMode,
  String method = 'cash',
  List<OrderPayment> payments = const [],
}) =>
    ReceiptBodyData(
      order: Order(
        id: 7,
        status: 'completed',
        subtotal: 20000.0,
        taxTotal: 0.0,
        discountTotal: 0.0,
        discountIsPercent: false,
        invoicePrefix: '',
        printCount: 0,
        total: 20000.0,
        tipAmount: 0,
        paymentMethod: method,
        serviceMode: serviceMode,
        pointsRedeemed: 0,
        loyaltyDiscount: 0,
        pointsEarned: 0,
        notes: null,
        createdAt: DateTime(2026, 12, 23, 12),
        updatedAt: DateTime(2026, 12, 23, 12),
      ),
      items: const [
        OrderItem(
          id: 1,
          orderId: 7,
          productId: 1,
          productName: 'Bakso Urat',
          unitPrice: 20000.0,
          quantity: 1,
          unitLabel: '',
          unitsPerQty: 1.0,
          discount: 0.0,
          taxAmount: 0,
          lineTotal: 20000.0,
          modifierSnapshot: '',
          itemNote: '',
          inclusiveTax: 0.0,
        ),
      ],
      taxes: const [],
      businessName: 'Bakso Len Pos',
      payments: payments,
    );

void main() {
  final fmt = CurrencyFormatter(symbol: 'Rp ', locale: 'id_ID');

  group('mode layanan di struk', () {
    test('tidak dicetak bila kasir tidak memilih mode', () {
      final text = buildReceiptText(_data(), fmt);
      expect(text, isNot(contains('Mode layanan')));
    });

    test('bungkus tampil di struk', () {
      final text = buildReceiptText(_data(serviceMode: 'bungkus'), fmt);
      expect(text, contains(serviceModeLabel('bungkus')!));
    });

    test('dine-in tampil di struk', () {
      final text = buildReceiptText(_data(serviceMode: 'dine-in'), fmt);
      expect(text, contains(serviceModeLabel('dine-in')!));
    });

    test('label mode dikenal dua arah', () {
      for (final m in kServiceModes) {
        expect(serviceModeFromLabel(serviceModeLabel(m)!), m);
      }
      expect(serviceModeLabel(null), isNull);
      expect(serviceModeLabel('entah'), isNull);
    });
  });

  group('split payment di struk', () {
    final split = [
      OrderPayment(
          id: 1,
          orderId: 7,
          method: 'cash',
          amount: 15000,
          createdAt: DateTime(2026, 12, 23)),
      OrderPayment(
          id: 2,
          orderId: 7,
          method: 'qris',
          amount: 5000,
          createdAt: DateTime(2026, 12, 23)),
    ];

    test('satu baris per metode dipakai', () {
      final text =
          buildReceiptText(_data(method: 'split', payments: split), fmt);
      expect(text, contains('15.000'));
      expect(text, contains('5.000'));
    });

    test('penjualan satu metode tidak mencetak rincian split', () {
      final text = buildReceiptText(
        _data(method: 'qris', payments: [
          OrderPayment(
              id: 1,
              orderId: 7,
              method: 'qris',
              amount: 20000,
              createdAt: DateTime(2026, 12, 23)),
        ]),
        fmt,
      );
      // The one payment line is the "Paid: …" row, not an extra split row.
      expect(RegExp(paymentText('qris')).allMatches(text).length, 1);
    });

    test('data dengan lebih dari satu baris ditandai split', () {
      expect(_data(method: 'split', payments: split).isSplit, isTrue);
      expect(_data().isSplit, isFalse);
    });
  });
}

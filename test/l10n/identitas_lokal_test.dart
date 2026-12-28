import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pos_app/core/utils/currency_formatter.dart';
import 'package:pos_app/features/cart/presentation/widgets/discount_sheet.dart';
import 'package:pos_app/features/onboarding/domain/country_default.dart';
import 'package:pos_app/core/utils/store_logo.dart';
import 'package:pos_app/l10n/pos_locale.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Logo toko untuk printer memakai tinta hitam dan putih saja', () {
    final image = img.Image(width: 48, height: 24);
    image.setPixelRgb(0, 0, 255, 255, 255);
    final logo =
        img.decodePng(StoreLogo.prepare(img.encodePng(image)).thermalPng)!;
    expect(logo.width, 48);
    expect(logo.height, 24);
    expect(logo.map((p) => p.rNormalized).toSet(), {0, 1});
    expect(logo.numChannels, 1);
  });
  test('Nominal bulat ringkas tanpa menyembunyikan nilai pecahan lama', () {
    final idr =
        CurrencyFormatter(locale: 'id_ID', symbol: 'Rp ', currencyCode: 'IDR');
    expect(idr.format(0), 'Rp 0');
    expect(idr.format(35000), 'Rp 35.000');
    expect(idr.formatPlain(1234567), '1.234.567');
    expect(idr.formatPlain(15000.25), '15.000,25');
    expect(idr.format(-1.50), contains('1,50'));
    final other =
        CurrencyFormatter(locale: 'id_ID', symbol: 'S ', currencyCode: 'SGD');
    expect(other.formatPlain(35000), '35.000,00');
  });
  test('Jam HP membedakan WIB, WITA, WIT dan zona di luar Indonesia', () {
    expect(waktuIndonesia(const Duration(hours: 7)),
        (label: 'WIB', zone: 'Asia/Jakarta'));
    expect(waktuIndonesia(const Duration(hours: 8)),
        (label: 'WITA', zone: 'Asia/Makassar'));
    expect(waktuIndonesia(const Duration(hours: 9)),
        (label: 'WIT', zone: 'Asia/Jayapura'));
    expect(waktuIndonesia(Duration.zero).label, 'Cek jam HP');
  });
  if (!indonesiaOnly) return;
  test('Katalog pengguna Indonesia dan atribusi asli dipertahankan', () async {
    expect(kasirLocales, [const Locale('id')]);
    expect(posStrings.openPosOffline, contains('BAKSO LEN POS'));
    expect(await rootBundle.loadString('LICENSE'),
        contains('Copyright (c) 2026 Open POS contributors'));
  });
  testWidgets('Diskon nominal 15.000 dikirim sebagai lima belas ribu',
      (tester) async {
    double? applied;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: DiscountSheet(
      currentDiscount: 0,
      isPercent: false,
      subtotal: 30000,
      onApply: (amount, percent) {
        expect(percent, isFalse);
        applied = amount;
      },
    ))));
    await tester.enterText(find.byType(TextField), '15.000');
    await tester.pumpAndSettle();
    expect(find.text('− 15.000'), findsOneWidget);
    await tester.tap(find.text(posStrings.apply));
    expect(applied, 15000);
  });
}

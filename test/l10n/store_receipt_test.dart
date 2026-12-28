import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/core/utils/currency_formatter.dart';
import 'package:pos_app/core/utils/store_logo.dart';
import 'package:pos_app/features/printing/domain/receipt_roll_pdf.dart';
import 'package:pos_app/features/printing/domain/render_receipt.dart';
import 'package:pos_app/features/receipts/domain/receipt_text.dart';
import 'package:pos_app/features/receipts/presentation/receipt_body.dart';
import 'package:pos_app/features/receipts/presentation/receipt_pdf_service.dart';
import 'package:pos_app/features/settings/presentation/store_profile_edit_screen.dart';
import 'package:pos_app/features/staff/domain/staff_service.dart';
import 'package:pos_app/l10n/pos_locale.dart';
import '../_support/temp_hive.dart';
import '../_support/pdf_text.dart';
import '../_support/test_db.dart';
import '../layout/layout_support.dart';

img.Image _source() {
  final im = img.Image(width: 600, height: 160, numChannels: 4);
  img.fillRect(im,
      x1: 120,
      y1: 20,
      x2: 480,
      y2: 140,
      color: img.ColorRgba8(166, 22, 34, 255));
  return im;
}

StoreLogo _mark() => StoreLogo.prepare(img.encodePng(_source()));
ReceiptBodyData _receipt({int items = 1, StoreLogo? logo}) {
  final order = Order(
    id: 42,
    status: 'completed',
    subtotal: 100.0,
    taxTotal: 13.0,
    discountTotal: 0.0,
    discountIsPercent: false,
    invoicePrefix: '',
    printCount: 0,
    total: 113.0,
    tipAmount: 0.0,
    paymentMethod: 'cash',
    tenderedAmount: 120.0,
    changeAmount: 7.0,
    customerId: null,
    pointsRedeemed: 0,
    loyaltyDiscount: 0.0,
    pointsEarned: 0,
    notes: null,
    createdAt: DateTime(2026, 4, 22, 14, 30),
    updatedAt: DateTime(2026, 4, 22, 14, 30),
  );
  return ReceiptBodyData(
    order: order,
    items: [
      for (var i = 0; i < items; i++)
        OrderItem(
          id: i + 1,
          orderId: 42,
          productId: 7,
          productName: 'Coffee ${i + 1}',
          unitPrice: 50.0,
          quantity: 2,
          unitLabel: '',
          unitsPerQty: 1.0,
          discount: 0.0,
          taxAmount: 13.0,
          lineTotal: 100.0,
          modifierSnapshot: '',
          itemNote: '',
          inclusiveTax: 0.0,
        ),
    ],
    taxes: const [
      OrderTaxe(
        id: 1,
        orderId: 42,
        taxRateId: 1,
        taxRateName: 'VAT',
        taxRatePercent: 0.13,
        taxableAmount: 100.0,
        taxAmount: 13.0,
        isInclusive: false,
      ),
    ],
    businessName: 'Kedai Melati',
    storeLogo: logo,
    customer: null,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  if (!indonesiaOnly) return;
  final fmt =
      CurrencyFormatter(symbol: 'Rp ', locale: 'id_ID', currencyCode: 'IDR');
  test('Logo transparan berlatar putih, ukuran terbatas, tinta hitam dan putih',
      () {
    final logo = _mark();
    final png = img.decodePng(logo.png)!;
    expect(png.width, 384);
    expect(png.height, 102);
    expect(png.getPixel(0, 0).r, 255);
    expect(png.getPixel(192, 51).r, 166);
    final ink = img.decodePng(logo.thermalPng)!;
    expect(ink.map((p) => p.r).toSet(), {0, 255});
    expect(StoreLogo.prepare(img.encodeJpg(_source())).png, isNotEmpty);
  });
  test('Berkas rusak, kosong, putih atau terlalu besar tidak dipakai', () {
    for (final invalid in [
      Uint8List(0),
      Uint8List.fromList([1, 2, 3]),
      Uint8List(StoreLogo.maxFileBytes + 1),
      img.encodePng(img.Image(width: 10, height: 10, numChannels: 4))
    ]) {
      expect(StoreLogo.restore(invalid), isNull);
      expect(() => StoreLogo.prepare(invalid), throwsA(anything));
    }
  });
  test('Profil lama, simpan, ubah nama, buka ulang dan hapus logo', () async {
    final box = await openTempSettingsBox();
    await box.put(kBusinessName, '  Kedai Melati  ');
    final c = ProviderContainer(
        overrides: [settingsBoxProvider.overrideWithValue(box)]);
    addTearDown(c.dispose);
    final edit = c.read(settingsProvider.notifier);
    expect(c.read(settingsProvider).businessNameOrDefault, 'Kedai Melati');
    expect(c.read(settingsProvider).storeLogo, isNull);
    final mark = _mark();
    await edit.setStoreProfile(storeLogo: mark);
    await edit.setStoreProfile(name: 'Kedai Melati Baru');
    edit.reload();
    expect(c.read(settingsProvider).storeLogo!.png, mark.png);
    expect(c.read(settingsProvider).businessNameOrDefault, 'Kedai Melati Baru');
    await edit.setStoreProfile(clearLogo: true);
    edit.reload();
    expect(c.read(settingsProvider).storeLogo, isNull);
    await box.put(kStoreLogo, Uint8List.fromList([1, 2]));
    edit.reload();
    expect(c.read(settingsProvider).storeLogo, isNull);
    expect(c.read(settingsProvider).businessNameOrDefault, 'Kedai Melati Baru');
    await edit.setStoreProfile(name: ' ');
    expect(c.read(settingsProvider).businessNameOrDefault, 'Toko saya');
  });
  test(
      'Struk teks, A4 dan rol 58/80 mm, asli dan salinan, dengan atau tanpa logo',
      () async {
    for (final mark in [null, _mark()]) {
      final data = _receipt(logo: mark);
      final text = buildReceiptText(data, fmt);
      expect(text, startsWith('Kedai Melati\n'));
      expect(text, isNot(contains(kasirName)));
      final pdf = await (await buildReceiptPdf(data, fmt)).save();
      void checkPdf(Uint8List bytes) {
        final body = pdfTextRuns(bytes).join(' ');
        expect(body,contains('Kedai Melati'));
        expect(body,isNot(contains(kasirName)));
        final raw = latin1.decode(bytes);
        expect(raw, startsWith('%PDF-'));
        expect(
            raw.contains('/Image ') ||
                raw.contains('/Image/') ||
                raw.contains('/Image\n'),
            mark != null);
      }

      checkPdf(pdf);
      for (final mm in [58, 80]) {
        final dots = mm == 58 ? 384 : 576;
        for (final copy in [false, true]) {
          final roll = await buildReceiptRollPdf(data, fmt,
              widthDots: dots, isCopy: copy);
          checkPdf(await roll.save());
          final bytes = await renderReceiptBytes(data, fmt, mm, isCopy: copy);
          final esc = latin1.decode(bytes);
          expect(esc, contains('Kedai Melati'));
          expect(esc, isNot(contains(kasirName)));
          expect(esc.contains('\x1dv0'), mark != null);
        }
        final sample = await buildTestPageRollPdf(
            storeName: data.businessName,
            paperMm: mm,
            widthDots: dots,
            storeLogo: mark);
        checkPdf(await sample.save());
        final testPage = latin1.decode(await renderTestPageBytes(
            storeName: data.businessName, paperMm: mm, storeLogo: mark));
        expect(testPage, isNot(contains(kasirName)));
        expect(testPage.contains('\x1dv0'), mark != null);
      }
    }
    final long = await buildReceiptPdf(_receipt(logo: _mark(), items: 90), fmt);
    await long.save();
    expect(long.document.pdfPageList.pages.length, greaterThan(1));
  });
  for (final scale in [1.0, 2.0]) {
    testWidgets('Struk 360 dp skala $scale tanpa nama atau ikon aplikasi',
        (t) async {
      useScreen(t, size: const Size(360, 760), textScale: scale);
      for (final mark in [null, _mark()]) {
        await t.pumpWidget(MaterialApp(
            home: Scaffold(
                body: ReceiptBody(data: _receipt(logo: mark), fmt: fmt))));
        await t.pumpAndSettle();
        expect(find.text('Kedai Melati'), findsOneWidget);
        expect(find.textContaining('Nama usaha:'), findsNothing);
        expect(find.textContaining(kasirName), findsNothing);
        expect(
            find.byType(Image), mark == null ? findsNothing : findsOneWidget);
        expect(t.takeException(), isNull);
      }
    });
  }
  testWidgets(
      'Profil toko 360 dp teks 200% memilih, mengganti, batal, menyimpan dan menghapus logo',
      (t) async {
    useScreen(t, size: const Size(360, 760), textScale: 2);
    final box = (await t.runAsync(() => openTempSettingsBox()))!;
    final db = openInMemoryDatabase();
    addTearDown(db.close);
    final first = _mark();
    StoreLogo? selected = first;
    final c = ProviderContainer(overrides: [
      settingsBoxProvider.overrideWithValue(box),
      databaseProvider.overrideWithValue(db),
      pickStoreLogoProvider.overrideWithValue(() async => selected),
    ]);
    addTearDown(c.dispose);
    final router = GoRouter(routes: [
      GoRoute(
          path: '/',
          builder: (ctx, _) => Scaffold(
              body: TextButton(
                  onPressed: () => ctx.push('/profile'),
                  child: const Text('Profil')))),
      GoRoute(
          path: '/profile', builder: (_, __) => const StoreProfileEditScreen()),
    ]);
    addTearDown(router.dispose);
    await t.pumpWidget(UncontrolledProviderScope(
        container: c, child: MaterialApp.router(routerConfig: router)));
    await t.pumpAndSettle();
    Future<void> tap(String text) async {
      final finder = find.text(text);
      await t.ensureVisible(finder);
      await t.pumpAndSettle();
      await t.tap(finder);
      await t.pumpAndSettle();
    }

    await tap('Profil');
    await t.enterText(find.byType(TextFormField).first, 'Kedai Melati');
    await t.pumpAndSettle();
    await tap('Pilih logo');
    expect(find.byType(Image), findsOneWidget);
    selected = null;
    await tap('Ganti logo');
    expect(find.byType(Image), findsOneWidget);
    expect(c.read(settingsProvider).storeLogo, isNull);
    await tap('Simpan profil');
    expect(c.read(settingsProvider).storeLogo, first);
    await tap('Profil');
    selected = StoreLogo.prepare(img.encodeJpg(_source()));
    await tap('Ganti logo');
    await tap('Simpan profil');
    expect(c.read(settingsProvider).storeLogo, selected);
    await tap('Profil');
    await tap('Hapus logo');
    await tap('Simpan profil');
    expect(c.read(settingsProvider).storeLogo, isNull);
    expect(c.read(settingsProvider).businessName, 'Kedai Melati');
    await t.runAsync(() => StaffService(db)
        .add(name: 'Pemilik uji', pin: '8765', role: kRoleOwner));
    await tap('Profil');
    await tap('Pilih logo');
    await t.tap(find.text('Simpan profil'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    final pin = find.byKey(const ValueKey('owner-pin-field'));
    expect(pin, findsOneWidget);
    expect(c.read(settingsProvider).storeLogo, isNull);
    await t.enterText(pin, '8765');
    await t.tap(find.byKey(const ValueKey('owner-pin-ok')));
    await t.pumpAndSettle();
    expect(c.read(settingsProvider).storeLogo, selected);
    expect(t.takeException(), isNull);
  });
}

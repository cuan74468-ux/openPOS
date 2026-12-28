import 'package:pos_app/features/cart/domain/held_order.dart';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/core/theme/app_theme.dart';
import 'package:pos_app/features/products/domain/products_provider.dart';
import 'package:pos_app/features/backup/data/csv_text.dart';
import 'package:pos_app/features/onboarding/domain/onboarding_state.dart';
import 'package:pos_app/features/onboarding/presentation/widgets/wizard_header.dart';
import 'package:pos_app/features/cart/data/ticket_sequence.dart'
    show heldOrdersBoxProvider;
import 'package:pos_app/features/cart/domain/cart_item.dart';
import 'package:pos_app/features/cart/presentation/payment_screen.dart';
import 'package:pos_app/features/cart/presentation/providers/cart_notifier.dart';
import 'package:pos_app/features/onboarding/presentation/widgets/business_name_step.dart';
import 'package:pos_app/features/printing/domain/render_receipt.dart';
import 'package:pos_app/features/products/presentation/product_form_screen.dart';
import 'package:pos_app/features/receipts/domain/receipt_text.dart';
import 'package:pos_app/features/receipts/presentation/receipt_body.dart';
import 'package:pos_app/features/sample_shop/presentation/setup_choice.dart';
import 'package:pos_app/l10n/pos_locale.dart';

import '../_support/sales.dart';
import '../_support/temp_hive.dart';
import '../_support/test_db.dart';
import '../layout/layout_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final id = posLocale.languageCode == 'id';
  String tr(String en, String indonesia) => id ? indonesia : en;
  test('Katalog lengkap, argumen sah, dua bahasa dan fallback', () {
    Map<String, dynamic> arb(String code) =>
        jsonDecode(File('lib/l10n/app_$code.arb').readAsStringSync())
            as Map<String, dynamic>;
    final english = arb('en'), indonesia = arb('id');
    final keys = english.keys.where((key) => !key.startsWith('@')).toSet();
    expect(indonesia.keys.where((key) => !key.startsWith('@')).toSet(), keys);
    for (final key in keys) {
      final text = indonesia[key] as String;
      expect(text.trim(), isNotEmpty, reason: key);
      for (final match in RegExp(r'\{(\w+)\}').allMatches(text)) {
        expect(english[key] as String, contains(match[0]!), reason: key);
      }
    }
    expect(resolvePosLocale('id', const Locale('en')), const Locale('id'));
    expect(resolvePosLocale('', const Locale('id', 'ID')), const Locale('id'));
    expect(resolvePosLocale('', const Locale('fr')), const Locale('en'));
    expect(posStrings.cash, tr('Cash', 'Tunai'));
    expect(paymentText('external'), 'external');
  });
  test(
      'Nama pesanan otomatis mengikuti bahasa, label tersimpan dan nama pilihan tetap',
      () {
    final original = HeldOrder(
        id: '1',
        ticketNumber: '#0042',
        label: 'Ticket #0042',
        createdAt: DateTime(2026),
        items: const []);
    expect(original.displayLabel, tr('Ticket #0042', 'Pesanan #0042'));
    expect(original.toJson()['label'], 'Ticket #0042');
    expect(original.copyWith(customLabel: true).displayLabel, 'Ticket #0042');
    expect(original.copyWith(label: 'Bu Ana', customLabel: true).displayLabel,
        'Bu Ana');
    expect(removedLinesMessage(0), isNull);
    expect(
        removedLinesMessage(2),
        tr('2 items no longer exist and were removed',
            '2 produk yang sudah tidak tersedia dihapus dari pesanan'));
    expect(productOnHeldTicketsWarning(3),
        contains(tr('3 held tickets', '3 pesanan tersimpan')));
    expect(
        kTicketGoneMessage,
        tr('This ticket is no longer available.',
            'Pesanan ini sudah tidak tersedia.'));
  });
  test('Jam kasir dan tanggal nota mengikuti bahasa, data sumber tetap', () {
    final when = DateTime(2026, 12, 21, 15, 7, 8);
    expect(receiptTime.format(when),
        tr('12/21/2026 03:07 PM', '21/12/2026 15:07'));
    expect(receiptTimeSeconds.format(when),
        tr('12/21/2026 03:07:08 PM', '21/12/2026 15:07:08'));
    expect(when.toIso8601String(), '2026-12-21T15:07:08.000');
  });
  test('Judul CSV tetap, kesalahan baris mengikuti bahasa kasir', () {
    final table = CsvTable.parse('SKU,Price\n00123,wrong');
    table.require(['SKU', 'Price']);
    expect(table.rows.single.text('sku'), '00123');
    expect(
        () => table.rows.single.moneyOf('price'),
        throwsA(isA<FormatException>().having(
            (e) => e.message,
            'message',
            tr('Row 2: Price "wrong" is not a number',
                'Baris 2: Isi kolom Price "wrong" harus berupa angka'))));
  });
  testWidgets('Penyiapan toko dan nama usaha pada layar 360 px',
      (tester) async {
    useScreen(tester, size: const Size(360, 740), textScale: 1);
    final ctrl = TextEditingController();
    addTearDown(ctrl.dispose);
    var tapped = false;
    Widget app(Widget body) => MaterialApp(
        locale: posLocale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light(),
        home: body);
    await tester.pumpWidget(app(Scaffold(
        body: WizardHeader(
            step: 0,
            labels: [for (final step in kOnboardingSteps) step.label],
            onSkip: () {}))));
    await tester.pumpAndSettle();
    expect(find.text(tr('Type', 'Jenis')), findsOneWidget);
    expect(find.text(tr('Tax', 'Pajak')), findsOneWidget);
    expect(find.text(tr('Confirm', 'Cek')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(
        app(SetupChoice(onSetUp: () => tapped = true, onTrySample: () {})));
    await tester.pumpAndSettle();
    final setup = find.text(tr('Set up my shop', 'Atur toko saya'));
    expect(setup, findsOneWidget);
    expect(AppLocalizations.of(tester.element(setup)).cash, posStrings.cash);
    await tester.tap(setup);
    expect(tapped, isTrue);
    await tester
        .pumpWidget(app(Scaffold(body: BusinessNameStep(controller: ctrl))));
    await tester.pumpAndSettle();
    expect(find.text(tr('Business name', 'Nama usaha')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final method in [
    'form',
    'cash',
    if (indonesiaOnly) ...['qris', 'transfer']
  ]) {
    final payment = method != 'form';
    testWidgets(
        payment && method != 'cash'
            ? 'Konfirmasi dana masuk dan simpan $method'
            : payment
                ? 'Bayar tunai, hitung kembalian, simpan dan cetak 58/80 mm'
                : 'Form produk pada layar 360 px', (tester) async {
      useScreen(tester, size: const Size(360, 760), textScale: 1);
      final db = openInMemoryDatabase();
      addTearDown(db.close);
      final settings = await tester
          .runAsync(() => openTempSettingsBox(more: ['held_orders']));
      await tester.runAsync(() => settings!.putAll({
            kCurrencyCode: 'IDR',
            kCurrencySymbol: 'Rp',
            kBusinessName: 'Kedai Uji',
            kFeaturesKey: {for (final f in Feature.values) f.name: false},
          }));
      final c = ProviderContainer(overrides: [
        databaseProvider.overrideWithValue(db),
        settingsBoxProvider.overrideWithValue(settings!),
        heldOrdersBoxProvider
            .overrideWithValue(Hive.box<dynamic>('held_orders')),
      ]);
      addTearDown(c.dispose);
      if (payment) {
        final product = await tester.runAsync(
            () => seedProduct(db, sku: 'KOPI', stock: 0, price: 15000));
        c.read(cartProvider.notifier).restoreItem(CartItem(
            productId: product!,
            name: 'Kopi',
            unitPrice: 15000,
            quantity: 2,
            isTaxable: false));
      }
      final router = GoRouter(routes: [
        GoRoute(
            path: '/',
            builder: (_, __) =>
                payment ? const PaymentScreen() : const ProductFormScreen()),
        GoRoute(
            path: '/receipt/:id',
            builder: (_, __) => const Text('receipt-ready')),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(
          container: c,
          child: MaterialApp.router(
              theme: AppTheme.light(),
              routerConfig: router,
              locale: posLocale,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales)));
      Future<void> settle() async {
        for (var i = 0; i < 12; i++) {
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 5)));
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      await settle();
      if (!payment) {
        expect(find.text(tr('Add product', 'Tambah produk')), findsOneWidget);
        expect(tester.takeException(), isNull);
        return;
      }
      expect(find.text(tr('Cash', 'Tunai')), findsOneWidget);
      if (method != 'cash') {
        final label = paymentText(method);
        final confirm = find.byKey(const ValueKey('konfirmasi-dana'));
        final pay = find.widgetWithText(FilledButton, 'Terima  Rp 30.000');
        Future<void> tap(Finder target) async {
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          await tester.tap(target);
          await tester.pumpAndSettle();
        }

        expect(find.text('Kartu'), findsNothing);
        await tap(find.widgetWithText(ChoiceChip, label));
        expect(tester.widget<FilledButton>(pay).onPressed, isNull);
        await tap(confirm);
        expect(tester.widget<FilledButton>(pay).onPressed, isNotNull);
        await tap(find.widgetWithText(ChoiceChip, 'Tunai'));
        await tap(find.widgetWithText(ChoiceChip, label));
        expect(tester.widget<FilledButton>(pay).onPressed, isNull);
        await tap(confirm);
        await tester.tap(pay);
        await settle();
        expect(find.text('receipt-ready'), findsOneWidget);
        final order =
            (await tester.runAsync(() => db.select(db.orders).get()))!.single;
        expect(order.paymentMethod, method);
        expect(order.total, 30000);
        expect(order.tenderedAmount, isNull);
        final items =
            await tester.runAsync(() => db.select(db.orderItems).get());
        final receipt = ReceiptBodyData(
            order: order,
            items: items!,
            taxes: const [],
            businessName: 'Kedai Uji');
        final fmt = c.read(currencyFormatterProvider);
        expect(buildReceiptText(receipt, fmt), contains(label));
        for (final width in [58, 80]) {
          final bytes = await tester
              .runAsync(() => renderReceiptBytes(receipt, fmt, width));
          expect(String.fromCharCodes(bytes!), contains(label));
        }
        expect(tester.takeException(), isNull);
        return;
      }
      final field = find.widgetWithText(TextField,
          tr('Amount received from customer', 'Uang dari pelanggan'));
      await tester.enterText(field, '50000');
      await tester.pump();
      expect(find.text(tr('Change', 'Kembalian')), findsOneWidget);
      final pay = find.textContaining(tr('Confirm & Charge', 'Terima  '));
      expect(onScreen(tester, pay, screen: const Size(360, 760)), isTrue);
      await tester.tap(pay);
      await settle();
      expect(find.text('receipt-ready'), findsOneWidget);
      final orders = await tester.runAsync(() => db.select(db.orders).get());
      final order = orders!.single;
      expect(order.paymentMethod, 'cash');
      expect(order.total, 30000);
      expect(order.changeAmount, 20000);
      final items = await tester.runAsync(() => db.select(db.orderItems).get());
      final receipt = ReceiptBodyData(
          order: order,
          items: items!,
          taxes: const [],
          businessName: 'Kedai Uji');
      final fmt = c.read(currencyFormatterProvider);
      expect(fmt.formatPlain(15000.25), tr('15,000.25', '15.000,25'));
      final total = tr('Rp 30,000.00', 'Rp 30.000');
      final change = tr('Rp 20,000.00', 'Rp 20.000');
      expect(fmt.format(order.total), total);
      expect(buildReceiptText(receipt, fmt), contains(total));
      if (indonesiaOnly) {
        expect(kasirName, 'BAKSO LEN POS');
        expect(buildReceiptText(receipt, fmt), startsWith('Kedai Uji'));
        expect(buildReceiptText(receipt, fmt), isNot(contains(kasirName)));
      }
      expect(buildReceiptText(receipt, fmt),
          contains(tr('Paid: cash', 'Dibayar: Tunai')));
      for (final width in [58, 80]) {
        final bytes = await tester
            .runAsync(() => renderReceiptBytes(receipt, fmt, width));
        final text = String.fromCharCodes(bytes!);
        expect(text, contains(tr('Change', 'Kembalian')));
        if (id) expect(text, contains(receiptTime.format(order.createdAt)));
        if (indonesiaOnly) {
          expect(text, contains('Kedai Uji'));
          expect(text, isNot(contains(kasirName)));
        }
        expect(text, contains(total));
        expect(text, contains(change));
        expect(text, contains(tr('Cash', 'Tunai')));
        expect(text, contains(tr('Thank you!', 'Terima kasih!')));
      }
      expect(tester.takeException(), isNull);
    });
  }
}

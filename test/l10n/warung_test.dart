import 'package:drift/drift.dart' show Value;
import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/features/onboarding/domain/country_default.dart';
import 'package:pos_app/shared/widgets/step_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:pos_app/app.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/core/utils/rupiah_input.dart';
import 'package:pos_app/features/cart/data/ticket_sequence.dart'
    show heldOrdersBoxProvider;
import 'package:pos_app/features/cart/domain/pos_filter_provider.dart';
import 'package:pos_app/features/cart/presentation/home.dart';
import 'package:pos_app/features/cart/presentation/widgets/grid_product_tile.dart';
import 'package:pos_app/features/products/presentation/product_photo.dart';
import 'package:pos_app/features/cart/presentation/widgets/product_tile.dart';
import 'package:pos_app/features/help/support_contact.dart';
import 'package:pos_app/features/onboarding/domain/business_type.dart';
import 'package:pos_app/features/sample_shop/data/sample_shop_data.dart';
import 'package:pos_app/features/sample_shop/data/sample_shop_loader.dart';
import 'package:pos_app/features/sample_shop/presentation/sample_shop_banner.dart';
import 'package:pos_app/features/sample_shop/presentation/setup_choice.dart';
import 'package:pos_app/l10n/pos_locale.dart';

import '../_support/temp_hive.dart';
import '../_support/test_db.dart';
import '../layout/layout_support.dart';

void main() {
  test('Rupiah tidak terpotong saat ditempel dari catatan', () {
    expect(normaliseRupiah('15.000'), '15000');
    expect(normaliseRupiah('Rp 1.250.000,75'), '1250000.75');
    expect(normaliseRupiah('15000.25'), '15000.25');
    expect(normaliseRupiah('15,55'), '15.55');
    expect(normaliseRupiah('12.34.500'), isNull);
    expect(normaliseRupiah('-1000'), isNull);
  });
  if (!indonesiaOnly) return;
  test('Grid minimal dua kolom, ambang tablet 490 dan 650 dp', () {
    for (final width in [260, 280, 309, 310, 360, 412, 489]) {
      expect(catalogColumns(width.toDouble()), 2);
    }
    expect(catalogColumns(490), 3);
    expect(catalogColumns(649), 3);
    expect(catalogColumns(650), 4);
    expect(catalogColumns(1800), 4);
  });
  test('Mode daftar bertahan saat kasir dibuka kembali, pencarian tidak',
      () async {
    final box = await openTempSettingsBox();
    final n = PosFilterNotifier(box)..setSearch('mie');
    expect(n.state.isGrid, isTrue);
    await n.toggleView();
    n.dispose();
    final back = PosFilterNotifier(box);
    expect(back.state.isGrid, isFalse);
    expect(back.state.search, isEmpty);
    await back.toggleView();
    expect(PosFilterNotifier(box).state.isGrid, isTrue);
    back.dispose();
  });
  test('Semua jenis usaha memakai kas harian dan tidak memungut pajak otomatis',
      () {
    expect(kasirLocales, const [Locale('id')]);
    expect(kSampleShopCountries, ['ID']);
    for (final type in BusinessType.values) {
      final options = presetSwitches(type);
      expect(options[Feature.endOfDay], isTrue);
      expect(options[Feature.taxes], isFalse);
      expect(options[Feature.tips], isFalse);
      expect(options[Feature.tables], type == BusinessType.restaurant);
      final withStock = {
        BusinessType.foodTruck,
        BusinessType.cafe,
        BusinessType.restaurant,
        BusinessType.retail
      }.contains(type);
      for (final f in [
        Feature.stockTracking,
        Feature.units,
        Feature.costProfit
      ]) {
        expect(options[f], withStock, reason: '$type $f');
      }
      expect(options[Feature.csvImportExport], type == BusinessType.retail);
    }
    for (final f in [
      Feature.reviewReminder,
      Feature.usageCounting,
      Feature.whatsNew,
      Feature.cloudBackup
    ]) {
      expect(Feature.shown, isNot(contains(f)));
    }
  });
  for (final flow in ['warung', 'latihan', 'teks besar', 'pintasan']) {
    testWidgets('Kasir Indonesia dari pemasangan baru hingga $flow',
        (tester) async {
      useScreen(tester,
          size: const Size(360, 760), textScale: flow == 'teks besar' ? 2 : 1);
      final db = openInMemoryDatabase();
      addTearDown(db.close);
      final box = await tester
          .runAsync(() => openTempSettingsBox(more: ['held_orders']));
      final c = ProviderContainer(overrides: [
        databaseProvider.overrideWithValue(db),
        settingsBoxProvider.overrideWithValue(box!),
        heldOrdersBoxProvider
            .overrideWithValue(Hive.box<dynamic>('held_orders')),
      ]);
      addTearDown(c.dispose);
      Future<void> settle() async {
        for (var i = 0; i < 24; i++) {
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 8)));
          await tester.pump(const Duration(milliseconds: 60));
        }
      }

      Future<void> tap(Finder button) async {
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await settle();
      }

      await tester.pumpWidget(
          UncontrolledProviderScope(container: c, child: const POSApp()));
      await settle();
      expect(find.text('Siapkan usaha Anda'), findsOneWidget);
      expect(find.text('Negara'), findsNothing);
      expect(find.text('Warung makan atau gerobak'), findsOneWidget);
      expect(tester.takeException(), isNull);
      if (flow == 'latihan' || flow == 'pintasan') {
        await tap(find.byKey(const ValueKey('setup-sample')));
        expect(find.text('Warung Musi'), findsOneWidget);
        expect(find.byKey(const ValueKey('sample-country-US')), findsNothing);
        await tap(find.text(kOpenSampleShop));
        expect(find.text(kSampleBannerText), findsOneWidget);
        expect(c.read(settingsProvider).sampleShop, 'ID');
        final products =
            await tester.runAsync(() => db.select(db.products).get());
        expect(products!.map((p) => p.name),
            containsAll(['Bakso urat', 'Pempek lenjer', 'Tekwan']));
        final orders = await tester.runAsync(() => db.select(db.orders).get());
        expect(orders, hasLength(kSampleOrderCount));
        expect(orders!.map((o) => o.paymentMethod).toSet(), {'cash', 'qris'});
        if (find.text('Nanti saja').evaluate().isNotEmpty) {
          await tap(find.text('Nanti saja'));
        }
        if (flow == 'pintasan') {
          final mie = products.firstWhere((p) => p.name == 'Mi ayam');
          await tester.runAsync(() async {
            final ing = await db.ingredientsDao.insertIngredient(
                IngredientsCompanion.insert(
                    name: 'Ayam',
                    unit: const Value('gram'),
                    stockQuantity: const Value(1000)));
            await db.ingredientsDao.setRecipe(mie.id, [
              RecipeItemsCompanion.insert(
                  productId: mie.id, ingredientId: ing, quantity: 50)
            ]);
          });
          final router = c.read(routerProvider);
          Future<void> back() async {
            await tester.binding.handlePopRoute();
            await settle();
          }

          Future<void> feature(String id) async {
            await tap(find.byKey(ValueKey('settings-$id')));
            expect(tester.takeException(), isNull, reason: id);
          }

          await tap(find.byType(DrawerButton));
          await tap(find.byKey(const ValueKey('nav-shop-features')));
          await feature('options');
          await tap(find.text('Mi ayam'));
          expect(find.text('Tambah kelompok varian'), findsOneWidget);
          await back();
          await back();
          await feature('voucher');
          expect(find.text('Tambah potongan rupiah'), findsOneWidget);
          await back();
          await feature('production');
          await tap(find.text('Mi ayam'));
          expect(find.text('Gunakan bahan'), findsOneWidget);
          await back();
          await back();
          await feature('waste');
          await tap(find.text('Ayam'));
          expect(find.text('Alasan susut'), findsWidgets);
          await back();
          await back();
          await feature('prints');
          await tap(find.byTooltip('Riwayat cetak').first);
          expect(find.text('Riwayat cetak struk'), findsOneWidget);
          await back();
          await back();
          await feature('photo');
          await tap(find.text('Mi ayam'));
          expect(find.text('Tambah foto produk'), findsOneWidget);
          await back();
          router.go('/products');
          await settle();
          expect(find.byTooltip('Bahan & resep'), findsOneWidget);
          expect(find.text('Catat produksi'), findsOneWidget);
          await tap(find.text('Catat produksi'));
          expect(find.text('Gunakan bahan'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          return;
        }
        // The till header shows the shop's own name, not the brand.
        final appBarTitle = find.descendant(
            of: find.byType(AppBar),
            matching: find.text('Warung Musi • Latihan'));
        expect(appBarTitle, findsOneWidget);
        expect(
            find.descendant(
                of: find.byType(AppBar), matching: find.text(kasirName)),
            findsNothing);
        for (final width in [300.0, 360.0, 412.0]) {
          tester.view.physicalSize = Size(width, 760);
          for (final scale in [1.0, 1.36, 1.5, 2.0]) {
            tester.platformDispatcher.textScaleFactorTestValue = scale;
            await tester.pumpAndSettle();
            final grid = tester.widget<GridView>(find.byType(GridView).first);
            final layout =
                grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
            expect(layout.crossAxisCount, 2, reason: '$width dp at $scale');
            final tiles = find.byType(GridProductTile);
            final a = tester.getRect(tiles.first);
            final b = tester.getRect(tiles.at(1));
            expect(a.top, b.top);
            expect(a.right, lessThan(b.left));
            expect(a.height, lessThanOrEqualTo(310));
            final photo = tester.getSize(find.byType(ProductPhoto).first);
            expect(photo.aspectRatio, closeTo(4 / 3, 0.01));
            expect(tester.takeException(), isNull);
          }
        }
        final mode = find.byKey(const ValueKey('catalog-view'));
        expect(find.text('Tampilan: grid'), findsOneWidget);
        await tap(mode);
        expect(find.text('Tampilan: daftar'), findsOneWidget);
        expect(find.byType(PosProductTile), findsWidgets);
        expect(find.byIcon(Icons.view_list_rounded), findsOneWidget);
        await tap(mode);
        expect(find.byIcon(Icons.grid_view_rounded), findsOneWidget);
        tester.view.physicalSize = const Size(360, 760);
        tester.platformDispatcher.textScaleFactorTestValue = 1;
        await tester.pumpAndSettle();
        await tap(find.text('Mi ayam').first);
        final add = find.widgetWithIcon(StepButton, Icons.add_rounded).first;
        expect(tester.getSize(add).shortestSide, greaterThanOrEqualTo(48));
        await tap(add);
        expect(find.text('x2'), findsWidgets);
        await tap(mode);
        expect(find.widgetWithIcon(StepButton, Icons.remove_rounded),
            findsOneWidget);
        expect(
            tester
                .getSize(find.widgetWithIcon(StepButton, Icons.add_rounded))
                .shortestSide,
            48);
        await tap(mode);
        expect(find.text('Keranjang (2)'), findsOneWidget);
        final cartButton = find.widgetWithText(FilledButton, 'Keranjang (2)');
        expect(tester.getSize(cartButton).width, greaterThanOrEqualTo(136));
        expect(tester.takeException(), isNull);
        await tap(find.widgetWithIcon(StepButton, Icons.remove_rounded).first);
        await tap(find
            .widgetWithIcon(StepButton, Icons.delete_outline_rounded)
            .first);
        expect(tester.takeException(), isNull);
        expect(await tester.runAsync(() => db.select(db.orders).get()),
            hasLength(kSampleOrderCount));
        for (final route in [
          '/orders',
          '/reports',
          '/audit',
          '/inventory',
          '/settings'
        ]) {
          c.read(routerProvider).go(route);
          await settle();
          expect(tester.takeException(), isNull, reason: route);
          expect(c.read(routerProvider).state.uri.path, route);
          if (route == '/orders') expect(find.text('QRIS'), findsWidgets);
          if (route == '/reports') {
            expect(find.text('Omzet'), findsOneWidget);
            expect(find.textContaining(RegExp(r'Rp\s+[0-9.]+$')), findsWidgets);
          }
          if (route == '/audit') {
            expect(find.text('TERJUAL'), findsWidgets);
            expect(find.text('PLACE'), findsNothing);
          }
        }
      } else {
        await tap(find.byKey(const ValueKey('jenis-usaha')));
        await tap(find.byKey(const ValueKey('business-restaurant')));
        if (flow == 'teks besar') {
          expect(tester.takeException(), isNull);
          return;
        }
        await tester.enterText(
            find.byKey(const ValueKey('nama-usaha')), 'Warung Uji');
        await tap(find.byKey(const ValueKey('mulai-usaha')));
        expect(c.read(settingsProvider).businessName, 'Warung Uji');
        expect(c.read(featureFlagsProvider).tables, isTrue);
        expect(c.read(featureFlagsProvider).stockTracking, isTrue);
        expect(box.get(kStockHintHandled), isTrue);
        expect(find.text('Kas harian'), findsOneWidget);
        await tap(find.byKey(const ValueKey('open-till')));
        await tap(find.byKey(const ValueKey('ke-kasir')));
        expect(c.read(routerProvider).state.uri.path, '/pos');
        expect(
            await tester.runAsync(() => db.select(db.orders).get()), isEmpty);
        c.read(routerProvider).go('/help/support');
        await settle();
        expect(find.text(kSupportWhatsAppDisplay), findsOneWidget);
        expect(find.text('RebuzzPOS'), findsNothing);
        expect(find.textContaining('rebuzzpos'), findsNothing);
        expect(find.byKey(const ValueKey('support-email')), findsNothing);
        expect(find.text('Beri nilai BAKSO LEN POS'), findsNothing);
        c.read(routerProvider).go('/settings');
        await settle();
        expect(find.byKey(const ValueKey('try-sample-shop')), findsNothing);
        expect(
            find.byKey(const ValueKey('support-feedback-usage')), findsNothing);
      }
      final settings = c.read(settingsProvider);
      expect(settings.currencyCode, 'IDR');
      expect(settings.countryCode, 'ID');
      expect(settings.timezone,
          waktuIndonesia(DateTime.now().timeZoneOffset).zone);
      expect(settings.printerPaperWidth, 58);
      expect(c.read(featureFlagsProvider).taxes, isFalse);
      expect(c.read(featureFlagsProvider).usageCounting, isFalse);
      expect(await tester.runAsync(() => db.taxDao.getActive()), isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  }
}

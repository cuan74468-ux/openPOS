import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/core/theme/app_theme.dart';
import 'package:pos_app/features/cart/domain/cart_item.dart';
import 'package:pos_app/features/cart/presentation/cart_detail_screen.dart';
import 'package:pos_app/features/cart/presentation/providers/cart_notifier.dart';
import 'package:pos_app/features/cart/presentation/providers/held_orders_notifier.dart';
import 'package:pos_app/features/cart/presentation/widgets/checkout_bar.dart';
import 'package:pos_app/features/features/presentation/features_screen.dart';
import 'package:pos_app/features/side_nav/presentation/side_nav.dart';
import 'package:pos_app/features/staff/domain/staff_service.dart';
import 'package:pos_app/l10n/pos_locale.dart';
import '../_support/temp_hive.dart';
import '../_support/test_db.dart';
import '../layout/layout_support.dart';

void main() {
  if (!indonesiaOnly) return;
  late AppDatabase db;
  late ProviderContainer c;
  setUp(() async {
    db = openInMemoryDatabase();
    final box = await openTempSettingsBox(more: ['held_orders']);
    await box.putAll({
      kCurrencyCode: 'IDR',
      kCurrencySymbol: 'Rp',
      kFeaturesKey: FeatureFlags.only(const {
        Feature.discounts,
        Feature.customers,
        Feature.tables,
        Feature.heldTickets,
        Feature.stockTracking,
        Feature.taxes,
      }).toStored()
    });
    c = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      settingsBoxProvider.overrideWithValue(box),
      heldOrdersBoxProvider.overrideWithValue(Hive.box('held_orders')),
    ]);
  });
  tearDown(() async {
    c.dispose();
    await db.close();
  });
  Future<void> pump(WidgetTester t,
      {required Size size, required double scale}) async {
    useScreen(t, size: size, textScale: scale);
    final router = GoRouter(routes: [
      GoRoute(
          path: '/',
          builder: (_, __) => const Scaffold(
                drawer: PosDrawer(),
                body: SafeArea(child: Center(child: Text('Kasir uji'))),
                bottomNavigationBar: CheckoutBar(),
              )),
      GoRoute(path: '/cart', builder: (_, __) => const CartDetailScreen()),
      GoRoute(path: '/features', builder: (_, __) => const FeaturesScreen()),
      GoRoute(
          path: '/payment',
          builder: (_, __) => const Scaffold(body: Text('Pembayaran uji'))),
    ]);
    addTearDown(router.dispose);
    await t.pumpWidget(UncontrolledProviderScope(
        container: c,
        child:
            MaterialApp.router(theme: AppTheme.light(), routerConfig: router)));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.tap(f);
    await t.pumpAndSettle();
  }

  for (final width in [360.0, 412.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
          '30 baris, total dan tombol bayar tetap terlihat · $width × $scale',
          (t) async {
        final cart = c.read(cartProvider.notifier);
        for (var i = 1; i <= 30; i++) {
          cart.restoreItem(CartItem(
              productId: i,
              name: i == 2
                  ? 'Paket bakso urat spesial dengan tambahan pangsit dan mi ayam'
                  : 'Menu $i',
              unitPrice: 15000,
              quantity: 1,
              isTaxable: false,
              itemNote: i == 2 ? 'Tanpa sambal, kuah terpisah' : '',
              modifiers: i == 2
                  ? const [
                      CartModifier(id: 4, name: 'Tambah tahu', priceDelta: 2000)
                    ]
                  : const []));
        }
        await pump(t,
            size: Size(width, width == 360 ? 720 : 860), scale: scale);
        expect(t.widget<Text>(find.byKey(const ValueKey('catalog-total'))).data,
            'Rp 450.000');
        await tap(t, find.text('Keranjang (30)'));
        final list = find.byKey(const ValueKey('order-lines'));
        final pay = find.byKey(const ValueKey('order-pay'));
        final start = t.getRect(pay);
        expect(t.getSize(list).height,
            greaterThan(t.view.physicalSize.height * 0.63));
        expect(find.text('Tambah tahu'), findsOneWidget);
        expect(find.text('Tanpa sambal, kuah terpisah'), findsOneWidget);
        final plus = find.byTooltip('Tambah Menu 1');
        expect(t.getSize(plus).shortestSide, greaterThanOrEqualTo(48));
        await tap(t, plus);
        expect(c.read(cartSummaryProvider).total, 465000);
        await tap(t, find.byTooltip('Kurangi Menu 1'));
        expect(c.read(cartProvider), hasLength(30));
        await tap(t, find.byTooltip('Catatan Menu 1'));
        await t.enterText(find.byType(TextFormField), 'Tanpa bawang');
        await tap(t, find.text('Simpan'));
        expect(c.read(cartProvider).first.itemNote, 'Tanpa bawang');
        expect(c.read(cartProvider)[1].itemNote, 'Tanpa sambal, kuah terpisah');
        await tap(t, find.text('Info pesanan'));
        expect(t.takeException(), isNull);
        await tap(t, find.text('Info pesanan'));
        await tap(
            t, scale == 1 ? find.text('Rincian') : find.byTooltip('Rincian'));
        final discount = find.byKey(const ValueKey('summary-discount'));
        expect(discount, findsOneWidget);
        expect(find.byKey(const ValueKey('summary-tax')), findsOneWidget);
        await tap(t, discount);
        t.view.viewInsets = const FakeViewPadding(bottom: 280);
        addTearDown(t.view.resetViewInsets);
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextField), '10000');
        await t.pumpAndSettle();
        await t.ensureVisible(find.text(posStrings.apply));
        await t.pumpAndSettle();
        await tap(t, find.text(posStrings.apply));
        t.view.resetViewInsets();
        await t.pumpAndSettle();
        expect(find.text('Rp 440.000'), findsWidgets);
        await tap(t, find.byTooltip('Tutup rincian'));
        await t.scrollUntilVisible(find.text('Menu 30'), 320,
            scrollable: find
                .descendant(of: list, matching: find.byType(Scrollable))
                .first);
        await t.pumpAndSettle();
        expect(t.getRect(pay), start);
        expect(find.text('Rp 440.000'), findsOneWidget);
        final remove = find.byTooltip('Hapus Menu 30');
        await t.ensureVisible(remove);
        await t.pumpAndSettle();
        await tap(t, remove);
        expect(c.read(cartProvider), hasLength(29));
        expect(c.read(cartSummaryProvider).total, 425000);
        await tap(t, pay);
        expect(find.text('Pembayaran uji'), findsOneWidget);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox.shrink());
      });
    }
  }
  testWidgets('Satu menu Fitur usaha, sakelar dilindungi PIN pemilik',
      (t) async {
    await StaffService(db)
        .add(name: 'Pemilik uji', pin: '4972', role: kRoleOwner);
    await pump(t, size: const Size(360, 760), scale: 2);
    t.state<ScaffoldState>(find.byType(Scaffold).first).openDrawer();
    await t.pumpAndSettle();
    expect(
        visibleNavEntries(c.read(featureFlagsProvider))
            .where((e) => e.route == '/features'),
        hasLength(1));
    expect(find.text('Fitur usaha'), findsOneWidget);
    expect(find.text('Fitur'), findsNothing);
    await tap(t, find.text('Fitur usaha'));
    expect(find.text('Bahan & resep'), findsOneWidget);
    await tap(t, find.text('Atur fitur'));
    final target = find.byKey(const ValueKey('feature-customers'));
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    await tap(t, target);
    expect(find.byKey(const ValueKey('owner-pin-field')), findsOneWidget);
    await tap(t, find.text('Batal'));
    expect(c.read(featureFlagsProvider).customers, isTrue);
    await tap(t, target);
    await t.enterText(find.byKey(const ValueKey('owner-pin-field')), '4972');
    await tap(t, find.byKey(const ValueKey('owner-pin-ok')));
    expect(c.read(featureFlagsProvider).customers, isFalse);
    for (final name in ['units', 'costProfit']) {
      final option = find.byKey(ValueKey('feature-$name'));
      await t.scrollUntilVisible(option, 300,
          scrollable: find
              .descendant(
                  of: find.byKey(const PageStorageKey('shop-switches')),
                  matching: find.byType(Scrollable))
              .first);
      await t.pumpAndSettle();
      expect(option, findsOneWidget);
    }
    await tap(t, find.text('Pintasan'));
    expect(find.text('Stok'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
  });
}

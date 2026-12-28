import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/l10n/pos_locale.dart' show indonesiaOnly;
import 'package:pos_app/features/cart/domain/cart_item.dart';
import 'package:pos_app/features/cart/domain/service_mode.dart';
import 'package:pos_app/features/cart/presentation/providers/cart_notifier.dart';
import 'package:pos_app/features/cart/presentation/providers/held_orders_notifier.dart';
import 'package:pos_app/features/cart/presentation/widgets/checkout_bar.dart';
import 'package:pos_app/features/products/domain/products_provider.dart';
import 'package:pos_app/features/tables/domain/tables_provider.dart';

import '../../_support/fake_products.dart';

/// BLP-13: the service mode picker on the checkout bar. Choosing one sets it
/// on the cart session (and so on the sale); tapping it again clears it.
void main() {
  late Directory tmp;
  late Box<dynamic> heldBox;
  late Box<dynamic> settingsBox;
  late ProviderContainer c;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('pos_service_mode_');
    Hive.init(tmp.path);
    heldBox = await Hive.openBox<dynamic>('held_orders', bytes: Uint8List(0));
    settingsBox = await Hive.openBox<dynamic>('settings', bytes: Uint8List(0));
    final products = [fakeProduct(id: 1, name: 'Tea')];
    c = ProviderContainer(overrides: [
      cartTaxesProvider.overrideWithValue(null),
      settingsBoxProvider.overrideWithValue(settingsBox),
      heldOrdersBoxProvider.overrideWithValue(heldBox),
      productsStreamProvider.overrideWith((ref) => Stream.value(products)),
      categoriesStreamProvider
          .overrideWith((ref) => Stream.value(const <Category>[])),
      productSalesCountProvider.overrideWith((ref) async => <int, int>{}),
      tablesStreamProvider.overrideWith((ref) => Stream.value(const <PosTable>[])),
    ]);
  });

  tearDown(() async {
    c.dispose();
    await Hive.close();
    await tmp.delete(recursive: true);
  });

  void addLine() => c.read(cartProvider.notifier).restoreItem(CartItem(
      productId: 1, name: 'Tea', unitPrice: 3, quantity: 2, isTaxable: true));

  Future<void> pumpBar(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: const MaterialApp(
            home: Scaffold(
                body: SizedBox(), bottomNavigationBar: CheckoutBar()))));
    await tester.pump();
  }

  test('choosing a mode sets it on the session, choosing null clears it',
      () {
    final s = c.read(cartSessionProvider.notifier);
    expect(c.read(cartSessionProvider).serviceMode, isNull);
    s.setServiceMode('bungkus');
    expect(c.read(cartSessionProvider).serviceMode, 'bungkus');
    s.setServiceMode(null);
    expect(c.read(cartSessionProvider).serviceMode, isNull);
  });

  testWidgets('the chosen chip reflects the session on the Indonesian till',
      (tester) async {
    if (!indonesiaOnly) {
      // The picker is mounted on the Indonesian till only; the English build
      // keeps the bar as it was.
      addLine();
      await pumpBar(tester);
      expect(find.byKey(const ValueKey('mode-layanan-dine-in')), findsNothing);
      return;
    }
    addLine();
    await pumpBar(tester);
    for (final m in kServiceModes) {
      expect(find.byKey(ValueKey('mode-layanan-$m')), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('mode-layanan-bungkus')));
    await tester.pump();
    expect(c.read(cartSessionProvider).serviceMode, 'bungkus');
    await tester.tap(find.byKey(const ValueKey('mode-layanan-bungkus')));
    await tester.pump();
    expect(c.read(cartSessionProvider).serviceMode, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the picker follows the Indonesian till flag', (tester) async {
    addLine();
    await pumpBar(tester);
    // The picker is for the Indonesian till only (dine-in / bungkus / delivery
    // are the words the shop uses); the English build keeps the bar as it was.
    final shown = find.byKey(const ValueKey('mode-layanan-dine-in'));
    expect(shown, indonesiaOnly ? findsOneWidget : findsNothing);
  });
}

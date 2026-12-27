import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/features/onboarding/domain/business_type.dart';
import 'package:pos_app/features/settings/presentation/widgets/shop_features.dart';
import 'package:pos_app/l10n/pos_locale.dart';

import '../_support/temp_hive.dart';
import '../_support/test_db.dart';
import '../layout/layout_support.dart';

void main() {
  if (!indonesiaOnly) return;
  for (final type in [
    null,
    BusinessType.foodTruck,
    BusinessType.restaurant,
    BusinessType.cafe,
    BusinessType.services
  ]) {
    testWidgets('Fitur usaha · ${type?.name ?? "toko lama 1.8.1"}', (t) async {
      useScreen(t, size: const Size(360, 760), textScale: 2);
      final db = openInMemoryDatabase();
      addTearDown(db.close);
      final box = (await t.runAsync(() => openTempSettingsBox()))!;
      final c = ProviderContainer(overrides: [
        databaseProvider.overrideWithValue(db),
        settingsBoxProvider.overrideWithValue(box)
      ]);
      addTearDown(c.dispose);
      const previous = {
        'stockTracking': false,
        'costProfit': false,
        'units': false,
        'taxes': false
      };
      if (type == null) {
        await box.putAll({
          kFeaturesKey: previous,
          kOnboardingCompleteKey: true,
          kBusinessType: 'foodTruck',
          kWhatsNewSeenKey: '1.8.1'
        });
      } else {
        final settings = c.read(settingsProvider.notifier);
        await settings.setFeatures(presetSwitches(type));
        await settings.setOnboardingComplete(true);
      }
      Future<void> open() async {
        await t.pumpWidget(UncontrolledProviderScope(
            container: c,
            child: const MaterialApp(
                home: Scaffold(
                    body: SingleChildScrollView(child: ShopFeatures())))));
        for (var i = 0; i < 10; i++) {
          await t.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 15)));
          await t.pump(const Duration(milliseconds: 70));
        }
      }

      await open();
      for (final name in [
        'Stok',
        'Bahan & resep',
        'Varian & toping',
        'Foto produk',
        'Voucher belanja',
        'Belum ada voucher',
        'Riwayat cetak',
        'Catat produksi',
        'Catat susut',
        'Staf & PIN'
      ]) {
        expect(find.text(name), findsOneWidget);
      }
      final hint = find.byKey(const ValueKey('stock-hint'));
      expect(hint, type == null ? findsOneWidget : findsNothing);
      final stock = type != null && type != BusinessType.services;
      expect(c.read(featureFlagsProvider).stockTracking, stock);
      expect(find.text('Mati · Aktifkan'),
          stock ? findsNothing : findsNWidgets(6));
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump();
      if (type == null) {
        await open();
        expect(hint, findsNothing);
        final recipe = find.byKey(const ValueKey('settings-recipes'));
        await t.ensureVisible(recipe);
        await t.tap(recipe);
        await t.pumpAndSettle();
        expect(find.text('Aktifkan pencatatan stok?'), findsOneWidget);
        await t.tap(find.text('Batal'));
        await t.pumpAndSettle();
        expect(box.get(kFeaturesKey), previous);
        expect(c.read(featureFlagsProvider).stockTracking, isFalse);
        await t.pumpWidget(const SizedBox());
        await t.pump();
      }
    });
  }
}

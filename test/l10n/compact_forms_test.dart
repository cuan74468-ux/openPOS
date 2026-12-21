import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/core/theme/app_theme.dart';
import 'package:pos_app/features/backup/data/snapshot_providers.dart';
import 'package:pos_app/features/backup/presentation/backup_screen.dart';
import 'package:pos_app/features/tax/presentation/tax_settings_screen.dart';
import 'package:pos_app/l10n/pos_locale.dart';
import 'package:pos_app/shared/widgets/app_sheet.dart';

import '../_support/temp_hive.dart';
import '../_support/test_db.dart';
import '../layout/layout_support.dart';

class _NoFiles extends SnapshotCoordinator {
  _NoFiles(super.ref);
  @override
  Future<List<File>> localSnapshots() async => [];
}

Widget _app(Widget home) => MaterialApp(
      locale: posLocale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.light(),
      home: home,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final (width, scale) in [(360.0, 1.0), (320.0, 2.0)]) {
    testWidgets('Form pajak dapat digulir, lebar $width dan skala $scale',
        (tester) async {
      final size = Size(width, 640);
      useScreen(tester, size: size, textScale: scale);
      await tester.pumpWidget(ProviderScope(
          child: _app(Scaffold(
              body: Builder(
                  builder: (context) => TextButton(
                        onPressed: () => showAppSheet<void>(
                            context: context,
                            builder: (_) => const SingleChildScrollView(
                                child: TaxRateForm())),
                        child: Text(posStrings.addRate),
                      ))))));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextButton));
      await tester.pumpAndSettle();
      expect(find.text(posStrings.newTaxRate), findsOneWidget);
      final field = find.byType(DropdownButtonFormField<String>).first;
      await tester.ensureVisible(field);
      await tester.pumpAndSettle();
      await tester.tap(field);
      await tester.pumpAndSettle();
      final option = find.text(posStrings.inclusiveEmbeddedInPrice).last;
      await tester.ensureVisible(option);
      await tester.pumpAndSettle();
      await tester.tap(option);
      await tester.pumpAndSettle();
      expect(tester.state<FormFieldState<String>>(field).value, 'inclusive');
      final add = find.widgetWithText(FilledButton, posStrings.addRate);
      await tester.ensureVisible(add);
      await tester.pumpAndSettle();
      expect(onScreen(tester, add, screen: size), isTrue);
      expect(tester.takeException(), isNull);
    });
    testWidgets('Panduan dan daftar cadangan, lebar $width dan skala $scale',
        (tester) async {
      useScreen(tester, size: Size(width, 740), textScale: scale);
      final db = openInMemoryDatabase();
      addTearDown(db.close);
      final box = await tester.runAsync(() => openTempSettingsBox());
      await tester.pumpWidget(ProviderScope(overrides: [
        databaseProvider.overrideWithValue(db),
        settingsBoxProvider.overrideWithValue(box!),
        snapshotCoordinatorProvider.overrideWith((ref) => _NoFiles(ref)),
      ], child: _app(const BackupScreen())));
      await tester.pumpAndSettle();
      final guide = find.text(posStrings.dataManagementGuide);
      await tester.scrollUntilVisible(guide, 220,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      expect(guide, findsOneWidget);
      final link = find.text(posStrings.deviceBackups);
      await tester.scrollUntilVisible(link, -220,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(link);
      await tester.pumpAndSettle();
      expect(find.text(posStrings.onDevice('0')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

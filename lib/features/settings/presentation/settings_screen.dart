import 'package:pos_app/features/staff/presentation/owner_pin_dialog.dart';
import 'package:pos_app/features/vouchers/presentation/vouchers_screen.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/features/vouchers/domain/vouchers_provider.dart';
import 'package:pos_app/l10n/pos_locale.dart';
import 'package:pos_app/core/app_version.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_router/go_router.dart';
import 'package:pos_app/core/providers/hive_provider.dart';

import 'package:pos_app/features/sample_shop/presentation/try_sample_shop_tile.dart';
import 'package:pos_app/features/settings/presentation/widgets/appearance_section.dart';
import 'package:pos_app/features/settings/presentation/widgets/backup_section.dart';
import 'package:pos_app/features/settings/presentation/widgets/currency_section.dart';
import 'package:pos_app/features/settings/presentation/widgets/danger_section.dart';
import 'package:pos_app/features/settings/presentation/widgets/inventory_section.dart';
import 'package:pos_app/features/settings/presentation/widgets/invoice_section.dart';
import 'package:pos_app/features/settings/presentation/widgets/printer_section.dart';
import 'package:pos_app/features/settings/presentation/widgets/settings_section_header.dart';
import 'package:pos_app/features/settings/presentation/widgets/staff_section.dart';
import 'package:pos_app/features/settings/presentation/widgets/store_profile_section.dart';
import 'package:pos_app/features/side_nav/presentation/side_nav.dart';

/// Settings hub: shop-wide items only. A feature's own settings live on its
/// side-nav screen (Tax, Tips, Loyalty).
/// Each section (and the sheet it opens) lives in
/// `widgets/<name>_section.dart`; this file only lays them out.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Sections of switched-off features are not built.
    final stock = ref.watch(featureOnProvider(Feature.stockTracking));
    return Scaffold(
      drawer: const PosDrawer(),
      appBar: AppBar(title: Text(posStrings.settings)),
      body: ListView(
        children: [
          SettingsSectionHeader(posStrings.storeProfile),
          const StoreProfileSection(),
          SettingsSectionHeader(posStrings.currency),
          const CurrencySection(),
          SettingsSectionHeader(posStrings.invoices),
          const InvoiceSection(),
          if (stock) ...[
            SettingsSectionHeader(posStrings.localInventory),
            const InventorySection(),
          ],
          SettingsSectionHeader(posStrings.appearance),
          const AppearanceSection(),
          SettingsSectionHeader(posStrings.hardware),
          const PrinterSection(),
          SettingsSectionHeader(posStrings.dataManagement),
          const BackupSection(),
          if (!indonesiaOnly) const TrySampleShopTile(),
          // Staff and the void/refund approval threshold, below the data
          // management rows so the everyday settings keep their order.
          SettingsSectionHeader(posStrings.staff),
          const StaffSection(),
          if (indonesiaOnly)
            ListTile(
                leading: const Icon(Icons.local_offer_outlined),
                title: const Text('Voucher belanja'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  if (!await authorizeSettings(
                          context, ref.read(databaseProvider),
                          initialSetup: true) ||
                      !context.mounted) {
                    return;
                  }
                  ref.invalidate(voucherUsesProvider);
                  await Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                          builder: (_) => const VouchersScreen()));
                }),
          // Raw materials and recipes (BLP-18a), below the rows the everyday
          // settings keep: an ingredient is stock too, so it sits with them
          // only while stock tracking is on.
          if (stock)
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: ListTile(
                key: const ValueKey('settings-recipes'),
                leading: const Icon(Icons.restaurant_menu_rounded),
                title: Text(posStrings.recipes),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () async {
                  if (!await authorizeSettings(
                          context, ref.read(databaseProvider),
                          initialSetup: true) ||
                      !context.mounted) {
                    return;
                  }
                  await context.push('/recipes');
                },
              ),
            ),
          SettingsSectionHeader(posStrings.dangerZone),
          const DangerSection(),
          if (indonesiaOnly) ...[
            const SizedBox(height: 24),
            Image.asset('assets/images/app_icon_144.png',
                height: 40, excludeFromSemantics: true),
            const SizedBox(height: 6),
            const Text('$kasirName · $kAppVersionFull\nLinggau AI Studio',
                textAlign: TextAlign.center),
          ],
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

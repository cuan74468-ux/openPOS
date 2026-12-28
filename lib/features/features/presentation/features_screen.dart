import 'package:go_router/go_router.dart';
import 'package:pos_app/features/settings/presentation/widgets/shop_features.dart';
import 'package:pos_app/features/staff/presentation/owner_pin_dialog.dart';
import 'package:pos_app/l10n/pos_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/features/cart/presentation/providers/cart_notifier.dart';
import 'package:pos_app/features/cart/presentation/providers/held_orders_notifier.dart';
import 'package:pos_app/features/cloud_backup/cloud_backup_entry.dart';
import 'package:pos_app/features/side_nav/presentation/side_nav.dart';
import 'package:pos_app/shared/widgets/app_dialog.dart';

final kFeaturesScreenIntro = posStrings.switchOffWhatYourShopDoesnT;

final kTaxesOffTitle = posStrings.turnOffTaxes;
final kTaxesOffBody = posStrings.newSalesWonTAddTaxAnd;

/// Switching End-of-day close off while a day is open.
final kEndOfDayOpenBody = posStrings.aDayIsOpenItStaysOpen;

String _tickets(int n) =>
    n == 1 ? posStrings.savedTicket : posStrings.savedTickets((n).toString());

/// What switching [f] off would hide that is in use right now, as the
/// confirm text — null when nothing is (then it switches off at once).
/// [heldTickets]: active held tickets; [tableTickets]: tickets (held or
/// the open cart) with a table; [cartCustomer]: the open cart has one.
String? hideConfirmBody(Feature f,
    {int heldTickets = 0,
    int tableTickets = 0,
    bool cartCustomer = false,
    bool dayOpen = false}) {
  return switch (f) {
    Feature.endOfDay when dayOpen => kEndOfDayOpenBody,
    Feature.taxes => kTaxesOffBody,
    Feature.heldTickets when heldTickets > 0 => posStrings
        .willBeHiddenUntilYouTurnThis((_tickets(heldTickets)).toString()),
    Feature.tables when tableTickets > 0 =>
      posStrings.aTableTablesWillBeHiddenUntil((tableTickets == 1
              ? posStrings.openTicketHas
              : posStrings.openTicketsHave((tableTickets).toString()))
          .toString()),
    Feature.customers when cartCustomer =>
      posStrings.theCustomerOnTheCurrentSaleWill,
    _ => null,
  };
}

/// "Needs Customers" under a child whose parent is off.
String needsLine(Feature parent) => posStrings.needs((parent.label).toString());

/// The recount line shown once Stock tracking is back on.
String stockRecountText(DateTime since) =>
    posStrings.localStockWasnTTrackedFromRecountYour(
        (DateFormat(isIndonesian ? 'dd/MM/yyyy' : 'd MMM yyyy').format(since))
            .toString());

/// Indonesian shops share one destination for tools and their switches.
class FeaturesScreen extends ConsumerStatefulWidget {
  const FeaturesScreen({super.key});

  @override
  ConsumerState<FeaturesScreen> createState() => _FeaturesScreenState();
}

class _FeaturesScreenState extends ConsumerState<FeaturesScreen> {
  @override
  void initState() {
    super.initState();
    // Opening Features is the intro line's job done.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !ref.read(featuresIntroSeenProvider)) {
        ref.read(settingsProvider.notifier).markFeaturesIntroSeen();
      }
    });
  }

  /// Asks first when switching [f] off would hide live data (or, for
  /// Taxes, change the next sales). Reads the held tickets and the open
  /// cart only at that moment, and never creates a cart session.
  String? _confirmBody(Feature f, {bool dayOpen = false}) {
    final flags = ref.read(featureFlagsProvider);
    final session =
        ref.exists(cartSessionProvider) ? ref.read(cartSessionProvider) : null;
    var held = 0, withTable = 0;
    if (flags.heldTickets &&
        (f == Feature.heldTickets || (f == Feature.tables && flags.tables))) {
      final tickets = ref.read(activeHeldOrdersProvider);
      held = tickets.length;
      withTable = tickets.where((t) => t.tableId != null).length;
    }
    if (session?.tableId != null && !session!.isEditingHeldTicket) {
      withTable++;
    }
    return hideConfirmBody(f,
        heldTickets: held,
        tableTickets: f == Feature.tables && flags.tables ? withTable : 0,
        cartCustomer: f == Feature.customers &&
            flags.customers &&
            session?.customerId != null,
        dayOpen: dayOpen);
  }

  /// Whether a till day is open, read only when End-of-day close is being
  /// switched off (one indexed lookup).
  Future<bool> _dayOpen(Feature f) async =>
      f == Feature.endOfDay &&
      ref.read(featureFlagsProvider).endOfDay &&
      await ref.read(databaseProvider).shiftsDao.currentShift() != null;

  Future<void> _set(Feature f, bool on) async {
    // Cloud backup (through its one entry point): what the switch does
    // not do, while someone is signed in. Null everywhere else.
    final body = on
        ? null
        : f == Feature.cloudBackup
            ? cloudBackupTurnOffNote(ref)
            : _confirmBody(f, dayOpen: await _dayOpen(f));
    if (body != null) {
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AppDialog(
          title: Text(f == Feature.taxes
              ? kTaxesOffTitle
              : posStrings.turnOff((f.label).toString())),
          content: Text(body),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(posStrings.cancel)),
            FilledButton(
                key: f == Feature.taxes
                    ? const ValueKey('taxes-off-confirm')
                    : const ValueKey('feature-off-confirm'),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(posStrings.turnOff538)),
          ],
        ),
      );
      if (ok != true) return;
    }
    if (!mounted) return;
    if (indonesiaOnly &&
        !await authorizeSettings(context, ref.read(databaseProvider),
            initialSetup: true)) {
      return;
    }
    if (!mounted) return;
    await ref.read(settingsProvider.notifier).setFeature(f, on);
  }

  @override
  Widget build(BuildContext context) {
    final flags = ref.watch(featureFlagsProvider);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    const groups = {
      Feature.customers: 'Pelanggan dan pesanan',
      Feature.discounts: 'Pembayaran dan kas',
      Feature.stockTracking: 'Produk dan stok',
      Feature.costProfit: 'Keuangan dan laporan',
      Feature.csvImportExport: 'Data, perangkat dan tampilan',
    };
    final switches = ListView(
      key: const PageStorageKey('shop-switches'),
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Text(
              indonesiaOnly
                  ? 'Pilih fitur yang dipakai toko. Data tetap tersimpan saat fitur dimatikan.'
                  : kFeaturesScreenIntro,
              style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
        ),
        for (final f in Feature.shown) ...[
          if (indonesiaOnly && groups.containsKey(f))
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(groups[f]!,
                  style: tt.titleSmall?.copyWith(color: cs.primary)),
            ),
          _FeatureRow(feature: f, flags: flags, onChanged: _set),
          if (f == Feature.stockTracking && flags.stockTracking)
            const StockRecountLine(indent: 32),
        ],
      ],
    );
    if (!indonesiaOnly) {
      return Scaffold(
          drawer: const PosDrawer(),
          appBar: AppBar(title: Text(posStrings.features)),
          body: switches);
    }
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        drawer: context.canPop() ? null : const PosDrawer(),
        appBar: AppBar(
          title: const Text('Fitur usaha'),
          bottom: const TabBar(
            tabs: [Tab(text: 'Pintasan'), Tab(text: 'Atur fitur')],
          ),
        ),
        body: TabBarView(children: [
          const SingleChildScrollView(
              key: PageStorageKey('shop-tools'), child: ShopFeatures()),
          switches,
        ]),
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow(
      {required this.feature, required this.flags, required this.onChanged});
  final Feature feature;
  final FeatureFlags flags;
  final Future<void> Function(Feature, bool) onChanged;

  @override
  Widget build(BuildContext context) {
    final parent = feature.parent;
    final blocked = parent != null && !flags.isOn(parent);
    return SwitchListTile(
      key: ValueKey('feature-${feature.name}'),
      contentPadding:
          EdgeInsets.only(left: parent == null ? 16 : 32, right: 16),
      title: Text(feature.label),
      subtitle: Text(blocked ? needsLine(parent) : feature.description),
      value: flags.stored(feature),
      onChanged: blocked ? null : (v) => onChanged(feature, v),
    );
  }
}

/// "Stock wasn't tracked from …" with a Done button. Builds nothing unless
/// Stock tracking was switched off at some point and the line has not been
/// dismissed. Also shown at the top of Inventory.
class StockRecountLine extends ConsumerWidget {
  const StockRecountLine({super.key, this.indent = 16});
  final double indent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final since = ref.watch(stockOffSinceProvider);
    if (since == null || !ref.watch(featureOnProvider(Feature.stockTracking))) {
      return const SizedBox.shrink();
    }
    final cs = Theme.of(context).colorScheme;
    return Padding(
      key: const ValueKey('stock-recount'),
      padding: EdgeInsets.fromLTRB(indent, 0, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(stockRecountText(since),
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: cs.error)),
          ),
          TextButton(
            onPressed: () =>
                ref.read(settingsProvider.notifier).dismissStockRecount(),
            child: Text(posStrings.done),
          ),
        ],
      ),
    );
  }
}

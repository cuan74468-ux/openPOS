import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/features/ingredients/presentation/recipes_screen.dart';
import 'package:pos_app/features/orders/presentation/orders_screen.dart';
import 'package:pos_app/features/products/domain/products_provider.dart';
import 'package:pos_app/features/products/presentation/product_options.dart';
import 'package:pos_app/features/staff/domain/staff_service.dart';
import 'package:pos_app/features/staff/presentation/owner_pin_dialog.dart';
import 'package:pos_app/features/settings/presentation/widgets/staff_section.dart';
import 'package:pos_app/features/vouchers/domain/vouchers_provider.dart';
import 'package:pos_app/features/vouchers/presentation/vouchers_screen.dart';

final _hasOwner = FutureProvider.autoDispose<bool>(
    (ref) => StaffService(ref.watch(databaseProvider)).hasOwner());

class ShopFeatures extends ConsumerStatefulWidget {
  const ShopFeatures({super.key});
  @override
  ConsumerState<ShopFeatures> createState() => _ShopFeaturesState();
}

class _ShopFeaturesState extends ConsumerState<ShopFeatures>
    with AutomaticKeepAliveClientMixin {
  bool _hint = false;
  @override
  bool get wantKeepAlive => true;
  @override
  void initState() {
    super.initState();
    final box = ref.read(settingsBoxProvider);
    final shop = ref.read(settingsProvider);
    if (shop.onboardingComplete &&
        shop.sampleShop == null &&
        box.get(kStockHintHandled) != true) {
      _hint = !shop.features.stockTracking;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) box.put(kStockHintHandled, true);
      });
    }
  }

  Future<void> _open(Widget page) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
  Future<void> _feature(Feature flag) async {
    if (ref.read(featureFlagsProvider).isOn(flag)) {
      await context.push('/features');
      return;
    }
    if (!await authorizeSettings(context, ref.read(databaseProvider),
            initialSetup: true) ||
        !mounted) {
      return;
    }
    await ref.read(settingsProvider.notifier).setFeature(flag, true);
  }

  Future<void> _vouchers() async {
    if (!await authorizeSettings(context, ref.read(databaseProvider),
            initialSetup: true) ||
        !mounted) {
      return;
    }
    ref.invalidate(voucherUsesProvider);
    await _open(const VouchersScreen());
    if (mounted) ref.invalidate(voucherUsesProvider);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final flags = ref.watch(featureFlagsProvider);
    final stock = flags.stockTracking;
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final owner = ref.watch(_hasOwner);
    final vouchers = ref.watch(vouchersProvider);
    final voucherState = vouchers.when(
        data: (list) {
          if (list.isEmpty) return 'Belum ada voucher';
          final n = list.where((v) => v.isActive).length;
          return n == 0
              ? 'Mati · semua voucher nonaktif'
              : 'Aktif · $n voucher dinyalakan';
        },
        error: (_, __) => 'Gagal membaca voucher',
        loading: () => 'Memuat voucher…');
    Widget row(String id, IconData icon, String title, VoidCallback tap,
        {bool enabled = true, String? detail}) {
      return ListTile(
        key: ValueKey('settings-$id'),
        leading: Icon(icon, color: enabled ? cs.primary : cs.onSurfaceVariant),
        title: Text(title, style: tt.titleSmall),
        subtitle: Text(detail ?? (enabled ? 'Aktif' : 'Mati'),
            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
        trailing: enabled
            ? const Icon(Icons.chevron_right_rounded)
            : ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 112),
                child: TextButton(
                    onPressed: tap,
                    child: const FittedBox(
                        fit: BoxFit.scaleDown, child: Text('Aktifkan')))),
        onTap: tap,
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Fitur usaha',
                style: tt.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            const Text('Ketuk fitur untuk membuka atau mengaktifkannya.'),
          ])),
      if (_hint && !stock)
        Card(
            color: cs.secondaryContainer,
            margin: const EdgeInsets.symmetric(horizontal: 14),
            child: ListTile(
                key: const ValueKey('stock-hint'),
                title: const Text(
                    'Pencatatan stok belum aktif. Aktifkan untuk bahan & resep.'),
                trailing: const Icon(Icons.arrow_forward),
                onTap: () => openStockPage(context, ref))),
      Card(
          margin: const EdgeInsets.symmetric(horizontal: 12),
          child: Column(children: [
            row('stock', Icons.inventory_2_outlined, 'Stok',
                () => openStockPage(context, ref, route: '/inventory'),
                enabled: stock),
            row('recipes', Icons.restaurant_menu_rounded, 'Bahan & resep',
                () => openStockPage(context, ref),
                enabled: stock),
            row('options', Icons.tune, 'Varian & toping',
                () => _open(const _ChooseProduct(_Purpose.options))),
            row('voucher', Icons.local_offer_outlined, 'Voucher belanja',
                _vouchers,
                detail: voucherState),
            row('prints', Icons.history, 'Riwayat cetak',
                () => _open(const OrdersScreen(prints: true))),
            row('photo', Icons.add_photo_alternate_outlined, 'Foto produk',
                () => _open(const _ChooseProduct(_Purpose.photo))),
            row(
                'production',
                Icons.soup_kitchen_outlined,
                'Catat produksi',
                () => openStockPage(context, ref,
                    page: const _ChooseProduct(_Purpose.production)),
                enabled: stock),
            row(
                'waste',
                Icons.remove_circle_outline,
                'Catat susut',
                () => openStockPage(context, ref,
                    page: const RecipesScreen(wasteOnly: true)),
                enabled: stock),
            row('staff', Icons.badge_outlined, 'Staf & PIN', () async {
              await _open(Scaffold(
                  appBar: AppBar(title: const Text('Staf & PIN')),
                  body: ListView(children: const [
                    Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                            'Atur siapa yang boleh menyetujui pembatalan dan pengembalian uang.')),
                    StaffSection()
                  ])));
              if (mounted) ref.invalidate(_hasOwner);
            },
                detail: owner.when(
                    data: (yes) => yes ? 'Aktif' : 'Belum ada PIN pemilik',
                    error: (_, __) => 'Gagal membaca staf',
                    loading: () => 'Memuat…')),
            for (final f in [Feature.units, Feature.costProfit])
              row(
                  f.name,
                  f == Feature.units
                      ? Icons.straighten
                      : Icons.calculate_outlined,
                  f.label,
                  () => _feature(f),
                  enabled: flags.isOn(f)),
            ListTile(
                leading: const Icon(Icons.toggle_on_outlined),
                title: const Text('Atur semua fitur'),
                onTap: () => context.push('/features')),
          ])),
    ]);
  }
}

enum _Purpose {
  options(
      'Varian & toping', 'Pilih produk untuk mengatur pilihan dan harganya.'),
  photo('Foto produk', 'Pilih produk, lalu tambahkan foto dari galeri.'),
  production('Catat produksi', 'Pilih produk yang sudah punya resep.');

  const _Purpose(this.title, this.help);
  final String title;
  final String help;
}

class _ChooseProduct extends ConsumerWidget {
  const _ChooseProduct(this.purpose);
  final _Purpose purpose;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    final production = purpose == _Purpose.production;
    final recipes = production ? ref.watch(recipeIdsProvider) : null;
    final products = ref.watch(productsStreamProvider);
    final list = [
      for (final p in products.valueOrNull ?? const <Product>[])
        if (!production ||
            (!p.isComposite && recipes?.valueOrNull?.contains(p.id) == true))
          p
    ];
    return Scaffold(
        appBar: AppBar(title: Text(purpose.title)),
        body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.all(16), child: Text(purpose.help)),
          if (products.hasError || recipes?.hasError == true)
            const Center(
                child: Text('Gagal membaca produk. Buka lagi halaman ini.'))
          else if (products.isLoading || recipes?.isLoading == true)
            const Center(child: CircularProgressIndicator())
          else if (list.isEmpty)
            Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: FilledButton(
                    onPressed: () => context.push(
                        production && products.requireValue.isNotEmpty
                            ? '/recipes'
                            : '/products/add'),
                    child: Text(production && products.requireValue.isNotEmpty
                        ? 'Atur bahan & resep'
                        : 'Tambah produk')))
          else
            Expanded(
                child: ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final p = list[i];
                      return ListTile(
                          title: Text(p.name),
                          subtitle: Text(p.sku),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {
                            switch (purpose) {
                              case _Purpose.photo:
                                context.push('/products/${p.id}');
                              case _Purpose.options:
                                Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                        builder: (_) => ProductOptions(
                                            db: db, productId: p.id)));
                              case _Purpose.production:
                                recordProduction(context, db, p.id, () {});
                            }
                          });
                    })),
        ]));
  }
}
